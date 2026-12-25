<?php
declare(strict_types=1);

use UmreApi\Modules\Finance\FinanceService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('finance.service', static fn(Services $s) => new FinanceService($s));
};
