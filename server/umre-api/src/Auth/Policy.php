<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\ApiException;
use UmreApi\Db;

/**
 * Yetki temeli: firestore.rules'taki ortak fonksiyonların PHP karşılığı (plan §4.1).
 * Modül Policy sınıfları (P1+) bunları kullanır. Liste sorgularında yetki SQL WHERE'ine gömülür;
 * buradaki yöntemler tek kayıt kararları içindir.
 */
class Policy
{
    public function __construct(protected Db $db)
    {
    }

    public static function forbidden(string $msg = 'Bu işlem için yetkiniz yok.'): ApiException
    {
        return new ApiException(403, 'forbidden', $msg);
    }

    public static function require(bool $cond, string $msg = 'Bu işlem için yetkiniz yok.'): void
    {
        if (!$cond) {
            throw self::forbidden($msg);
        }
    }

    public static function requireRole(Ctx $c, string ...$roles): void
    {
        self::require($c->is(...$roles));
    }

    /** Yazma: genel adminler her acente, acente admini yalnız kendi acentesi. */
    public static function sameAgency(Ctx $c, ?string $agencyId): bool
    {
        return $c->isGlobal() || ($c->isAgencyAdmin() && $c->agency !== null && $agencyId === $c->agency);
    }

    /** Okuma: kendi acentesinin verisi (acentesiz kullanıcı hiçbir acenteyle eşleşmez). */
    public static function myAgency(Ctx $c, ?string $agencyId): bool
    {
        return $c->agency !== null && $agencyId === $c->agency;
    }

    /** Rehber bu sefere atanmış mı (atama kaydı kendi acentesinde olmalı). */
    public function tripOf(Ctx $c, ?string $tripId): bool
    {
        if ($tripId === null || $tripId === '' || $c->agency === null) {
            return false;
        }
        return $this->db->value(
            'SELECT 1 FROM trip_managers WHERE trip_id = ? AND user_id = ? AND agency_id = ?',
            [$tripId, $c->uid, $c->agency]
        ) !== null;
    }

    /** @return list<string> rehberin/personelin atandığı seferler */
    public function managedTrips(Ctx $c): array
    {
        if ($c->agency === null) {
            return [];
        }
        return array_map('strval', array_column($this->db->all(
            'SELECT trip_id FROM trip_managers WHERE user_id = ? AND agency_id = ? ORDER BY trip_id',
            [$c->uid, $c->agency]
        ), 'trip_id'));
    }

    /** Rehberin göreceği hacı: sefer bazlı ya da kişi bazlı (rehber_uid, aynı acente). @param array<string,mixed> $u */
    public function rehberSeesUser(Ctx $c, array $u): bool
    {
        if ($c->role !== 'rehber' || $c->agency === null) {
            return false;
        }
        return $this->tripOf($c, $u['mekke_seferi_id'] ?? null)
            || $this->tripOf($c, $u['medine_seferi_id'] ?? null)
            || (($u['rehber_uid'] ?? null) === $c->uid && ($u['agency_id'] ?? null) === $c->agency);
    }

    /** Rehberin yazabileceği sefere bağlı kayıt (events, notifications). @param array<string,mixed> $d */
    public function rehberTripDoc(Ctx $c, array $d): bool
    {
        return $c->role === 'rehber' && $c->agency !== null && ($d['agency_id'] ?? null) === $c->agency
            && $this->tripOf($c, $d['trip_id'] ?? null);
    }

    /**
     * Ücretli bireysel hak (paidBireysel / paidAile): sosyal oturum, acentesiz, etkin ve süresi geçmemiş.
     * @param list<string> $paketler
     */
    public function paid(Ctx $c, array $paketler, int $now): bool
    {
        if (!$c->isSocial() || $c->agency !== null) {
            return false;
        }
        $e = $this->db->one('SELECT paket, status, paid_until FROM entitlements WHERE user_id = ?', [$c->uid]);
        return $e !== null && in_array($e['paket'], $paketler, true) && $e['status'] === 'active'
            && (Db::epoch($e['paid_until']) ?? 0) > $now;
    }
}
