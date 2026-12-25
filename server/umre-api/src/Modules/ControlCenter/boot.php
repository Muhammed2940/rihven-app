<?php
declare(strict_types=1);

use UmreApi\Modules\ControlCenter\ControlCenterService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('controlcenter.service', static fn(Services $s) => new ControlCenterService($s));
    $s->register('controlcenter.leads', static fn(Services $s) => new \UmreApi\Modules\ControlCenter\LeadAdmin($s));
};
