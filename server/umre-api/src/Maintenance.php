<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * Veritabanı bakımı: süresi dolan kayıtları siler. İki yoldan çalışır:
 *  - bin/cleanup.php (Plesk zamanlanmış görevi varsa; önerilen saatte bir),
 *  - cron yoksa "piggyback": isteklerin ~1/maintenance_every kadarında, yanıt hazırlandıktan sonra.
 *    Danışma kilidi (pg_try_advisory_lock) aynı anda iki çalışmayı engeller; en sık
 *    maintenance_min_gap sn'de bir çalışır (system_kv 'maintenance.last').
 * Her silme LIMIT'li gruplar hâlinde: tek çalıştırma kısa sürer, kalan sonraki sefere kalır.
 */
final class Maintenance
{
    private const LOCK_KEY = 7_220_014_602;
    private const BATCH = 2000;

    public static function maybeRun(Services $s): void
    {
        $every = (int)($s->cfg['maintenance_every'] ?? 200);
        if ($every <= 0 || random_int(1, $every) !== 1) {
            return;
        }
        try {
            self::run($s->db(), $s->clock, (int)($s->cfg['maintenance_min_gap'] ?? 600), $s->cfg);
        } catch (\Throwable $e) {
            error_log('Bakım (piggyback) başarısız: ' . $e->getMessage());
        }
    }

    /**
     * @param int $minGap son çalışmadan bu kadar sn geçmediyse atla (0: her zaman çalış)
     * @param array<string,mixed> $cfg saklama süreleri (location_history_days; varsayılan 7)
     * @return array<string,int>|null silinen satır sayıları; kilit alınamadıysa/erken ise null
     */
    public static function run(Db $db, Clock $clock, int $minGap = 0, array $cfg = []): ?array
    {
        if ($db->value('SELECT pg_try_advisory_lock(?)', [self::LOCK_KEY]) !== true) {
            return null;
        }
        try {
            $now = $clock->now();
            if ($minGap > 0) {
                $last = $db->value("SELECT (value->>'t')::bigint FROM system_kv WHERE key = 'maintenance.last'");
                if ($last !== null && (int)$last > $now - $minGap) {
                    return null;
                }
            }
            $db->exec(
                "INSERT INTO system_kv (key, value) VALUES ('maintenance.last', ?::jsonb)
                 ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value",
                [json_encode(['t' => $now])]
            );
            $t = static fn(int $sec): string => Db::ts($now - $sec);
            $jobs = [
                // En uzun hız sınırı penceresi 1 gün (create_window).
                'rate_limit_hits' => ['DELETE FROM rate_limit_hits WHERE ctid IN (SELECT ctid FROM rate_limit_hits WHERE at < ? LIMIT ' . self::BATCH . ')', [$t(2 * 86400)]],
                'auth_attempts' => ['DELETE FROM auth_attempts WHERE key IN (SELECT key FROM auth_attempts WHERE expires_at < ? LIMIT ' . self::BATCH . ')', [$t(0)]],
                // Süresi dolmuş ya da 30 günden önce iptal edilmiş yenileme jetonları (yeniden kullanım tespiti için 30 gün saklanır).
                'auth_refresh_tokens' => ['DELETE FROM auth_refresh_tokens WHERE id IN (SELECT id FROM auth_refresh_tokens
                    WHERE expires_at < ? OR revoked_at < ? LIMIT ' . self::BATCH . ')', [$t(0), $t(30 * 86400)]],
                'rt_events' => ['DELETE FROM rt_events WHERE seq IN (SELECT seq FROM rt_events WHERE created_at < ? LIMIT ' . self::BATCH . ')', [$t(7 * 86400)]],
                'ilk_sifreler' => ['DELETE FROM ilk_sifreler WHERE user_id IN (SELECT user_id FROM ilk_sifreler WHERE expires_at < ? LIMIT ' . self::BATCH . ')', [$t(0)]],
                // P5: konum geçmişi (location_history_days, varsayılan 7; 0 ise hepsi), SOS aktarma kutusu 24 saat.
                'location_history' => ['DELETE FROM location_history WHERE id IN (SELECT id FROM location_history WHERE recorded_at < ? LIMIT ' . self::BATCH . ')',
                    [$t(max(0, (int)($cfg['location_history_days'] ?? 7)) * 86400)]],
                'client_errors' => ['DELETE FROM client_errors WHERE id IN (SELECT id FROM client_errors WHERE created_at < ? LIMIT ' . self::BATCH . ')', [$t(30 * 86400)]],
                'sos_relay' => ['DELETE FROM sos_relay WHERE (tag, pid) IN (SELECT tag, pid FROM sos_relay WHERE at < ? LIMIT ' . self::BATCH . ')', [$t(86400)]],
            ];
            $out = [];
            foreach ($jobs as $name => [$sql, $p]) {
                $out[$name] = $db->exec($sql, $p);
            }
            return $out;
        } finally {
            $db->run('SELECT pg_advisory_unlock(?)', [self::LOCK_KEY]);
        }
    }
}
