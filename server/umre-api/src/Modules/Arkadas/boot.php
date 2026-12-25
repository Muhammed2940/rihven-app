<?php
declare(strict_types=1);

// Arkadaş kodu ve arkadaşlık (P4). Kanal yok: olaylar user:<uid> ve sohbet:<ar_..> kanallarına gider.

use UmreApi\Modules\Arkadas\ArkadasService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('arkadas.service', static fn(Services $s) => new ArkadasService($s));
};
