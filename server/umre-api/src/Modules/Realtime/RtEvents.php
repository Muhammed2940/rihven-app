<?php
declare(strict_types=1);

namespace UmreApi\Modules\Realtime;

use UmreApi\Db;

/**
 * rt_events yazımı (plan §2.2, aşama 1). Her yazma işlemi AYNI SQL işleminde olay ekler; olay yalnız
 * "yenile" sinyalidir, asıl veri ilgili REST ucundan çekilir. Kanal örnekleri: agency:<id>,
 * trip:<id>, user:<uid>, sohbet:<id>, hatim:<id>.
 */
final class RtEvents
{
    /** @param array<string,mixed> $payload küçük özet (gizli veri konmaz) */
    public static function publish(Db $db, string $kanal, string $tur, ?string $refId = null, array $payload = []): int
    {
        return (int)$db->value(
            'INSERT INTO rt_events (kanal, tur, ref_id, payload) VALUES (?, ?, ?, ?::jsonb) RETURNING seq',
            [$kanal, $tur, $refId, json_encode($payload === [] ? new \stdClass() : $payload, JSON_UNESCAPED_UNICODE)]
        );
    }
}
