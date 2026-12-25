<?php
declare(strict_types=1);

namespace UmreApi\Tests;

use UmreApi\Db;
use UmreApi\Modules\Entitlements\StoreRules;
use UmreApi\Modules\Entitlements\StoreVerifier;
use UmreApi\Request;

final class P7FakeStore implements StoreVerifier
{
    /** @var array<string,array<string,mixed>> jeton → sonuç */
    public array $answers = [];

    public function verify(string $platform, string $productId, string $token, string $uid): array
    {
        return $this->answers[$token] ?? ['status' => 'not_found'];
    }

    public function configured(string $platform): bool
    {
        return true;
    }
}

return static function (): void {
    $world = static function (): array {
        $store = new P7FakeStore();
        $e = pgEnv(['store' => ['verifier' => $store]]);
        $soc = ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null];
        $u = [
            'bir' => pgUser($e, 'misafir', null, $soc)['id'],
            'bir2' => pgUser($e, 'misafir', null, $soc)['id'],
            'mis' => pgUser($e, 'misafir', pgAgency($e))['id'],
            'super' => pgUser($e, 'super_admin', null)['id'],
            'muh' => pgUser($e, 'muhasebe', null)['id'],
        ];
        $call = static function (?string $who, string $method, string $path, ?array $body = null) use ($e, $u): array {
            $s = $e->api->services();
            $h = in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : [];
            if ($who !== null) {
                $uid = $u[$who];
                $amr = str_starts_with($who, 'bir') ? 'google' : 'password';
                $h['authorization'] = 'Bearer ' . $s->tokens()->issue($uid, $amr, $s->authState()->gen($uid), 'sid-' . $uid, $e->clock->now());
            }
            $r = $e->api->handle(new Request($method, $path, $h, $body === null ? '' : (string)json_encode($body), '9.9.9.9', true, [], [], []));
            return [$r->status, $r->body];
        };
        return [$e, $u, $call, $store];
    };

    test('P7 paket: kurallar (üstüne ekleme, Aile Umre\'yi kapsar, Full varken reddedilir)', function () {
        $now = 1_000_000;
        $r = StoreRules::next(null, 'umre_paketi_30g', $now);
        same(['ok' => true, 'paket' => 'umre', 'paid_until' => $now + 30 * 86400], $r);
        $r = StoreRules::next(['paket' => 'aile', 'status' => 'active', 'paid_until' => $now + 86400], 'umre_paketi_30g', $now);
        same(['aile', $now + 31 * 86400], [$r['paket'], $r['paid_until']], 'aile korunur, süre eklenir');
        $r = StoreRules::next(['paket' => 'umre', 'status' => 'active', 'paid_until' => $now - 1], 'aile_paketi_30g', $now);
        same($now + 30 * 86400, $r['paid_until'], 'bitmiş hak: bugünden');
        same('full_exists', StoreRules::next(['paket' => 'full', 'status' => 'pending_approval', 'paid_until' => $now + 9], 'umre_paketi_30g', $now)['reason']);
        same('unknown_product', StoreRules::next(null, 'x', $now)['reason']);
        same(64, strlen(StoreRules::accountHash('u1')));
        ok(preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D', StoreRules::accountUuid('u1')) === 1, 'UUID v4');
        same('pending', StoreRules::checkPlay(['purchaseState' => 2], 'a'));
        same('account', StoreRules::checkPlay(['purchaseState' => 0, 'obfuscatedExternalAccountId' => 'b'], 'a'));
        same(null, StoreRules::checkPlay(['purchaseState' => 0, 'obfuscatedExternalAccountId' => 'a'], 'a'));
        same('revoked', StoreRules::checkApple(['bundleId' => 'b', 'productId' => 'p', 'revocationDate' => 1], 'b', 'p', 'x'));
        same('android_GPA.12_34', StoreRules::purchaseId('android', 'GPA.12/34'));
        // ES256 DER → ham 64 bayt
        $r = "\x80" . str_repeat("\x11", 31);       // yüksek bit: DER'de başa 0x00 eklenir
        $sv = "\x00\x22" . str_repeat("\x33", 30);  // baştaki sıfır DER'de atılır
        $der = "\x30\x44" . "\x02\x21\x00" . $r . "\x02\x1f" . substr($sv, 1);
        same(bin2hex($r . $sv), bin2hex(StoreRules::derToRaw($der, 32)));
    });

    test('P7 paket: mağaza satın alması hak açar, tekrar gönderim "already", başka hesap 409', function () use ($world) {
        [$e, $u, $call, $store] = $world();
        $store->answers['tok1'] = ['status' => 'ok', 'store_id' => 'GPA.1', 'order_id' => 'GPA.1', 'purchased_at' => $e->clock->now(), 'raw' => ['orderId' => 'GPA.1']];
        $body = ['platform' => 'android', 'product_id' => 'umre_paketi_30g', 'purchase_token' => 'tok1'];
        [$st, $b] = $call('bir', 'POST', '/v1/purchases/verify', $body);
        same(200, $st, json_encode($b));
        same(['umre', false], [$b['paket'], $b['already']]);
        same($e->clock->now() + 30 * 86400, Db::epoch($e->db->value('SELECT paid_until FROM entitlements WHERE user_id = ?', [$u['bir']])));
        [$st, $b] = $call('bir', 'POST', '/v1/purchases/verify', $body);
        same([200, true], [$st, $b['already']]);
        same(1, (int)$e->db->value('SELECT count(*) FROM purchases WHERE user_id = ?', [$u['bir']]));
        [$st, $b] = $call('bir2', 'POST', '/v1/purchases/verify', $body);
        same([409, 'used_by_other'], [$st, $b['error']]);

        [$st, $b] = $call('bir', 'GET', '/v1/me/entitlement');
        same([200, 'umre', true], [$st, $b['entitlement']['paket'], $b['entitlement']['active']]);
        [, $me] = $call('bir', 'GET', '/v1/me');
        same('umre', $me['entitlement']['paket'] ?? null, '/v1/me da aynı hakkı verir');

        $store->answers['tokP'] = ['status' => 'pending'];
        [$st, $b] = $call('bir2', 'POST', '/v1/purchases/verify', ['platform' => 'android', 'product_id' => 'aile_paketi_30g', 'purchase_token' => 'tokP']);
        same([202, 'pending'], [$st, $b['error']]);
        $store->answers['tokA'] = ['status' => 'account'];
        [$st] = $call('bir2', 'POST', '/v1/purchases/verify', ['platform' => 'android', 'product_id' => 'aile_paketi_30g', 'purchase_token' => 'tokA']);
        same(403, $st);
        [$st] = $call('mis', 'POST', '/v1/purchases/verify', $body);
        same(403, $st, 'acente misafiri paket alamaz');
        [$st] = $call('bir2', 'POST', '/v1/purchases/verify', ['platform' => 'android', 'product_id' => 'x', 'purchase_token' => 't']);
        same(400, $st);
    });

    test('P7 paket: Full talebi, geri çekme; yönetici onay / uzatma / atama / iptal', function () use ($world) {
        [$e, $u, $call] = $world();
        [$st, $b] = $call('bir', 'POST', '/v1/entitlements/full-request');
        same([201, 'full', 'pending_approval'], [$st, $b['entitlement']['paket'], $b['entitlement']['status']]);
        [$st] = $call('bir', 'POST', '/v1/entitlements/full-request');
        same(409, $st, 'ikinci talep');
        [$st] = $call('bir', 'DELETE', '/v1/entitlements/full-request');
        same(200, $st);
        [$st] = $call('bir', 'DELETE', '/v1/entitlements/full-request');
        same(409, $st);
        $call('bir', 'POST', '/v1/entitlements/full-request');

        [$st] = $call('muh', 'POST', '/v1/admin/entitlements/' . $u['bir'] . '/approve', ['mekke_end' => '2099-01-10']);
        same(403, $st, 'muhasebe yazamaz');
        [$st, $b] = $call('muh', 'GET', '/v1/admin/entitlements');
        same(200, $st);
        $row = array_values(array_filter($b['items'], static fn($x) => $x['uid'] === $u['bir']))[0];
        same('pending_approval', $row['status']);
        ok(array_key_exists('name', $row), 'ad var');

        [$st, $b] = $call('super', 'POST', '/v1/admin/entitlements/' . $u['bir'] . '/approve',
            ['mekke_start' => '2099-01-01', 'mekke_end' => '2099-01-10', 'medine_start' => '2099-01-10', 'medine_end' => '2099-01-15', 'mekke_hotel' => 'Otel M']);
        same(200, $st, json_encode($b));
        $x = $b['entitlement'];
        same(['active', '2099-01-01', 'Otel M', ''], [$x['status'], $x['mekke_start'], $x['mekke_hotel'], $x['medine_hotel']]);
        same(gmmktime(0, 0, 0, 1, 17, 2099), Db::epoch($x['paid_until']), 'son çıkış + 2 gün');
        [, $me] = $call('bir', 'GET', '/v1/me');
        same('2099-01-15', $me['entitlement']['medine_end'] ?? null, 'kullanıcı Full planını görür');
        [$st] = $call('super', 'POST', '/v1/admin/entitlements/' . $u['bir'] . '/approve', ['mekke_end' => '2000-01-01']);
        same(400, $st, 'geçmiş tarih');

        [$st, $b] = $call('super', 'POST', '/v1/admin/entitlements/' . $u['bir'] . '/extend');
        same(gmmktime(0, 0, 0, 2, 16, 2099), Db::epoch($b['entitlement']['paid_until']), '30 gün uzatma');
        [$st, $b] = $call('super', 'PUT', '/v1/admin/entitlements/' . $u['bir2'], ['paket' => 'aile', 'days' => 7]);
        same([200, 'aile', 'admin'], [$st, $b['entitlement']['paket'], $b['entitlement']['source']]);
        [$st] = $call('bir2', 'PUT', '/v1/admin/entitlements/' . $u['bir2'], ['paket' => 'aile', 'days' => 7]);
        same(403, $st);
        [$st] = $call('super', 'DELETE', '/v1/admin/entitlements/' . $u['bir2']);
        same(200, $st);
        [$st] = $call('super', 'DELETE', '/v1/admin/entitlements/' . $u['bir2']);
        same(404, $st);
        ok((int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'entitlement_update' AND target_id = ?", [$u['bir']]) >= 2, 'denetim kaydı');
    });

    test('P7 hesap silme: bireysel kendini siler; paket, takip, push, konum temizlenir', function () use ($world) {
        [$e, $u, $call] = $world();
        $call('bir', 'POST', '/v1/entitlements/full-request');
        $e->db->exec("INSERT INTO push_devices (user_id, platform, provider, token) VALUES (?, 'android', 'fcm', ?)", [$u['bir'], 'tok_' . uniq('x') . 'zzzzzzzz']);
        [$st] = $call('bir', 'DELETE', '/v1/users/' . $u['bir']);
        same(200, $st);
        same([0, 0], [
            (int)$e->db->value('SELECT count(*) FROM entitlements WHERE user_id = ?', [$u['bir']]),
            (int)$e->db->value('SELECT count(*) FROM push_devices WHERE user_id = ?', [$u['bir']]),
        ]);
        ok($e->db->value('SELECT deleted_at FROM users WHERE id = ?', [$u['bir']]) !== null);
    });
};
