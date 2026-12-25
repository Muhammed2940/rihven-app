<?php
declare(strict_types=1);

// cami:<osmTip_osmId> kanalı: cami bilgisi herkese açık; öneri olayları da yalnız "yenile" sinyalidir.

use UmreApi\Auth\Ctx;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->rtChannel('cami', static fn(Ctx $c, string $id): bool => strlen($id) <= 40);
};
