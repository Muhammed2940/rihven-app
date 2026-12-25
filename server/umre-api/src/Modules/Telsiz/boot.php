<?php
declare(strict_types=1);

use UmreApi\Modules\Telsiz\TelsizService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('telsiz.service', static fn(Services $s) => new TelsizService($s));
};
