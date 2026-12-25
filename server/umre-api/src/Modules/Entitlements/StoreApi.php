<?php
declare(strict_types=1);

namespace UmreApi\Modules\Entitlements;

use UmreApi\HttpTransport;
use UmreApi\TokenProvider;
use UmreApi\UpstreamException;

/**
 * Google Play Developer API (purchases.products.get) ve App Store Server API (transactions/{id}).
 * Eski Worker'ın (server/telsiz-token-worker/src/odeme.js) PHP karşılığı.
 *
 * config.php 'store' => [
 *   'android_package' => 'com.hekzapot.umrerehberim',
 *   'play_service_account_file' => '<private>/play-service-account.json',   (androidpublisher kapsamı)
 *   'ios_bundle_id' => '...', 'asc_issuer_id' => '...', 'asc_key_id' => '...', 'asc_private_key_file' => '<private>/AuthKey.p8',
 * ]
 */
final class StoreApi implements StoreVerifier
{
    /** @param array<string,mixed> $cfg */
    public function __construct(private array $cfg, private HttpTransport $http, private ?TokenProvider $playTokens)
    {
    }

    public function configured(string $platform): bool
    {
        if ($platform === 'android') {
            return $this->playTokens !== null && (string)($this->cfg['android_package'] ?? '') !== '';
        }
        return (string)($this->cfg['ios_bundle_id'] ?? '') !== '' && (string)($this->cfg['asc_issuer_id'] ?? '') !== ''
            && (string)($this->cfg['asc_key_id'] ?? '') !== '' && is_file((string)($this->cfg['asc_private_key_file'] ?? ''));
    }

    public function verify(string $platform, string $productId, string $token, string $uid): array
    {
        return $platform === 'android' ? $this->play($productId, $token, $uid) : $this->apple($productId, $token, $uid);
    }

    /** @return array<string,mixed> */
    private function play(string $productId, string $token, string $uid): array
    {
        $url = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' . rawurlencode((string)$this->cfg['android_package'])
            . '/purchases/products/' . rawurlencode($productId) . '/tokens/' . rawurlencode($token);
        $r = $this->http->request('GET', $url, ['Authorization: Bearer ' . $this->playTokens?->token()]);
        if (in_array($r['status'], [400, 404, 410], true)) {
            return ['status' => 'not_found'];
        }
        if ($r['status'] !== 200) {
            throw new UpstreamException('Google Play doğrulanamadı (HTTP ' . $r['status'] . ').');
        }
        $p = json_decode($r['body'], true);
        $p = is_array($p) ? $p : [];
        $bad = StoreRules::checkPlay($p, StoreRules::accountHash($uid));
        if ($bad !== null) {
            return ['status' => $bad];
        }
        $at = isset($p['purchaseTimeMillis']) ? intdiv((int)$p['purchaseTimeMillis'], 1000) : null;
        return ['status' => 'ok', 'store_id' => (string)($p['orderId'] ?? $token), 'order_id' => $p['orderId'] ?? null, 'purchased_at' => $at, 'raw' => $p];
    }

    /** @return array<string,mixed> */
    private function apple(string $productId, string $transactionId, string $uid): array
    {
        $jwt = $this->appleJwt();
        foreach (['https://api.storekit.itunes.apple.com', 'https://api.storekit-sandbox.itunes.apple.com'] as $host) {
            $r = $this->http->request('GET', $host . '/inApps/v1/transactions/' . rawurlencode($transactionId), ['Authorization: Bearer ' . $jwt]);
            if ($r['status'] === 404) {
                continue; // canlıda yoksa sandbox (TestFlight / inceleme)
            }
            if ($r['status'] !== 200) {
                throw new UpstreamException('App Store doğrulanamadı (HTTP ' . $r['status'] . ').');
            }
            $j = json_decode($r['body'], true);
            $tx = is_array($j) ? StoreRules::decodeJws((string)($j['signedTransactionInfo'] ?? '')) : null;
            $bad = StoreRules::checkApple($tx, (string)$this->cfg['ios_bundle_id'], $productId, StoreRules::accountUuid($uid));
            if ($bad !== null) {
                return ['status' => $bad];
            }
            $at = isset($tx['purchaseDate']) ? intdiv((int)$tx['purchaseDate'], 1000) : null;
            return ['status' => 'ok', 'store_id' => (string)$tx['transactionId'], 'order_id' => $tx['originalTransactionId'] ?? null, 'purchased_at' => $at, 'raw' => $tx];
        }
        return ['status' => 'not_found'];
    }

    /** App Store Connect API anahtarıyla ES256 JWT (20 dk). */
    private function appleJwt(): string
    {
        $now = time();
        $b64 = static fn(string $s): string => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
        $head = $b64((string)json_encode(['alg' => 'ES256', 'kid' => (string)$this->cfg['asc_key_id'], 'typ' => 'JWT']));
        $body = $b64((string)json_encode(['iss' => (string)$this->cfg['asc_issuer_id'], 'iat' => $now, 'exp' => $now + 1200,
            'aud' => 'appstoreconnect-v1', 'bid' => (string)$this->cfg['ios_bundle_id']]));
        $key = openssl_pkey_get_private((string)file_get_contents((string)$this->cfg['asc_private_key_file']));
        if ($key === false || !openssl_sign("$head.$body", $der, $key, OPENSSL_ALGO_SHA256)) {
            throw new UpstreamException('App Store anahtarı okunamadı.');
        }
        return "$head.$body." . $b64(StoreRules::derToRaw($der, 32));
    }
}
