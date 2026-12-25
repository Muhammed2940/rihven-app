<?php
declare(strict_types=1);

use UmreApi\Modules\Muhasebe\MuhasebeService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('muhasebe.service', static fn(Services $s) => new MuhasebeService($s));
};
