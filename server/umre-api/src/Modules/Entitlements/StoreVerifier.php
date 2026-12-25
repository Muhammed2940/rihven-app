<?php
declare(strict_types=1);

namespace UmreApi\Modules\Entitlements;

/** Mağaza satın almasını mağazaya sorar (uygulamanın gönderdiğine güvenilmez). Testte sahte. */
interface StoreVerifier
{
    /**
     * @param string $platform 'android' | 'ios'
     * @param string $token    Android purchaseToken ya da iOS transactionId
     * @return array{status:string, store_id?:string, order_id?:?string, purchased_at?:?int, raw?:array<string,mixed>}
     *   status: ok | not_found | pending | cancelled | account | bundle | product | revoked
     */
    public function verify(string $platform, string $productId, string $token, string $uid): array;

    /** Mağaza yapılandırılmış mı (değilse uç 503). */
    public function configured(string $platform): bool;
}
