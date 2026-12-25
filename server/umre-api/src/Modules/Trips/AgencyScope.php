<?php
declare(strict_types=1);

namespace UmreApi\Modules\Trips;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Modules\Me\MeService;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * Acente verisi (trips, hotels, rooms, trip_managers) okuma kuralı: global; kendi acentesi (rehber hariç);
 * rehber yalnız atandığı seferler (rehberReads). Liste sorgularında yetki WHERE'e gömülür.
 */
final class AgencyScope
{
    public function __construct(private Services $s)
    {
    }

    /**
     * Liste için WHERE parçası. $agencyCol tablo acente sütunu, $tripExpr rehberin süzgeç ifadesi
     * (ör. 't.id', 'h.trip_id', '(SELECT trip_id FROM hotels WHERE id = r.hotel_id)'). Erişim yoksa null.
     * @param list<mixed> $p
     */
    public function where(Ctx $c, ?string $agency, string $agencyCol, string $tripExpr, array &$p): ?string
    {
        if ($c->isGlobal()) {
            if ($agency === null) {
                return 'true';
            }
            $p[] = $agency;
            return "$agencyCol = ?";
        }
        if ($c->agency === null || ($agency !== null && $agency !== $c->agency)) {
            return null;
        }
        $p[] = $c->agency;
        if ($c->is('rehber')) {
            $p[] = MeService::textArray($this->s->policy()->managedTrips($c));
            return "$agencyCol = ? AND $tripExpr = ANY(?::text[])";
        }
        return "$agencyCol = ?";
    }

    /** Tek kayıt okuma: $tripId rehberin bakacağı sefer. */
    public function canRead(Ctx $c, ?string $agency, ?string $tripId): bool
    {
        if ($c->isGlobal()) {
            return true;
        }
        if ($c->is('rehber')) {
            return Policy::myAgency($c, $agency) && $this->s->policy()->tripOf($c, $tripId);
        }
        return Policy::myAgency($c, $agency);
    }

    /** Yazma için acente: acente admini verilmezse kendi acentesi. */
    public function writeAgency(Ctx $c, ?string $agency): string
    {
        if ($agency === null && $c->isAgencyAdmin()) {
            $agency = $c->agency;
        }
        if ($agency === null) {
            throw In::bad('agency_id gerekli.');
        }
        Policy::require(Policy::sameAgency($c, $agency));
        if ($this->s->db()->value('SELECT 1 FROM agencies WHERE id = ?', [$agency]) === null) {
            throw new \UmreApi\ApiException(400, 'agency_not_found', 'Acente bulunamadı.');
        }
        return $agency;
    }
}
