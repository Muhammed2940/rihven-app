<?php
declare(strict_types=1);

// GET /v1/rt/poll (gerçek zaman, aşama 1: kısa yoklama). Yalnız auth_mode = 'pg'.
// İstek: ?k=agency:X,trip:Y&since=<seq>. Yanıt: {events:[{seq,k,tur,ref_id}], next}.
// since yok/0: geçmiş verilmez, yalnız güncel imleç (events: []). Yetkisiz/bilinmeyen kanal sessizce düşer.
// Kanal yetkileri boot.php'de (agency/trip/user); diğer modüller kendi boot.php'lerinde $s->rtChannel() çağırır.

use UmreApi\ApiException;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $r->get('/v1/rt/poll', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        $s->throttle('rt:' . $c->uid, 240, 60);
        $k = $q->query['k'] ?? '';
        $since = $q->query['since'] ?? '0';
        if ($since === '') {
            $since = '0';
        }
        if (!is_string($k) || !is_string($since) || preg_match('/^[0-9]{1,18}$/D', $since) !== 1) {
            throw new ApiException(400, 'invalid_request', 'k kanal listesi, since tamsayı olmalı.');
        }
        $chans = array_values(array_unique(array_filter(array_map('trim', explode(',', $k)), static fn($x) => $x !== '')));
        if (count($chans) > 20) {
            throw new ApiException(400, 'invalid_request', 'En çok 20 kanal.');
        }
        $db = $s->db();
        $since = (int)$since;
        if ($since === 0) {
            // Diziden: eski olaylar silinse de imleç geri gitmez; 003 göçü sayesinde en az 1.
            $cur = $db->value("SELECT COALESCE(pg_sequence_last_value(pg_get_serial_sequence('rt_events', 'seq')::regclass), 0)");
            return Json::ok(['events' => [], 'next' => max(1, (int)$cur)]);
        }
        $ok = array_values(array_filter($chans, static fn(string $ch): bool => $s->rtCan($c, $ch)));
        if ($ok === []) {
            return Json::ok(['events' => [], 'next' => $since]);
        }
        $rows = $db->all(
            'SELECT seq, kanal, tur, ref_id FROM rt_events WHERE kanal = ANY(?::text[]) AND seq > ? ORDER BY seq LIMIT 200',
            // Kanallar rtCan() denetiminden geçti: yalnız [a-z_:A-Za-z0-9.-], dizi sabitinde güvenli.
            ['{' . implode(',', array_map(static fn(string $x): string => '"' . $x . '"', $ok)) . '}', $since]
        );
        $events = array_map(static fn(array $e): array => ['seq' => (int)$e['seq'], 'k' => $e['kanal'], 'tur' => $e['tur'], 'ref_id' => $e['ref_id']], $rows);
        return Json::ok(['events' => $events, 'next' => $events === [] ? $since : end($events)['seq']]);
    });
};
