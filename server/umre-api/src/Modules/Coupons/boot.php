<?php
declare(strict_types=1);

use UmreApi\Modules\Coupons\CouponService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('coupons.service', static fn(Services $s) => new CouponService($s));
};
