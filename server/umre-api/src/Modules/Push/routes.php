<?php
declare(strict_types=1);

// P6 push cihazları (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md "P6. Push".
//   POST   /v1/push/devices {provider, platform, token, app_version?, locale?}  → {device}
//          Aynı (provider, token) varsa günceller ve bu kullanıcıya devreder; kapalıysa açar.
//   DELETE /v1/push/devices/{id}  (sahibi ya da süper; çıkışta)
// Gönderim: bin/push_gonder.php (src/Push/PushQueue.php).

use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $maxDevices = 10;
    $dto = static fn(array $d): array => [
        'id' => $d['id'], 'provider' => $d['provider'], 'platform' => $d['platform'],
        'app_version' => $d['app_version'], 'locale' => $d['locale'],
        'created_at' => Db::iso($d['created_at']), 'last_seen_at' => Db::iso($d['last_seen_at']),
    ];

    $r->post('/v1/push/devices', static function (Request $q) use ($s, $dto, $maxDevices) {
        $c = $s->auth()->authenticate($q);
        $s->throttle('push.dev:' . $c->uid, 60, 3600);
        $b = Json::body($q);
        $extra = array_diff(array_keys($b), ['provider', 'platform', 'token', 'app_version', 'locale']);
        if ($extra !== []) {
            throw In::bad('İzin verilmeyen alan: ' . implode(', ', $extra) . '.');
        }
        $provider = In::str($b, 'provider', 20);
        $platform = In::str($b, 'platform', 20);
        if (!in_array($provider, ['fcm', 'apns', 'unifiedpush'], true) || !in_array($platform, ['android', 'ios', 'web'], true)) {
            throw In::bad('provider fcm|apns|unifiedpush, platform android|ios|web olmalı.');
        }
        $token = In::str($b, 'token', 4096, 8);
        $ver = In::optStr($b, 'app_version', 40);
        $loc = In::optStr($b, 'locale', 10);
        $now = Db::ts($s->clock->now());
        $row = $s->db()->tx(static function (Db $d) use ($c, $provider, $platform, $token, $ver, $loc, $now, $maxDevices): array {
            $row = (array)$d->one(
                'INSERT INTO push_devices (provider, platform, token, user_id, app_version, locale, created_at, last_seen_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                 ON CONFLICT (provider, token) DO UPDATE SET user_id = EXCLUDED.user_id, platform = EXCLUDED.platform,
                   app_version = EXCLUDED.app_version, locale = EXCLUDED.locale, last_seen_at = EXCLUDED.last_seen_at,
                   disabled_at = NULL, fail_count = 0
                 RETURNING *',
                [$provider, $platform, $token, $c->uid, $ver, $loc, $now, $now]
            );
            // Eski cihazlar birikmesin: kişi başına en yeni [maxDevices] cihaz.
            $d->exec(
                'DELETE FROM push_devices WHERE user_id = ? AND id NOT IN (
                   SELECT id FROM push_devices WHERE user_id = ? ORDER BY last_seen_at DESC, id LIMIT ?)',
                [$c->uid, $c->uid, $maxDevices]
            );
            return $row;
        });
        return Json::ok(['device' => $dto($row)]);
    });

    $r->delete('/v1/push/devices/{id}', static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);
        if (!In::isId($p['id'] ?? null)) {
            throw In::notFound('Cihaz');
        }
        $n = $c->isSuper()
            ? $s->db()->exec('DELETE FROM push_devices WHERE id = ?', [$p['id']])
            : $s->db()->exec('DELETE FROM push_devices WHERE id = ? AND user_id = ?', [$p['id'], $c->uid]);
        if ($n === 0) {
            throw In::notFound('Cihaz');
        }
        return Json::ok(['ok' => true]);
    });
};
