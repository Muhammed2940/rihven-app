<?php
declare(strict_types=1);

namespace UmreApi\Modules\Notifications;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Content\P2Http;

/**
 * Acente kapsamlı P2 tabloları (notifications, events, currencies) için firestore.rules'taki
 * genel `/{col}/{id}` kuralının karşılığı:
 *   okuma : isGlobal || (myAgency && !rehber) || rehberReads(col)
 *   yazma : sameAgency || (events/notifications için) rehberTripDoc
 * Liste sorgularında yetki SQL WHERE'ine gömülür; bu sınıf hangi acentenin okunacağını çözer.
 */
final class AgencyScope
{
    /**
     * Okunacak acente. Genel yönetici her acente (null = hepsi), diğerleri yalnız kendi acentesi.
     * Başka acente istenirse ya da kullanıcının acentesi yoksa 403.
     */
    public static function readAgency(Ctx $c, ?string $requested): ?string
    {
        if ($c->isGlobal()) {
            return $requested;
        }
        Policy::require($c->agency !== null && ($requested === null || $requested === $c->agency));
        return $c->agency;
    }

    /** Yazma: acente yöneticisi / genel yönetici. */
    public static function canAdminWrite(Ctx $c, ?string $agencyId): bool
    {
        return Policy::sameAgency($c, $agencyId);
    }

    /** Sefer verildiyse acenteye ait olmalı (FK yalnız varlığı denetler). */
    public static function requireTripInAgency(Db $db, ?string $tripId, string $agencyId): void
    {
        if ($tripId === null) {
            return;
        }
        $ag = $db->value('SELECT agency_id FROM trips WHERE id = ?', [$tripId]);
        if ($ag !== $agencyId) {
            throw P2Http::bad('trip_id bu acenteye ait değil.');
        }
    }

    /** Acente var mı (yazmalarda 400 yerine anlaşılır hata). */
    public static function requireAgency(Db $db, string $agencyId): void
    {
        if ($db->value('SELECT 1 FROM agencies WHERE id = ?', [$agencyId]) === null) {
            throw P2Http::bad('agency_id bulunamadı.');
        }
    }

    /** Misafirin seferleri (mekke/medine). @return list<string> */
    public static function guestTrips(Ctx $c): array
    {
        return array_values(array_filter(
            [$c->user['mekke_seferi_id'] ?? null, $c->user['medine_seferi_id'] ?? null],
            static fn($x) => is_string($x) && $x !== ''
        ));
    }

    /** Kimlik listesi -> PostgreSQL text[] sabiti (kimlikler yalnız [A-Za-z0-9_.-]). @param list<string> $ids */
    public static function arr(array $ids): string
    {
        return '{' . implode(',', array_map(static fn(string $x): string => '"' . $x . '"', $ids)) . '}';
    }
}
