<?php
declare(strict_types=1);

// P4 mesajlaşma ve arkadaşlık: firestore.rules MESAJLAŞMA + ARKADAŞ MESAJLAŞMASI,
// tool/rules-test/mesaj_rules.test.mjs ve arkadas_mesaj_rules.test.mjs davranışları.

namespace UmreApi\Tests;

use UmreApi\Request;

return static function (): void {
    $tok = static fn(PgEnv $e, array $u): string => $e->api->services()->tokens()->issue($u['id'], 'pin', 1, 'p4-' . $u['id'], $e->clock->now());
    $get = static function (PgEnv $e, string $path, array $query, string $t): array {
        $r = $e->api->handle(new Request('GET', $path, ['authorization' => 'Bearer ' . $t], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    $send = static fn(PgEnv $e, string $sid, string $t, array $b = []) => pgCall($e, 'POST', "/v1/sohbetler/$sid/mesajlar", $b + ['metin' => 'Selam'], $t);
    $shopUser = static function (PgEnv $e, ?string $ag): array {
        $shop = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, name, agency_id) VALUES (?, ?, ?)', [$shop, 'Dükkan', $ag]);
        return pgUser($e, 'esnaf', $ag, ['shop_id' => $shop]);
    };
    /** İki kişiyi kodla arkadaş yapar; [arkadaşlık id, sohbet id]. */
    $friends = static function (PgEnv $e, array $x, array $y) use ($tok): array {
        [$st, $k] = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $y));
        same(200, $st);
        [$st, $r] = pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k['kod']], $tok($e, $x));
        same(201, $st);
        same(200, pgCall($e, 'POST', "/v1/arkadasliklar/{$r['arkadaslik']['id']}/kabul", null, $tok($e, $y))[0]);
        [$st, $s] = pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'arkadas', 'karsi_uid' => $y['id']], $tok($e, $x));
        same(200, $st);
        return [$r['arkadaslik']['id'], $s['sohbet']['id']];
    };

    test('P4 sohbet: acente grubu yetkisi (aynı acente, esnaf/acentesiz/başka acente yok), mesaj doğrulama', function () use ($tok, $get, $send, $shopUser) {
        $e = pgEnv();
        $A = pgAgency($e);
        $B = pgAgency($e);
        $g1 = pgUser($e, 'misafir', $A);
        $g2 = pgUser($e, 'misafir', $A);
        $g3 = pgUser($e, 'misafir', $B);
        $esn = $shopUser($e, $A);
        $bos = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $gid = 'ag_' . $A;
        same(403, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'grup'], $tok($e, $esn))[0], 'esnaf grup açamaz');
        same(403, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'grup'], $tok($e, $bos))[0], 'acentesiz grup açamaz');
        same(404, $get($e, "/v1/sohbetler/$gid", [], $tok($e, $g1))[0], 'olmayan grup');
        [$st, $r] = pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'grup'], $tok($e, $g1));
        same([200, $gid, 'grup', $A], [$st, $r['sohbet']['id'], $r['sohbet']['tur'], $r['sohbet']['agency_id']]);
        same(200, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'grup'], $tok($e, $g2))[0], 'ikinci açış güvenli');
        same(404, $get($e, "/v1/sohbetler/$gid", [], $tok($e, $g3))[0], 'B acentesi A grubunu okuyamaz');
        same(404, $get($e, "/v1/sohbetler/$gid", [], $tok($e, $esn))[0], 'esnaf okuyamaz');
        same(404, $send($e, $gid, $tok($e, $g3))[0], 'B acentesi yazamaz');
        same(404, $get($e, "/v1/sohbetler/$gid/mesajlar", [], $tok($e, $g3))[0]);
        [$st, $r] = $send($e, $gid, $tok($e, $g2), ['onizleme' => 'Ali: Selam']);
        same(201, $st);
        same([$g2['id'], 'Ad ' . $g2['id'], 'yazi', 'Selam'], [$r['mesaj']['gonderen'], $r['mesaj']['gonderen_ad'], $r['mesaj']['tur'], $r['mesaj']['metin']]);
        ok(preg_match('/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/', $r['mesaj']['zaman']) === 1, 'milisaniyeli sunucu zamanı');
        same(400, $send($e, $gid, $tok($e, $g1), ['metin' => str_repeat('a', 2001)])[0], '2000 sınırı');
        same(400, $send($e, $gid, $tok($e, $g1), ['metin' => '   '])[0], 'boş mesaj');
        same(400, $send($e, $gid, $tok($e, $g1), ['tur' => 'konum', 'metin' => 'Konumum'])[0], 'konum lat/lng ister');
        same(400, $send($e, $gid, $tok($e, $g1), ['tur' => 'konum', 'metin' => 'Konumum', 'lat' => 'a', 'lng' => 39.8])[0]);
        same(400, $send($e, $gid, $tok($e, $g1), ['foto' => 'x'])[0], 'bilinmeyen alan');
        same(400, $send($e, $gid, $tok($e, $g1), ['zaman' => '2020-01-01T00:00:00Z'])[0], 'istemci zamanı yok');
        same(400, $send($e, $gid, $tok($e, $g1), ['gonderen' => $g2['id']])[0], 'başkası adına gönderilemez');
        [$st, $r] = $send($e, $gid, $tok($e, $g1), ['tur' => 'konum', 'metin' => 'Konumum', 'lat' => 21.4, 'lng' => 39.8]);
        same([201, 21.4, 39.8], [$st, $r['mesaj']['lat'], $r['mesaj']['lng']]);
        [, $l] = $get($e, "/v1/sohbetler/$gid/mesajlar", [], $tok($e, $g2));
        same(['Konumum', 'Selam'], array_column($l['items'], 'metin'), 'en yeni üstte');
        [, $s] = $get($e, "/v1/sohbetler/$gid", [], $tok($e, $g2));
        same(['Konumum', $g1['id']], [$s['sohbet']['son_mesaj']['metin'], $s['sohbet']['son_mesaj']['gonderen']], 'son_mesaj sunucuda, mesajla aynı işlemde');
        same(1, $s['sohbet']['okunmamis']);
        same([], $s['sohbet']['uyeler'], 'grup üyeleri listelenmez');
    });

    test('P4 sohbet: grup ilk mesajda oluşur; tekrar gönderim (istemci_id) güvenli; okundu; liste ve rozet', function () use ($tok, $get, $send) {
        $e = pgEnv();
        $A = pgAgency($e);
        $g1 = pgUser($e, 'misafir', $A);
        $g2 = pgUser($e, 'misafir', $A);
        $gid = 'ag_' . $A;
        [$st, $r1] = $send($e, $gid, $tok($e, $g1), ['istemci_id' => 'cid-00000001']);
        same(201, $st, 'grup yoksa ilk mesajla açılır');
        [$st, $r2] = $send($e, $gid, $tok($e, $g1), ['istemci_id' => 'cid-00000001', 'metin' => 'farklı']);
        same([200, $r1['mesaj']['id']], [$st, $r2['mesaj']['id']], 'aynı istemci_id aynı mesaj');
        same(1, (int)$e->db->value('SELECT count(*) FROM mesajlar WHERE sohbet_id = ?', [$gid]));
        $send($e, $gid, $tok($e, $g1), ['metin' => 'iki']);
        [, $l] = $get($e, '/v1/sohbetler', [], $tok($e, $g2));
        same([$gid], array_column($l['items'], 'id'));
        same(2, $l['items'][0]['okunmamis']);
        [, $l1] = $get($e, '/v1/sohbetler', [], $tok($e, $g1));
        same(0, $l1['items'][0]['okunmamis'], 'gönderen okumuş sayılır');
        [$st, $r] = pgCall($e, 'POST', "/v1/sohbetler/$gid/okundu", null, $tok($e, $g2));
        same([200, 0], [$st, $r['sohbet']['okunmamis']]);
        ok(isset($r['sohbet']['okundu'][$g2['id']]), 'kendi okundu zamanı');
        [, $l] = $get($e, '/v1/sohbetler', [], $tok($e, $g1));
        same([$g1['id']], array_keys((array)$l['items'][0]['okundu']), 'grupta başkasının okundu bilgisi yok');
        // after_seq ile artımlı çekme.
        $seq = $r['sohbet']['son_mesaj']['seq'];
        $send($e, $gid, $tok($e, $g1), ['metin' => 'üç']);
        [, $n] = $get($e, "/v1/sohbetler/$gid/mesajlar", ['after_seq' => (string)$seq], $tok($e, $g2));
        same(['üç'], array_column($n['items'], 'metin'));
        [, $o] = $get($e, "/v1/sohbetler/$gid/mesajlar", ['before_seq' => (string)$seq, 'limit' => '5'], $tok($e, $g2));
        same(['Selam'], array_column($o['items'], 'metin'));
        same(400, $get($e, "/v1/sohbetler/$gid/mesajlar", ['after_seq' => 'x'], $tok($e, $g2))[0]);
    });

    test('P4 sohbet: birebir (dm) yalnız aynı acente ve iki üye; silme yetkisi', function () use ($tok, $get, $send) {
        $e = pgEnv();
        $A = pgAgency($e);
        $B = pgAgency($e);
        $g1 = pgUser($e, 'misafir', $A);
        $g2 = pgUser($e, 'misafir', $A);
        $g3 = pgUser($e, 'misafir', $B);
        $adm = pgUser($e, 'acente_admin', $A);
        same(404, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g3['id']], $tok($e, $g1))[0], 'farklı acenteyle birebir yok');
        same(400, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g1['id']], $tok($e, $g1))[0], 'kendisiyle yok');
        same(400, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g2['id'], 'adlar' => []], $tok($e, $g1))[0]);
        [$st, $r] = pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g2['id']], $tok($e, $g1));
        same(200, $st);
        $did = $r['sohbet']['id'];
        same(\UmreApi\Modules\Sohbet\SohbetService::dmId($g1['id'], $g2['id']), $did);
        $want = [$g1['id'], $g2['id']];
        sort($want, SORT_STRING);
        same($want, $r['sohbet']['uyeler']);
        same('Ad ' . $g2['id'], $r['sohbet']['adlar'][$g2['id']], 'ad sunucudan');
        same($did, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g1['id']], $tok($e, $g2))[1]['sohbet']['id'], 'karşı taraf aynı sohbeti açar');
        same(201, $send($e, $did, $tok($e, $g2))[0]);
        same(404, $get($e, "/v1/sohbetler/$did", [], $tok($e, $adm))[0], 'üye olmayan acente admini birebiri okuyamaz');
        same(404, $get($e, "/v1/sohbetler/$did/mesajlar", [], $tok($e, $adm))[0]);
        same(404, $send($e, $did, $tok($e, $adm))[0]);
        same(404, $send($e, 'dm_yanlis_kimlik', $tok($e, $g1))[0]);
        [, $l] = $get($e, '/v1/sohbetler', [], $tok($e, $g1));
        same([$did], array_column($l['items'], 'id'));
        [, $l] = $get($e, '/v1/sohbetler', ['tur' => 'dm'], $tok($e, $g1));
        same(1, $l['items'][0]['okunmamis'], 'alıcıda okunmamış');
        same(0, $get($e, '/v1/sohbetler', ['tur' => 'dm'], $tok($e, $g2))[1]['items'][0]['okunmamis'], 'gönderende yok');
        // okundu: birebirde karşı tarafın okundu zamanı görünür (✓✓).
        pgCall($e, 'POST', "/v1/sohbetler/$did/okundu", ['seq' => 999999], $tok($e, $g1));
        [, $s] = $get($e, "/v1/sohbetler/$did", [], $tok($e, $g2));
        ok(isset($s['sohbet']['okundu'][$g1['id']]), 'karşı tarafın okundu bilgisi');
        // silme: kendi mesajı; grupta acente yetkilisi her mesajı.
        $gid = 'ag_' . $A;
        [, $m] = $send($e, $gid, $tok($e, $g2));
        same(403, pgCall($e, 'DELETE', "/v1/sohbetler/$gid/mesajlar/{$m['mesaj']['id']}", null, $tok($e, $g1))[0], 'başkasının mesajı');
        same(200, pgCall($e, 'DELETE', "/v1/sohbetler/$gid/mesajlar/{$m['mesaj']['id']}", null, $tok($e, $adm))[0], 'acente yetkilisi siler');
        [, $m] = $send($e, $gid, $tok($e, $g1));
        same(200, pgCall($e, 'DELETE', "/v1/sohbetler/$gid/mesajlar/{$m['mesaj']['id']}", null, $tok($e, $g1))[0], 'kendi mesajı');
        same(404, pgCall($e, 'DELETE', "/v1/sohbetler/$gid/mesajlar/{$m['mesaj']['id']}", null, $tok($e, $g1))[0]);
        same(404, pgCall($e, 'DELETE', "/v1/sohbetler/$gid/mesajlar/x", null, $tok($e, $g3))[0], 'başka acente');
        same(405, pgCall($e, 'PATCH', "/v1/sohbetler/$gid/mesajlar/x", ['metin' => 'y'], $tok($e, $g1))[0], 'mesaj düzenlenemez');
    });

    test('P4 arkadaş kodu: üretim, tekil, ad güncelleme, yenileme, arama, esnaf yasak', function () use ($tok, $get, $shopUser) {
        $e = pgEnv();
        $b1 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $b2 = pgUser($e, 'misafir', pgAgency($e));
        $esn = $shopUser($e, null);
        same(404, $get($e, '/v1/arkadas-kodlari', [], $tok($e, $b1))[0], 'henüz kod yok');
        [$st, $k] = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $b1));
        same(200, $st);
        ok(preg_match('/^[A-HJKMNP-Z2-9]{8}$/', $k['kod']) === 1, 'alfabe');
        same($k['kod'], pgCall($e, 'POST', '/v1/arkadas-kodlari', [], $tok($e, $b1))[1]['kod'], 'ikinci çağrı aynı kod');
        $e->db->exec('UPDATE users SET user_name = ? WHERE id = ?', ['Yeni Ad', $b1['id']]);
        same('Yeni Ad', pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $b1))[1]['ad'], 'ad güncellenir');
        same(['kod' => $k['kod'], 'uid' => $b1['id'], 'ad' => 'Yeni Ad'], $get($e, '/v1/arkadas-kodlari/' . $k['kod'], [], $tok($e, $b2))[1]);
        same(404, $get($e, '/v1/arkadas-kodlari/ABCD0OIL', [], $tok($e, $b2))[0], 'karışan karakter');
        same(404, $get($e, '/v1/arkadas-kodlari/ZZZZ9999', [], $tok($e, $b2))[0]);
        same(403, pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $esn))[0], 'esnaf kod açamaz');
        $adsiz = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $e->db->exec('UPDATE users SET user_name = ? WHERE id = ?', ['  ', $adsiz['id']]);
        same([400, 'name_required'], (static fn($r) => [$r[0], $r[1]['error']])(pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $adsiz))), 'adsız kod açamaz');
        same(403, $get($e, '/v1/arkadas-kodlari/' . $k['kod'], [], $tok($e, $esn))[0]);
        same(401, pgCall($e, 'GET', '/v1/arkadas-kodlari/' . $k['kod'])[0], 'girişsiz');
        [, $y] = pgCall($e, 'POST', '/v1/arkadas-kodlari', ['yenile' => true], $tok($e, $b1));
        ok($y['kod'] !== $k['kod'], 'yeni kod');
        same(404, $get($e, '/v1/arkadas-kodlari/' . $k['kod'], [], $tok($e, $b2))[0], 'eski kod geçersiz');
        same(404, pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k['kod']], $tok($e, $b2))[0], 'eski kodla istek atılamaz');
        same(1, (int)$e->db->value('SELECT count(*) FROM arkadas_kodlari WHERE uid = ?', [$b1['id']]));
        same(200, pgCall($e, 'DELETE', '/v1/arkadas-kodlari', null, $tok($e, $b1))[0]);
        same(404, $get($e, '/v1/arkadas-kodlari', [], $tok($e, $b1))[0]);
    });

    test('P4 arkadaşlık: istek, tekrar, karşılıklı istek kabul, yalnız karşı taraf kabul eder, üçüncü kişi yok', function () use ($tok, $get) {
        $e = pgEnv();
        $b1 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $b2 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $b3 = pgUser($e, 'misafir', pgAgency($e));
        [, $k1] = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $b1));
        [, $k2] = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $b2));
        same(400, pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k1['kod']], $tok($e, $b1))[0], 'kendini ekleyemez');
        same(404, pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => 'ZZZZ9999'], $tok($e, $b1))[0], 'olmayan kod');
        same(400, pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k2['kod'], 'durum' => 'kabul'], $tok($e, $b1))[0], 'doğrudan kabul alanı yok');
        [$st, $r] = pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k2['kod']], $tok($e, $b1));
        same([201, 'gonderildi', 'bekliyor', $b1['id']], [$st, $r['sonuc'], $r['arkadaslik']['durum'], $r['arkadaslik']['isteyen']]);
        $fid = $r['arkadaslik']['id'];
        same('Ad ' . $b1['id'], $r['arkadaslik']['adlar'][$b1['id']], 'kendi adı sunucudan');
        same('zaten_gonderildi', pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k2['kod']], $tok($e, $b1))[1]['sonuc']);
        same(403, pgCall($e, 'POST', "/v1/arkadasliklar/$fid/kabul", null, $tok($e, $b1))[0], 'isteyen kendi isteğini kabul edemez');
        same(404, pgCall($e, 'POST', "/v1/arkadasliklar/$fid/kabul", null, $tok($e, $b3))[0], 'üçüncü kişi kabul edemez');
        same(404, pgCall($e, 'DELETE', "/v1/arkadasliklar/$fid", null, $tok($e, $b3))[0], 'üçüncü kişi silemez');
        same([], $get($e, '/v1/arkadasliklar', [], $tok($e, $b3))[1]['items'], 'üçüncü kişi listede görmez');
        same(403, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'arkadas', 'karsi_uid' => $b2['id']], $tok($e, $b1))[0], 'kabul olmadan sohbet açılamaz');
        [, $l] = $get($e, '/v1/arkadasliklar', [], $tok($e, $b2));
        same([$fid], array_column($l['items'], 'id'));
        // Karşı taraf da benim koduma istek atarsa doğrudan kabul.
        [$st, $r] = pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k1['kod']], $tok($e, $b2));
        same([200, 'kabul_edildi', 'kabul'], [$st, $r['sonuc'], $r['arkadaslik']['durum']]);
        same('zaten_arkadas', pgCall($e, 'POST', '/v1/arkadasliklar', ['kod' => $k2['kod']], $tok($e, $b1))[1]['sonuc']);
        same(200, pgCall($e, 'POST', "/v1/arkadasliklar/$fid/kabul", null, $tok($e, $b2))[0], 'kabul edilmişi tekrar kabul güvenli');
        same(200, pgCall($e, 'DELETE', "/v1/arkadasliklar/$fid", null, $tok($e, $b1))[0], 'taraf siler');
        same([], $get($e, '/v1/arkadasliklar', [], $tok($e, $b2))[1]['items']);
    });

    test('P4 arkadaş sohbeti: yalnız arkadaşlar; arkadaşlık bitince okunur ama yazılamaz', function () use ($tok, $get, $send, $friends) {
        $e = pgEnv();
        $A = pgAgency($e);
        $b1 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $b2 = pgUser($e, 'misafir', $A);
        $b3 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $adm = pgUser($e, 'acente_admin', $A);
        [$fid, $sid] = $friends($e, $b1, $b2);
        same(\UmreApi\Modules\Sohbet\SohbetService::arId($b1['id'], $b2['id']), $sid);
        same(201, $send($e, $sid, $tok($e, $b1))[0], 'arkadaş yazar');
        same(201, $send($e, $sid, $tok($e, $b2), ['metin' => 'Aleyküm selam'])[0], 'karşı taraf yanıtlar');
        same(201, $send($e, $sid, $tok($e, $b1), ['tur' => 'konum', 'metin' => 'Konum', 'lat' => 21.4, 'lng' => 39.8])[0]);
        same(404, $get($e, "/v1/sohbetler/$sid", [], $tok($e, $b3))[0], 'üçüncü kişi okuyamaz');
        same(404, $send($e, $sid, $tok($e, $b3))[0], 'üçüncü kişi yazamaz');
        same(404, $get($e, "/v1/sohbetler/$sid", [], $tok($e, $adm))[0], 'acente yetkilisi arkadaş sohbetini okuyamaz');
        [, $l] = $get($e, '/v1/sohbetler', ['tur' => 'arkadas'], $tok($e, $b1));
        same([[$sid, true, '']], array_map(static fn($s) => [$s['id'], $s['yazilabilir'], $s['agency_id']], $l['items']), 'acentesiz liste');
        [, $l] = $get($e, '/v1/sohbetler', [], $tok($e, $b2));
        ok(in_array($sid, array_column($l['items'], 'id'), true), 'acenteli kullanıcının listesinde de');
        [, $ms] = $get($e, "/v1/sohbetler/$sid/mesajlar", [], $tok($e, $b2));
        $onun = $ms['items'][0]['id'];
        same(403, pgCall($e, 'DELETE', "/v1/sohbetler/$sid/mesajlar/$onun", null, $tok($e, $b2))[0], 'karşı tarafın mesajını silemez');
        // Arkadaşlık biter.
        same(200, pgCall($e, 'DELETE', "/v1/arkadasliklar/$fid", null, $tok($e, $b2))[0]);
        [$st, $r] = $send($e, $sid, $tok($e, $b1));
        same([403, 'not_friends'], [$st, $r['error']], 'silinen arkadaşlıkta mesaj eklenemez');
        same(403, $send($e, $sid, $tok($e, $b1), ['istemci_id' => 'cid-tekrar1'])[0]);
        [$st, $s] = $get($e, "/v1/sohbetler/$sid", [], $tok($e, $b1));
        same([200, false], [$st, $s['sohbet']['yazilabilir']], 'eski sohbet okunur kalır');
        same(3, count($get($e, "/v1/sohbetler/$sid/mesajlar", [], $tok($e, $b1))[1]['items']));
        same(200, pgCall($e, 'POST', "/v1/sohbetler/$sid/okundu", null, $tok($e, $b1))[0], 'okundu yazılabilir');
        same('Konum', $s['sohbet']['son_mesaj']['metin'], 'son_mesaj değişmedi');
        same(200, pgCall($e, 'DELETE', "/v1/sohbetler/$sid/mesajlar/$onun", null, $tok($e, $b1))[0], 'kendi mesajını hâlâ silebilir');
        same(403, pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'arkadas', 'karsi_uid' => $b2['id']], $tok($e, $b1))[0]);
    });

    test('P4 sohbet gerçek zaman: mesaj karşı tarafın yoklamasında (4 sn döngüsü) görünür; yetkisiz kanal düşer', function () use ($tok, $get, $send, $friends) {
        $e = pgEnv();
        $A = pgAgency($e);
        $g1 = pgUser($e, 'misafir', $A);
        $g2 = pgUser($e, 'misafir', $A);
        $g3 = pgUser($e, 'misafir', pgAgency($e));
        $gid = 'ag_' . $A;
        $did = pgCall($e, 'POST', '/v1/sohbetler', ['tur' => 'dm', 'karsi_uid' => $g2['id']], $tok($e, $g1))[1]['sohbet']['id'];
        $k = "sohbet:$gid,sohbet:$did,user:{$g2['id']}";
        $cur = $get($e, '/v1/rt/poll', ['k' => $k, 'since' => '0'], $tok($e, $g2))[1]['next'];
        $t0 = microtime(true);
        [, $m] = $send($e, $did, $tok($e, $g1), ['metin' => 'Hızlı']);
        [, $r] = $get($e, '/v1/rt/poll', ['k' => $k, 'since' => (string)$cur], $tok($e, $g2));
        same([['sohbet:' . $did, 'mesaj_yeni', $m['mesaj']['id']], ['user:' . $g2['id'], 'sohbet_guncellendi', $did]],
            array_map(static fn($x) => [$x['k'], $x['tur'], $x['ref_id']], $r['events']));
        [, $n] = $get($e, "/v1/sohbetler/$did/mesajlar", ['after_seq' => (string)($m['mesaj']['seq'] - 1)], $tok($e, $g2));
        same(['Hızlı'], array_column($n['items'], 'metin'));
        ok(microtime(true) - $t0 < 4.0, 'gönder + yokla + çek 4 sn altında');
        // Yetkisiz kanal: başka acente grubu ve başkalarının birebiri.
        $c3 = $get($e, '/v1/rt/poll', ['k' => "sohbet:$gid,sohbet:$did", 'since' => '0'], $tok($e, $g3))[1]['next'];
        $send($e, $gid, $tok($e, $g1));
        $send($e, $did, $tok($e, $g1));
        same([], $get($e, '/v1/rt/poll', ['k' => "sohbet:$gid,sohbet:$did", 'since' => (string)$c3], $tok($e, $g3))[1]['events']);
        // Olmayan grup kanalı kendi acentesi için dinlenebilir (oluşmadan önce ekran açık olabilir).
        $s = $e->api->services();
        $ctx = \UmreApi\Auth\Ctx::fromUser(['id' => $g3['id'], 'user_type' => 'misafir', 'agency_id' => 'baska'], 'pin', false);
        ok($s->rtCan($ctx, 'sohbet:ag_baska') && !$s->rtCan($ctx, 'sohbet:ag_' . $A), 'olmayan grup: yalnız kendi acentesi');
        ok($s->rtCan($ctx, 'sohbet:dm_' . $g3['id'] . '_zzz') && !$s->rtCan($ctx, 'sohbet:dm_aaa_zzz'), 'olmayan dm: yalnız taraf');
    });

    test('P4 sohbet yarışı: aynı istemci_id ile 8 paralel gönderim -> tek mesaj; farklı mesajlar kayıpsız', function () use ($tok) {
        $e = pgEnv();
        $A = pgAgency($e);
        $g1 = pgUser($e, 'misafir', $A);
        $gid = 'ag_' . $A;
        $t = $tok($e, $g1);
        $res = parallel(8, fn(int $i) => ['method' => 'POST', 'path' => "/v1/sohbetler/$gid/mesajlar", 'body' => ['metin' => 'x', 'istemci_id' => 'ayni-istemci'], 'token' => $t], pgCfg(), $e->clock->now());
        same(1, count(array_unique(array_map(static fn($r) => $r['body']['mesaj']['id'] ?? 'hata', $res))), 'hepsi aynı mesajı döndü: ' . json_encode(array_column($res, 'status')));
        same(1, (int)$e->db->value('SELECT count(*) FROM mesajlar WHERE sohbet_id = ?', [$gid]));
        $res = parallel(8, fn(int $i) => ['method' => 'POST', 'path' => "/v1/sohbetler/$gid/mesajlar", 'body' => ['metin' => "m$i"], 'token' => $t], pgCfg(), $e->clock->now());
        same(8, count(array_filter($res, static fn($r) => $r['status'] === 201)));
        same(9, (int)$e->db->value('SELECT count(*) FROM mesajlar WHERE sohbet_id = ?', [$gid]));
        same((int)$e->db->value('SELECT max(seq) FROM mesajlar WHERE sohbet_id = ?', [$gid]), (int)$e->db->value('SELECT son_mesaj_seq FROM sohbetler WHERE id = ?', [$gid]), 'son_mesaj en son mesajı gösterir');
    });

    test('P4 arkadaşlık yarışı: iki kişi aynı anda birbirine istek -> tek kayıt, kabul; aynı kişi 5 paralel kod -> tek kod', function () use ($tok) {
        $e = pgEnv();
        $x = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $y = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        $tx = $tok($e, $x);
        $res = parallel(5, fn(int $i) => ['method' => 'POST', 'path' => '/v1/arkadas-kodlari', 'body' => null, 'token' => $tx], pgCfg(), $e->clock->now());
        same(1, count(array_unique(array_map(static fn($r) => $r['body']['kod'] ?? 'hata', $res))), 'tek kod: ' . json_encode($res));
        same(1, (int)$e->db->value('SELECT count(*) FROM arkadas_kodlari WHERE uid = ?', [$x['id']]));
        $kx = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tx)[1]['kod'];
        $ky = pgCall($e, 'POST', '/v1/arkadas-kodlari', null, $tok($e, $y))[1]['kod'];
        $ty = $tok($e, $y);
        $res = parallel(2, fn(int $i) => $i === 0
            ? ['method' => 'POST', 'path' => '/v1/arkadasliklar', 'body' => ['kod' => $ky], 'token' => $tx]
            : ['method' => 'POST', 'path' => '/v1/arkadasliklar', 'body' => ['kod' => $kx], 'token' => $ty], pgCfg(), $e->clock->now());
        $sonuc = array_map(static fn($r) => $r['body']['sonuc'] ?? $r['status'], $res);
        sort($sonuc);
        same(['gonderildi', 'kabul_edildi'], $sonuc);
        same(['kabul'], array_column($e->db->all('SELECT durum FROM arkadasliklar WHERE uye_a IN (?, ?)', [$x['id'], $y['id']]), 'durum'));
    });
};
