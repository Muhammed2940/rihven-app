<?php
declare(strict_types=1);

use UmreApi\Modules\Posta\PostaService;
use UmreApi\Services;

return static function (Services $s): void {
    $s->register('posta.service', static fn(Services $s) => new PostaService($s));
};
