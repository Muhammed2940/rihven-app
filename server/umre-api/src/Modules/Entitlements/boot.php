<?php
declare(strict_types=1);

use UmreApi\CurlHttp;
use UmreApi\Factory;
use UmreApi\FileCache;
use UmreApi\GoogleAccessToken;
use UmreApi\Modules\Entitlements\EntitlementService;
use UmreApi\Modules\Entitlements\StoreApi;
use UmreApi\ServiceAccount;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('entitlements.store', static function (Services $s) {
        $cfg = (array)($s->cfg['store'] ?? []);
        if (($cfg['verifier'] ?? null) instanceof \UmreApi\Modules\Entitlements\StoreVerifier) {
            return $cfg['verifier']; // yalnız testler
        }
        $sa = (string)($cfg['play_service_account_file'] ?? '');
        $tokens = $sa !== '' && is_file($sa)
            ? new GoogleAccessToken(ServiceAccount::fromFile($sa), $s->http ?? new CurlHttp(), $s->cache ?? new FileCache($s->privateDir() . '/cache'), $s->clock,
                ['https://www.googleapis.com/auth/androidpublisher'])
            : null;
        return new StoreApi($cfg, $s->http ?? new CurlHttp(), $tokens);
    });
    $s->register('entitlements.service', static fn(Services $s) => new EntitlementService($s, $s->get('entitlements.store')));
};
