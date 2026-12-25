<?php
declare(strict_types=1);

// Toplu Hatim (P4): servis ve hatim:<grup> kanalı. Yalnız pg modunda.

use UmreApi\Auth\Ctx;
use UmreApi\Modules\Hatim\HatimService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('hatim.service', static fn(Services $s) => new HatimService($s));
    $s->rtChannel('hatim', static fn(Ctx $c, string $id): bool => $s->get('hatim.service')->canWatch($c, $id));
};
