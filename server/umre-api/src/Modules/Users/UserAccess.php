<?php
declare(strict_types=1);

namespace UmreApi\Modules\Users;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * firestore.rules `match /users/{uid}` kurallarının PG karşılığı (plan §4.2). Her karar burada;
 * uçlar yalnız bunu çağırır. Ek: kök hesabı (config root_uid) yalnız kendisi yönetir.
 */
final class UserAccess
{
    /** Acente admininin yönettiği roller (agencyManagedType). */
    public const AGENCY_MANAGED = ['misafir', 'rehber'];
    /** Genel yöneticinin yönettiği roller (guestOrAgencyAdmin). */
    public const GLOBAL_MANAGED = ['misafir', 'acente_admin', 'rehber'];
    /** Misafirin kendi acentesinde tek tek görebildiği personel. */
    public const VISIBLE_STAFF = ['acente_admin', 'yonetici', 'rehber'];
    /** Kendi kaydında herkesin, ek olarak bireyselin değiştirebildiği alanlar. */
    public const SELF_FIELDS = ['last_active_at'];
    public const SELF_BIREYSEL = ['user_name', 'location_consent'];

    public function __construct(private Services $s)
    {
    }

    private function isRootTarget(string $id): bool
    {
        $r = $this->s->rootUid();
        return $r !== null && Secrets::equals($r, $id);
    }

    /** Kök hesap yalnız kendisi tarafından değiştirilebilir. */
    public function rootGuard(Ctx $c, string $targetId): bool
    {
        return !$this->isRootTarget($targetId) || $c->uid === $targetId;
    }

    /**
     * Okuma görünümü: 'full' (tüm alanlar), 'limited' (misafirin gördüğü personel: ad, tür, telefon) ya da null.
     * @param array<string,mixed> $u
     */
    public function view(Ctx $c, array $u): ?string
    {
        if (($u['deleted_at'] ?? null) !== null) {
            return null;
        }
        $ag = $u['agency_id'] ?? null;
        if ($u['id'] === $c->uid || $c->isGlobal() || $c->is('destek', 'muhasebe')
            || ($c->isAgencyAdmin() && Policy::myAgency($c, $ag))
            || $this->s->policy()->rehberSeesUser($c, $u)) {
            return 'full';
        }
        if (Policy::myAgency($c, $ag) && in_array($u['user_type'] ?? '', self::VISIBLE_STAFF, true)) {
            return 'limited';
        }
        return null;
    }

    /** Hesap açma / gizli bilgi yenileme yetkisi (users create kuralı). */
    public function canManage(Ctx $c, string $type, ?string $agency, string $kind = 'standart'): bool
    {
        if ($c->isSuper()) {
            return true;
        }
        if ($kind === 'bireysel') {
            return false;
        }
        if ($c->is('yonetici')) {
            return in_array($type, self::GLOBAL_MANAGED, true) && $agency !== null && $agency !== '';
        }
        if ($c->isAgencyAdmin()) {
            return $c->agency !== null && $agency === $c->agency && in_array($type, self::AGENCY_MANAGED, true);
        }
        return false;
    }

    /**
     * Yönetici dalı (users update kuralının son dalı). $before/$after: tür, acente, dükkan, hesap türü.
     * @param array<string,mixed> $before @param array<string,mixed> $after
     */
    public function canAdminUpdate(Ctx $c, array $before, array $after): bool
    {
        if (!$this->rootGuard($c, (string)$before['id'])) {
            return false;
        }
        $changed = static fn(string $k): bool => ($before[$k] ?? null) !== ($after[$k] ?? null);
        if ($before['id'] === $c->uid && !$c->isRoot
            && ($changed('user_type') || $changed('agency_id') || $changed('shop_id') || $changed('account_kind'))) {
            return false;
        }
        if ($changed('account_kind') && !$c->isSuper()) {
            return false;
        }
        if ($c->isSuper()) {
            return true;
        }
        if ($c->is('yonetici')) {
            return in_array($before['user_type'], self::GLOBAL_MANAGED, true) && in_array($after['user_type'], self::GLOBAL_MANAGED, true);
        }
        if ($c->isAgencyAdmin()) {
            return $c->agency !== null
                && ($before['agency_id'] ?? null) === $c->agency && in_array($before['user_type'], self::AGENCY_MANAGED, true)
                && ($after['agency_id'] ?? null) === $c->agency && in_array($after['user_type'], self::AGENCY_MANAGED, true);
        }
        return false;
    }

    /** @param array<string,mixed> $u */
    public function canDelete(Ctx $c, array $u): bool
    {
        if (!$this->rootGuard($c, (string)$u['id'])) {
            return false;
        }
        $type = (string)$u['user_type'];
        $bireysel = ($u['account_kind'] ?? '') === 'bireysel';
        if ($u['id'] === $c->uid) {
            return $bireysel; // personel kendi hesabını buradan silemez
        }
        if ($c->isSuper()) {
            return true;
        }
        if ($c->is('yonetici')) {
            return in_array($type, self::GLOBAL_MANAGED, true);
        }
        if ($c->isAgencyAdmin()) {
            return Policy::myAgency($c, $u['agency_id'] ?? null) && in_array($type, self::AGENCY_MANAGED, true) && !$bireysel;
        }
        return false;
    }

    /** Bireysel kullanıcıyı acenteden ayırma (unlinkOk): kendisi ya da acentesinin admini (+ genel). @param array<string,mixed> $u */
    public function canUnlink(Ctx $c, array $u): bool
    {
        if (($u['account_kind'] ?? '') !== 'bireysel' || ($u['agency_id'] ?? null) === null) {
            return false;
        }
        return $u['id'] === $c->uid || Policy::sameAgency($c, $u['agency_id']);
    }

    /** Liste yetkisi: global + destek + muhasebe, acente admini (kendi), rehber (atandığı). */
    public function canList(Ctx $c): bool
    {
        return $c->isGlobal() || $c->is('destek', 'muhasebe')
            || ($c->isAgencyAdmin() && $c->agency !== null)
            || ($c->is('rehber') && $c->agency !== null);
    }
}
