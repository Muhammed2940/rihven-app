<?php
declare(strict_types=1);

// P3 Shops: servis kaydı ve esnaf gerçek zaman kanalı (esnaf:<shopId>).

use UmreApi\Auth\Ctx;
use UmreApi\Modules\Shops\MerchantAccountService;
use UmreApi\Modules\Shops\ShopService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('shops.service', static fn(Services $s) => new ShopService($s));
    $s->register('shops.merchant', static fn(Services $s) => new MerchantAccountService($s));
    // Esnaf kendi dükkanının işlem akışını dinler; süper/muhasebe her dükkanı.
    $s->rtChannel('esnaf', static fn(Ctx $c, string $id): bool => ($c->shop !== null && $c->shop === $id)
        || $c->isSuper() || $c->role === 'muhasebe');
};
