<?php
declare(strict_types=1);

// P5 konum: servis ve konum:<acente> kanalı (yalnız pg modunda).

use UmreApi\Auth\Ctx;
use UmreApi\Modules\Location\LocationService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('location.service', static fn(Services $s) => new LocationService($s));
    // Konum olayı yalnız "yenile" sinyali; asıl veri GET /v1/locations (yetki süzgeciyle).
    $s->rtChannel('konum', static fn(Ctx $c, string $id): bool => LocationService::canWatch($c, $id));
};
