<?php
declare(strict_types=1);

// settings:<id> kanalı: okuma yetkisiyle aynı (app herkes, eposta HQ, diğerleri süper + muhasebe).

use UmreApi\Auth\Ctx;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->rtChannel('settings', static fn(Ctx $c, string $id): bool => $id === 'app' || $c->isSuper()
        || $c->role === 'muhasebe' || ($id === 'eposta' && $c->isHq()));
};
