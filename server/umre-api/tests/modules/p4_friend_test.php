<?php
declare(strict_types=1);

// P4 Arkadaş Takibi E2E posta kutusu: database.rules.json friend_* +
// tool/rules-test/arkadas_rules.test.mjs davranışları. Sunucu içerik görmez (opak paketler).

namespace UmreApi\Tests;

use UmreApi\Request;

return static function (): void {
    $tok = static fn(PgEnv $e, array $u): string => $e->api->services()->tokens()->issue($u['id'], 'pin', 1, 'p4-' . $u['id'], $e->clock->now());
    $get = static function (PgEnv $e, string $path, string $t, array $query = []): array {
        $r = $e->api->handle(new Request('GET', $path, ['authorization' => 'Bearer ' . $t], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    $pub = str_repeat('P', 43);
    $invite = static function (PgEnv $e, string $t, array $over = []) use ($pub): array {
        $b = $over + [
            'invite_id' => 'inv' . bin2hex(random_bytes(5)),
            'secret' => bin2hex(random_bytes(12)),
            'expires_at' => ($e->clock->now() + 3600) * 1000,
            'code' => \UmreApi\Modules\Arkadas\ArkadasService::newCode(),
            'name' => 'Ayşe',
            'pub' => $pub,
        ];
        [$st, $r] = pgCall($e, 'POST', '/v1/friend/invites', $b, $t);
        same(201, $st, 'davet: ' . json_encode($r));
        return $b;
    };
    $req = static fn(array $owner, array $inv, array $over = []) => $over + [
        'owner_uid' => $owner['id'], 'invite_id' => $inv['invite_id'], 'secret' => $inv['secret'],
        'name' => 'Ali', 'pub' => $pub, 'key_packet' => 'anahtar-zarfi',
    ];

    test('P4 friend: davet + kod, kod arama, süre sınırı, yalnız oluşturma/silme', function () use ($tok, $get, $invite) {
        $e = pgEnv();
        $o = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $x = pgUser($e, 'misafir', pgAgency($e));
        $to = $tok($e, $o);
        $now = $e->clock->now();
        same(400, pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'kisa', 'secret' => str_repeat('s', 16), 'expires_at' => ($now + 60) * 1000], $to)[0], 'davet kimliği');
        same(400, pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'davet0001', 'secret' => 'kisa', 'expires_at' => ($now + 60) * 1000], $to)[0], 'sır kısa');
        same(400, pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'davet0001', 'secret' => str_repeat('s', 16), 'expires_at' => ($now + 86401) * 1000], $to)[0], 'en çok 24 saat');
        same(400, pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'davet0001', 'secret' => str_repeat('s', 16), 'expires_at' => ($now - 1) * 1000], $to)[0], 'geçmiş');
        same(400, pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'davet0001', 'secret' => str_repeat('s', 16), 'expires_at' => ($now + 60) * 1000, 'code' => 'ABCD0OIL', 'pub' => 'x'], $to)[0], 'kod alfabesi');
        $inv = $invite($e, $to);
        same(409, pgCall($e, 'POST', '/v1/friend/invites', $inv, $to)[0], 'var olan davetin üstüne yazılmaz');
        [$st, $c] = $get($e, '/v1/friend/codes/' . $inv['code'], $tok($e, $x));
        same([200, $o['id'], $inv['invite_id'], 'Ayşe', $inv['secret'], $inv['expires_at']], [$st, $c['owner'], $c['invite'], $c['name'], $c['secret'], $c['expires_at']]);
        same(401, pgCall($e, 'GET', '/v1/friend/codes/' . $inv['code'])[0]);
        $inv2 = $invite($e, $tok($e, $x), ['code' => \UmreApi\Modules\Arkadas\ArkadasService::newCode()]);
        [$st] = pgCall($e, 'POST', '/v1/friend/invites', ['invite_id' => 'baska0001'] + $inv2, $to);
        same(409, $st, 'başkasının kodu alınamaz');
        $e->clock->advance(3601);
        same(404, $get($e, '/v1/friend/codes/' . $inv['code'], $tok($e, $x))[0], 'süresi dolan kod');
        same(200, pgCall($e, 'DELETE', '/v1/friend/invites/' . $inv['invite_id'], null, $tok($e, $o))[0]);
        same(0, (int)$e->db->value('SELECT count(*) FROM friend_codes WHERE code = ?', [$inv['code']]), 'kod davetle silinir');
    });

    test('P4 friend: istek kuralları (sır, süre, tek kullanım), gelen kutusu, onay ve ret', function () use ($tok, $get, $invite, $req) {
        $e = pgEnv();
        $o = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $r1 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $r2 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $inv = $invite($e, $tok($e, $o));
        same(403, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv, ['secret' => str_repeat('y', 24)]), $tok($e, $r1))[0], 'yanlış sır');
        same(403, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv, ['invite_id' => 'yokdavet01']), $tok($e, $r1))[0], 'olmayan davet');
        same(400, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv), $tok($e, $o))[0], 'kendine istek');
        same(400, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv, ['pub' => 'kisa']), $tok($e, $r1))[0], 'pub 40-64');
        same(201, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv), $tok($e, $r1))[0]);
        same($r1['id'], $e->db->value('SELECT used_by FROM friend_invites WHERE owner_uid = ? AND invite_id = ?', [$o['id'], $inv['invite_id']]));
        same(403, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv), $tok($e, $r2))[0], 'kullanılmış davet');
        same(1, (int)$e->db->value('SELECT count(*) FROM friend_links WHERE owner_uid = ? AND friend_uid = ?', [$r1['id'], $o['id']]), 'isteyenin bağı');
        [, $in] = $get($e, '/v1/friend/inbox', $tok($e, $o));
        same([[$r1['id'], 'Ali', $inv['invite_id'], $inv['secret']]], array_map(static fn($x) => [$x['requester_uid'], $x['name'], $x['invite_id'], $x['secret']], $in['requests']));
        same([[$r1['id'], 'anahtar-zarfi']], array_map(static fn($x) => [$x['from_uid'], $x['p']], $in['keys']));
        same([], $get($e, '/v1/friend/inbox', $tok($e, $r2))[1]['requests'], 'başkasının kutusu görünmez');
        // Süresi dolmuş davet.
        $inv2 = $invite($e, $tok($e, $o), ['code' => \UmreApi\Modules\Arkadas\ArkadasService::newCode(), 'expires_at' => ($e->clock->now() + 60) * 1000]);
        $e->clock->advance(61);
        same(403, pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv2), $tok($e, $r2))[0], 'süresi dolmuş davet');
        // Onay: bağım + zarfım + istek silinir.
        same(200, pgCall($e, 'POST', '/v1/friend/requests/' . $r1['id'] . '/accept', ['key_packet' => 'benim-zarfim'], $tok($e, $o))[0]);
        same(1, (int)$e->db->value('SELECT count(*) FROM friend_links WHERE owner_uid = ? AND friend_uid = ?', [$o['id'], $r1['id']]));
        same([], $get($e, '/v1/friend/inbox', $tok($e, $o))[1]['requests']);
        same(['benim-zarfim'], array_column($get($e, '/v1/friend/inbox', $tok($e, $r1))[1]['keys'], 'p'));
        // Ret.
        $inv3 = $invite($e, $tok($e, $o), ['code' => \UmreApi\Modules\Arkadas\ArkadasService::newCode()]);
        pgCall($e, 'POST', '/v1/friend/requests', $req($o, $inv3), $tok($e, $r2));
        same(200, pgCall($e, 'DELETE', '/v1/friend/requests/' . $r2['id'], null, $tok($e, $o))[0]);
        same(0, (int)$e->db->value('SELECT count(*) FROM friend_requests WHERE owner_uid = ?', [$o['id']]));
    });

    test('P4 friend yarışı: aynı davete 6 kişi aynı anda istek -> tek kullanım', function () use ($tok, $invite, $req) {
        $e = pgEnv();
        $o = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $inv = $invite($e, $tok($e, $o));
        $toks = [];
        for ($i = 0; $i < 6; $i++) {
            $toks[] = $tok($e, pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']));
        }
        $res = parallel(6, fn(int $i) => ['method' => 'POST', 'path' => '/v1/friend/requests', 'body' => $req($o, $inv), 'token' => $toks[$i]], pgCfg(), $e->clock->now());
        same(1, count(array_filter($res, static fn($r) => $r['status'] === 201)), json_encode(array_column($res, 'status')));
        same(1, (int)$e->db->value('SELECT count(*) FROM friend_requests WHERE owner_uid = ?', [$o['id']]));
    });

    test('P4 friend: anahtar, mesaj, konum yetkisi; arkadaşlıktan çıkma', function () use ($tok, $get, $invite, $req) {
        $e = pgEnv();
        $a = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $b = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $z = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $ta = $tok($e, $a);
        $tb = $tok($e, $b);
        $tz = $tok($e, $z);
        same(403, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $b['id'], 'p' => 'm'], $ta)[0], 'bağ yokken mesaj yok');
        $inv = $invite($e, $tb);
        pgCall($e, 'POST', '/v1/friend/requests', $req($b, $inv), $ta);
        // a -> b bağı var, b -> a yok ama istek var: mesaj yazılabilir.
        [$st, $m] = pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $b['id'], 'p' => 'paket1'], $ta);
        same(201, $st);
        ok(preg_match('/^[A-Za-z0-9_-]{8,40}$/', $m['id']) === 1);
        same(403, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $a['id'], 'p' => 'paket'], $tb)[0], 'b henüz a bağını yazmadı');
        pgCall($e, 'POST', '/v1/friend/requests/' . $a['id'] . '/accept', ['key_packet' => 'zarf-b'], $tb);
        same(201, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $a['id'], 'p' => 'paket2'], $tb)[0]);
        same(400, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $a['id'], 'p' => str_repeat('x', 1401)], $tb)[0]);
        same(400, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $a['id'], 'p' => 'p', 'from' => $z['id']], $tb)[0], 'başkası adına yok');
        [, $in] = $get($e, '/v1/friend/inbox', $ta);
        same([[$b['id'], 'paket2', false]], array_map(static fn($x) => [$x['from_uid'], $x['p'], $x['u']], $in['msgs']));
        same(200, pgCall($e, 'DELETE', '/v1/friend/msgs/' . $in['msgs'][0]['id'], null, $tz)[0], 'yabancı silme sessiz');
        same(1, count($get($e, '/v1/friend/inbox', $ta)[1]['msgs']), 'yabancı başkasının mesajını silemez');
        pgCall($e, 'DELETE', '/v1/friend/msgs/' . $in['msgs'][0]['id'], null, $ta);
        same([], $get($e, '/v1/friend/inbox', $ta)[1]['msgs'], 'alıcı siler');
        // Anahtar: ilk yazım serbest (kendi bağını yazar), üzerine yazma karşılıklılık ister.
        same(200, pgCall($e, 'PUT', '/v1/friend/keys/' . $a['id'], ['p' => 'z1'], $tz)[0], 'ilk yazım');
        same(403, pgCall($e, 'PUT', '/v1/friend/keys/' . $a['id'], ['p' => 'z2'], $tz)[0], 'karşılıksız üzerine yazma');
        same(200, pgCall($e, 'PUT', '/v1/friend/keys/' . $a['id'], ['p' => 'zarf-b2'], $tb)[0], 'arkadaş anahtarını yeniler');
        same(400, pgCall($e, 'PUT', '/v1/friend/keys/' . $a['id'], ['p' => str_repeat('k', 701)], $tb)[0]);
        // Konum: kendisi yazar, bağlı arkadaş okur.
        same(403, pgCall($e, 'PUT', '/v1/friend/fixes/' . $b['id'], ['p' => 'konum'], $ta)[0], 'başkası adına konum');
        same(200, pgCall($e, 'PUT', '/v1/friend/fixes/' . $a['id'], ['p' => 'konum-a'], $ta)[0]);
        same(400, pgCall($e, 'PUT', '/v1/friend/fixes/' . $a['id'], ['p' => str_repeat('k', 401)], $ta)[0]);
        same([200, 'konum-a'], [$get($e, '/v1/friend/fixes/' . $a['id'], $tb)[0], $get($e, '/v1/friend/fixes/' . $a['id'], $tb)[1]['p'] ?? null], 'a -> b bağı: b okur');
        same(403, $get($e, '/v1/friend/fixes/' . $a['id'], $tz)[0], 'z okuyamaz (z -> a bağı yetmez)');
        same(404, $get($e, '/v1/friend/fixes/' . $b['id'], $ta)[0], 'b konum yazmamış');
        $s = $e->api->services();
        $cz = \UmreApi\Auth\Ctx::fromUser(['id' => $z['id'], 'user_type' => 'misafir'], 'pin', false);
        $cb = \UmreApi\Auth\Ctx::fromUser(['id' => $b['id'], 'user_type' => 'misafir'], 'pin', false);
        ok($s->rtCan($cb, 'friend_fix:' . $a['id']) && !$s->rtCan($cz, 'friend_fix:' . $a['id']), 'friend_fix kanalı');
        ok($s->rtCan($cb, 'friend:' . $b['id']) && !$s->rtCan($cb, 'friend:' . $a['id']), 'friend kanalı yalnız kendi');
        // Ayrılma bildirimi (u) yalnız kendi bağı varken; sonra iki yöndeki bağ ve anahtarlar silinir.
        same(201, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $b['id'], 'p' => 'gule', 'u' => true], $ta)[0]);
        same(200, pgCall($e, 'DELETE', '/v1/friend/links/' . $b['id'], null, $ta)[0]);
        same(0, (int)$e->db->value('SELECT count(*) FROM friend_links WHERE (owner_uid = ? AND friend_uid = ?) OR (owner_uid = ? AND friend_uid = ?)', [$a['id'], $b['id'], $b['id'], $a['id']]));
        same(0, (int)$e->db->value('SELECT count(*) FROM friend_keys WHERE (recipient_uid = ? AND sender_uid = ?) OR (recipient_uid = ? AND sender_uid = ?)', [$a['id'], $b['id'], $b['id'], $a['id']]));
        same(403, $get($e, '/v1/friend/fixes/' . $a['id'], $tb)[0], 'bağ silinince konum okunamaz');
        same(403, pgCall($e, 'POST', '/v1/friend/msgs', ['to' => $b['id'], 'p' => 'x', 'u' => true], $ta)[0], 'bağ yoksa ayrılma bildirimi de yok');
        same(200, pgCall($e, 'DELETE', '/v1/friend/fixes/' . $a['id'], null, $ta)[0]);
        same(0, (int)$e->db->value('SELECT count(*) FROM friend_fixes WHERE user_id = ?', [$a['id']]));
    });
};
