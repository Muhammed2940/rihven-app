<?php
declare(strict_types=1);

// Mesajlaşma (P4): servis ve sohbet:<id> kanalı. Yalnız pg modunda.

use UmreApi\Auth\Ctx;
use UmreApi\Modules\Sohbet\SohbetService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('sohbet.service', static fn(Services $s) => new SohbetService($s));
    $s->rtChannel('sohbet', static fn(Ctx $c, string $id): bool => $s->get('sohbet.service')->canWatch($c, $id));
};
