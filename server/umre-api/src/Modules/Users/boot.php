<?php
declare(strict_types=1);

use UmreApi\Modules\Users\UserService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('users.service', static fn(Services $s) => new UserService($s));
};
