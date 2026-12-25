<?php
declare(strict_types=1);

use UmreApi\Modules\Tracking\TrackingService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('tracking.service', static fn(Services $s) => new TrackingService($s));
};
