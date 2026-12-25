<?php
declare(strict_types=1);

namespace UmreApi\Auth;

/**
 * İstek bağlamı: doğrulanmış erişim jetonu + o anki users satırı (plan §4.1). Rol ve acente
 * her istekte veritabanından okunur; firestore.rules'taki role()/agency() ile aynı çözüm:
 *   - kök (config root_uid, sosyal olmayan oturum) => super_admin
 *   - Google/Apple oturumu (amr) => her zaman misafir; acente yalnız bireysel hesapta
 *   - diğerleri => users.user_type / users.agency_id
 */
final class Ctx
{
    /** @param array<string,mixed> $user users satırı */
    public function __construct(
        public readonly string $uid,
        public readonly string $role,
        public readonly ?string $agency,
        public readonly string $kind,
        public readonly string $amr,
        public readonly ?string $shop,
        public readonly bool $isRoot,
        public readonly array $user,
        public readonly int $authTime = 0,
        public readonly string $sid = ''
    ) {
    }

    /** @param array<string,mixed> $user */
    public static function fromUser(array $user, string $amr, bool $isRootUid, int $authTime = 0, string $sid = ''): self
    {
        $social = in_array($amr, ['google', 'apple'], true);
        $kind = (string)($user['account_kind'] ?? 'standart');
        $isRoot = $isRootUid && !$social;
        $role = $isRoot ? 'super_admin' : ($social ? 'misafir' : (string)($user['user_type'] ?? ''));
        $ag = $user['agency_id'] ?? null;
        $ag = is_string($ag) && $ag !== '' ? $ag : null;
        if ($social && $kind !== 'bireysel') {
            $ag = null;
        }
        $shop = $user['shop_id'] ?? null;
        return new self(
            (string)$user['id'],
            $role,
            $ag,
            $kind,
            $amr,
            is_string($shop) && $shop !== '' && $role === 'esnaf' ? $shop : null,
            $isRoot,
            $user,
            $authTime,
            $sid
        );
    }

    public function isSocial(): bool
    {
        return in_array($this->amr, ['google', 'apple'], true);
    }

    public function is(string ...$roles): bool
    {
        return in_array($this->role, $roles, true);
    }

    public function isSuper(): bool
    {
        return $this->role === 'super_admin';
    }

    public function isGlobal(): bool
    {
        return $this->is('super_admin', 'yonetici');
    }

    public function isAgencyAdmin(): bool
    {
        return $this->role === 'acente_admin';
    }

    public function isAdmin(): bool
    {
        return $this->isGlobal() || $this->isAgencyAdmin();
    }

    public function isHq(): bool
    {
        return $this->isGlobal() || $this->role === 'destek';
    }

    public function isStaff(): bool
    {
        return $this->isAdmin() || $this->is('destek', 'muhasebe');
    }

    public function hasAgency(): bool
    {
        return $this->agency !== null;
    }

    public function name(): string
    {
        return (string)($this->user['user_name'] ?? '');
    }

    /** Eski Api::caller() biçimi (Firebase dönemi uçları pg modunda da çalışsın). */
    public function legacy(): array
    {
        return ['uid' => $this->uid, 'name' => $this->name(), 'role' => $this->role, 'agency' => (string)$this->agency, 'root' => $this->isRoot];
    }

    /** Denetim kaydı için çağıran. @return array{uid:string,name:string,role:string} */
    public function actor(): array
    {
        return ['uid' => $this->uid, 'name' => $this->name(), 'role' => $this->role];
    }
}
