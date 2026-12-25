<?php
declare(strict_types=1);

use UmreApi\Modules\Esnaf\EsnafService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('esnaf.service', static fn(Services $s) => new EsnafService($s));
};
