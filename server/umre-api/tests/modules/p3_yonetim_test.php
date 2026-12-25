<?php
declare(strict_types=1);

namespace UmreApi\Tests;

use UmreApi\LeadService;
use UmreApi\MailQueue;
use UmreApi\Mailer;
use UmreApi\Modules\ControlCenter\PgLeadStore;
use UmreApi\Request;

// P3 yönetim: kupon CRUD, puan hareketi + geri alma (paralel), hak ediş, kontrol merkezi, muhasebe, başvurular.

return static function (): void {
    $tok = static function (PgEnv $e, array $u): string {
        [, $b] = pgLogin($e, $u['login_id'], $u['secret']);
        return (string)$b['access_token'];
    };
    $get = static function (PgEnv $e, string $path, array $query, string $token): array {
        $r = $e->api->handle(new Request('GET', $path, ['authorization' => 'Bearer ' . $token], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    $del = static function (PgEnv $e, string $path, array $query, string $token): array {
        $r = $e->api->handle(new Request('DELETE', $path, ['authorization' => 'Bearer ' . $token], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    /** @return array{e:PgEnv,ag:string,st:string,mt:string,gt:string,guest:array,super:array,tok:callable} */
    $kur = static function () use ($tok): array {
        $e = pgEnv();
        $ag = pgAgency($e);
        $super = pgUser($e, 'super_admin');
        $mu = pgUser($e, 'muhasebe');
        $guest = pgUser($e, 'misafir', $ag);
        return ['e' => $e, 'ag' => $ag, 'super' => $super, 'guest' => $guest, 'mu' => $mu,
            'st' => $tok($e, $super), 'mt' => $tok($e, $mu), 'gt' => $tok($e, $guest)];
    };

    test('P3 kupon CRUD: yalnız süper yazar; kod büyük harf; tutarsız değer 400; kullanılmış kupon silinmez', function () use ($kur, $tok, $get) {
        $k = $kur();
        $e = $k['e'];
        $code = 'p3' . bin2hex(random_bytes(3));
        $body = ['code' => $code, 'title' => 'Hoş geldin', 'type' => 'percent', 'value' => 15, 'max_uses' => 2,
            'valid_from' => '2020-01-01T00:00:00Z', 'valid_until' => '2099-01-01T00:00:00Z', 'agency_id' => 'all', 'shop_id' => 'all'];
        same(403, pgCall($e, 'POST', '/v1/coupons', $body, $k['mt'])[0], 'muhasebe yazamaz');
        [$st, $b] = pgCall($e, 'POST', '/v1/coupons', $body, $k['st']);
        same(201, $st, json_encode($b));
        same([strtoupper($code), 'all', 15, 0], [$b['coupon']['code'], $b['coupon']['agency_id'], $b['coupon']['value'], $b['coupon']['used_count']]);
        same(409, pgCall($e, 'POST', '/v1/coupons', $body, $k['st'])[0], 'aynı kod');
        same(400, pgCall($e, 'POST', '/v1/coupons', ['value' => 150, 'code' => 'YUZDE150'] + $body, $k['st'])[0], 'yüzde > 100');
        same(400, pgCall($e, 'POST', '/v1/coupons', ['code' => 'TARIH1', 'valid_until' => '2019-01-01T00:00:00Z'] + $body, $k['st'])[0]);
        same(400, pgCall($e, 'POST', '/v1/coupons', ['code' => 'a b'] + $body, $k['st'])[0]);
        same(200, pgCall($e, 'PATCH', '/v1/coupons/' . $code, ['active' => false], $k['st'])[0], 'küçük harf yol da bulur');
        // Pasif kupon misafire görünmez; muhasebe ve süper görür.
        same(404, pgCall($e, 'GET', '/v1/coupons/' . $code, null, $k['gt'])[0]);
        same(200, pgCall($e, 'GET', '/v1/coupons/' . $code, null, $k['mt'])[0]);
        [, $l] = $get($e, '/v1/coupons', [], $k['gt']);
        ok(!in_array(strtoupper($code), array_column($l['items'], 'code'), true));
        // Kullanılmış kupon: max_uses kullanılanın altına inemez; silinemez.
        $shop = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, name) VALUES (?, ?)', [$shop, 'S']);
        $es = pgUser($e, 'esnaf', null, ['shop_id' => $shop]);
        pgCall($e, 'PATCH', '/v1/coupons/' . $code, ['active' => true], $k['st']);
        [, $t] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code], $k['gt']);
        same(201, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t['token']['id'], 'amount_gross' => 100, 'payment_method' => 'nakit'], $tok($e, $es))[0]);
        [, $l] = $get($e, '/v1/coupon-redemptions', ['coupon_id' => $code], $k['mt']);
        same(1, count($l['items']));
        same(15, $l['items'][0]['discount']);
        same(403, $get($e, '/v1/coupon-redemptions', [], $k['gt'])[0]);
        same(200, pgCall($e, 'PATCH', '/v1/coupons/' . $code, ['max_uses' => 1], $k['st'])[0], 'used=1, max=1 olur');
        $e->db->exec('UPDATE coupons SET used_count = 1 WHERE id = ?', [strtoupper($code)]);
        same(409, pgCall($e, 'DELETE', '/v1/coupons/' . $code, null, $k['st'])[0], 'işlemde kullanılmış');
        ok((int)$e->db->value("SELECT count(*) FROM audit_logs WHERE target_id = ? AND action LIKE 'coupon_%'", [strtoupper($code)]) >= 3);
    });

    test('P3 puan: süper ekler/toplu/geri alır; misafir dışı hedef 400; 8 paralel geri alma -> tek', function () use ($kur, $get) {
        $k = $kur();
        $e = $k['e'];
        same(403, pgCall($e, 'POST', '/v1/point-adjustments', ['guest_uid' => $k['guest']['id'], 'points' => 10, 'reason' => 'x'], $k['mt'])[0]);
        same(400, pgCall($e, 'POST', '/v1/point-adjustments', ['guest_uid' => $k['guest']['id'], 'points' => 0, 'reason' => 'x'], $k['st'])[0]);
        same(400, pgCall($e, 'POST', '/v1/point-adjustments', ['guest_uid' => $k['super']['id'], 'points' => 5, 'reason' => 'x'], $k['st'])[0]);
        [$st, $b] = pgCall($e, 'POST', '/v1/point-adjustments', ['guest_uid' => $k['guest']['id'], 'points' => 250, 'reason' => 'hoş geldin'], $k['st']);
        same(201, $st);
        $id = $b['adjustment']['id'];
        $g2 = pgUser($e, 'misafir', $k['ag']);
        [$st, $b] = pgCall($e, 'POST', '/v1/point-adjustments/bulk', ['guest_uids' => [$k['guest']['id'], $g2['id']], 'points' => 50, 'reason' => 'bayram'], $k['st']);
        same([201, 2], [$st, $b['count']]);
        same(2, (int)$e->db->value('SELECT count(*) FROM point_adjustments WHERE batch_id = ?', [$b['batch_id']]));
        same(400, pgCall($e, 'POST', '/v1/point-adjustments/bulk', ['guest_uids' => [$g2['id'], $k['super']['id']], 'points' => 5, 'reason' => 'y'], $k['st'])[0]);
        same(1, (int)$e->db->value('SELECT count(*) FROM point_adjustments WHERE guest_uid = ?', [$g2['id']]), 'toplu: biri hatalıysa hiçbiri');
        $res = parallel(8, static fn(int $i) => ['method' => 'POST', 'path' => '/v1/point-adjustments/' . $id . '/revert',
            'body' => ['reason' => 'yanlış ' . $i], 'token' => $k['st']], pgCfg(), PG_T0);
        $codes = array_count_values(array_map(static fn($r) => $r['status'], $res));
        same(1, $codes[201] ?? 0, json_encode($codes));
        same(7, $codes[409] ?? 0);
        same(-250, (int)$e->db->value('SELECT points FROM point_adjustments WHERE reverts_id = ?', [$id]));
        same(true, $e->db->value('SELECT reverted FROM point_adjustments WHERE id = ?', [$id]));
        $rev = (string)$e->db->value('SELECT id FROM point_adjustments WHERE reverts_id = ?', [$id]);
        same(409, pgCall($e, 'POST', '/v1/point-adjustments/' . $rev . '/revert', ['reason' => 'x'], $k['st'])[0], 'geri almanın geri alınması yok');
        [, $w] = pgCall($e, 'GET', '/v1/me/wallet', null, $k['gt']);
        same(50, $w['balance']);
        [, $l] = $get($e, '/v1/point-adjustments', ['guest_uid' => $k['guest']['id']], $k['mt']);
        same(3, count($l['items']));
        same(403, $get($e, '/v1/point-adjustments', [], $k['gt'])[0]);
    });

    test('P3 hak ediş: işlemlerden üretilir, ödendi kilitlenir, geri alınır; platform payı ayarı', function () use ($kur, $tok, $get) {
        $k = $kur();
        $e = $k['e'];
        $shop = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, agency_id, name, discount_percent, commission_percent) VALUES (?, ?, ?, 0, 10)', [$shop, $k['ag'], 'Hurma']);
        $es = pgUser($e, 'esnaf', null, ['shop_id' => $shop]);
        $et = $tok($e, $es);
        foreach ([100, 50, 30] as $amt) {
            [, $t] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
            pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t['token']['id'], 'amount_gross' => $amt, 'payment_method' => 'nakit'], $et);
            $last = $t['token']['id'];
        }
        pgCall($e, 'POST', '/v1/shop-transactions/' . $last . '/cancel', ['reason' => 'x'], $et);
        $period = gmdate('Y-m', PG_T0 + 3 * 3600);
        same(403, pgCall($e, 'PUT', '/v1/finance/settings', ['platform_share_percent' => 40], $k['mt'])[0]);
        same(200, pgCall($e, 'GET', '/v1/finance/settings', null, $k['mt'])[0]);
        same(200, pgCall($e, 'PUT', '/v1/finance/settings', ['platform_share_percent' => 40], $k['st'])[0]);
        [$st, $b] = pgCall($e, 'POST', '/v1/settlements/generate', ['period' => $period], $k['mt']);
        ok($st === 200 && $b['updated'] >= 1 && $b['platform_share_percent'] === 40, json_encode($b));
        same(40, pgCall($e, 'GET', '/v1/finance/settings', null, $k['mt'])[1]['platform_share_percent']);
        [, $l] = $get($e, '/v1/settlements', ['period' => $period, 'shop_id' => $shop], $k['mt']);
        $s = $l['items'][0];
        same([$shop . '_' . $period, 2, 150, 15, 6, 9, 'bekliyor'], [$s['id'], $s['tx_count'], $s['gross'], $s['commission_total'], $s['platform_share'], $s['agency_share'], $s['status']]);
        same(200, pgCall($e, 'POST', '/v1/settlements/' . $s['id'] . '/paid', ['note' => 'havale'], $k['mt'])[0]);
        same(409, pgCall($e, 'POST', '/v1/settlements/' . $s['id'] . '/paid', [], $k['mt'])[0]);
        // Ödenmiş kayda yeniden üretim dokunmaz.
        $e->db->exec("UPDATE shop_transactions SET status = 'iptal', cancelled_at = now() WHERE shop_id = ?", [$shop]);
        pgCall($e, 'POST', '/v1/settlements/generate', ['period' => $period], $k['mt']);
        same(2, (int)$e->db->value('SELECT tx_count FROM settlements WHERE id = ?', [$s['id']]));
        same(200, pgCall($e, 'POST', '/v1/settlements/' . $s['id'] . '/revert', null, $k['st'])[0]);
        pgCall($e, 'POST', '/v1/settlements/generate', ['period' => $period], $k['mt']);
        same([0, 'bekliyor'], [(int)$e->db->value('SELECT tx_count FROM settlements WHERE id = ?', [$s['id']]), $e->db->value('SELECT status FROM settlements WHERE id = ?', [$s['id']])], 'işlemi kalmayan kayıt sıfırlanır');
        same(400, pgCall($e, 'POST', '/v1/settlements/generate', ['period' => '2026-13'], $k['st'])[0]);
        same(403, $get($e, '/v1/settlements', [], $k['gt'])[0]);
        same(404, pgCall($e, 'POST', '/v1/settlements/yok_2026-01/paid', [], $k['st'])[0]);
    });

    test('P3 kontrol merkezi: risk (S, D), şikâyetler (S), silme talebi, denetim kaydı, analiz, personel', function () use ($kur, $tok, $get, $del) {
        $k = $kur();
        $e = $k['e'];
        $destek = pgUser($e, 'destek');
        $dt = $tok($e, $destek);
        same(403, pgCall($e, 'PUT', '/v1/admin/risk-reviews/alarm:1', ['alarm_type' => 'x', 'status' => 'reviewed'], $k['mt'])[0]);
        [$st, $b] = pgCall($e, 'PUT', '/v1/admin/risk-reviews/alarm:1', ['alarm_type' => 'points_burst', 'status' => 'reviewed', 'severity' => 'high', 'details' => ['uid' => 'u1']], $dt);
        same([200, 'points_burst', 'u1'], [$st, $b['review']['alarm_type'], $b['review']['details']['uid']]);
        same(200, pgCall($e, 'PUT', '/v1/admin/risk-reviews/alarm:1', ['alarm_type' => 'points_burst', 'status' => 'dismissed'], $k['st'])[0]);
        [, $l] = $get($e, '/v1/admin/risk-reviews', [], $dt);
        ok(in_array('dismissed', array_column(array_filter($l['items'], static fn($r) => $r['alarm_id'] === 'alarm:1'), 'status'), true));
        // Şikâyet (Hatim modülü yazar; burada doğrudan satır) -> süper okur ve kapatır.
        $tid = uniq('grp');
        for ($i = 0; $i < 2; $i++) {
            $e->db->exec("INSERT INTO reports (id, type, target_id, reason, reporter_uid) VALUES (?, 'hatim_group', ?, 'diger', ?)", [uniq('r'), $tid, $k['guest']['id']]);
        }
        same(403, $get($e, '/v1/admin/reports', [], $dt)[0]);
        [, $l] = $get($e, '/v1/admin/reports', ['target_id' => $tid], $k['st']);
        same(2, count($l['items']));
        same(2, $del($e, '/v1/admin/reports', ['target_id' => $tid], $k['st'])[1]['deleted']);
        // Silme talebi: kendisi açar (ad/rol sunucudan), destek görür ve kapatır.
        [$st, $b] = pgCall($e, 'POST', '/v1/me/deletion-request', null, $k['gt']);
        same([201, 'misafir', $k['ag']], [$st, $b['request']['user_type'], $b['request']['agency_id']]);
        same(201, pgCall($e, 'POST', '/v1/me/deletion-request', null, $k['gt'])[0], 'ikinci kez: aynı kayıt');
        same(403, $get($e, '/v1/admin/deletion-requests', [], $k['mt'])[0]);
        [, $l] = $get($e, '/v1/admin/deletion-requests', [], $dt);
        ok(in_array($k['guest']['id'], array_column($l['items'], 'uid'), true));
        same(200, pgCall($e, 'DELETE', '/v1/admin/deletion-requests/' . $k['guest']['id'], null, $dt)[0]);
        same(['request' => null], pgCall($e, 'GET', '/v1/me/deletion-request', null, $k['gt'])[1]);
        // Denetim kaydı: personel kendi adına yazar; yalnız süper okur.
        same(403, pgCall($e, 'POST', '/v1/admin/audit-logs', ['action' => 'ui_export'], $k['gt'])[0]);
        same(200, pgCall($e, 'POST', '/v1/admin/audit-logs', ['action' => 'ui_export', 'target_type' => 'csv', 'details' => ['n' => 3]], $k['mt'])[0]);
        same(400, pgCall($e, 'POST', '/v1/admin/audit-logs', ['action' => 'Kötü Eylem'], $k['mt'])[0]);
        same(403, $get($e, '/v1/admin/audit-logs', [], $k['mt'])[0]);
        [, $l] = $get($e, '/v1/admin/audit-logs', ['action' => 'ui_export', 'actor_uid' => $k['mu']['id']], $k['st']);
        same([1, 'muhasebe', 3], [count($l['items']), $l['items'][0]['actor_role'], $l['items'][0]['details']['n']]);
        // Analiz.
        [$st, $b] = $get($e, '/v1/admin/analytics/summary', [], $k['mt']);
        same(200, $st);
        ok(($b['users_by_type']['misafir'] ?? 0) >= 1 && isset($b['transactions']['count']));
        ok(is_int($b['active_24h']) && is_int($b['open_agency_messages']) && $b['users_total'] >= $b['users_by_type']['misafir'], 'ana sayfa sayaçları');
        same(403, $get($e, '/v1/admin/analytics/summary', [], $dt)[0]);
        // Personel: destek -> muhasebe, geçmiş; süper değiştirilemez.
        [, $l] = $get($e, '/v1/admin/staff', [], $k['st']);
        ok(in_array($destek['id'], array_column($l['items'], 'id'), true));
        same(403, pgCall($e, 'PATCH', '/v1/admin/staff/' . $destek['id'], ['user_type' => 'muhasebe'], $dt)[0]);
        [$st, $b] = pgCall($e, 'PATCH', '/v1/admin/staff/' . $destek['id'], ['user_type' => 'muhasebe'], $k['st']);
        same([200, 'destek', 'muhasebe'], [$st, $b['from'], $b['user_type']]);
        same(1, count($get($e, '/v1/admin/staff/' . $destek['id'] . '/changes', [], $k['st'])[1]['items']));
        same(404, pgCall($e, 'PATCH', '/v1/admin/staff/' . $k['super']['id'], ['user_type' => 'destek'], $tok($e, pgUser($e, 'super_admin')))[0]);
        same(400, pgCall($e, 'PATCH', '/v1/admin/staff/' . $destek['id'], ['user_type' => 'super_admin'], $k['st'])[0]);
    });

    test('P3 acente mesajları: merkez yazar/toplu gönderir, acente admini yalnız kendi acentesi; okundu ayrı taraflı', function () use ($kur, $tok, $get) {
        $k = $kur();
        $e = $k['e'];
        $ag2 = pgAgency($e);
        $aa = pgUser($e, 'acente_admin', $k['ag']);
        $aa2 = pgUser($e, 'acente_admin', $ag2);
        $at = $tok($e, $aa);
        $at2 = $tok($e, $aa2);
        $dt = $tok($e, pgUser($e, 'destek'));
        [$st, $b] = pgCall($e, 'POST', '/v1/agency-messages', ['agency_id' => $k['ag'], 'title' => 'Duyuru', 'body' => 'Merhaba'], $dt);
        same([201, 'hq', true, false], [$st, $b['message']['from_side'], $b['message']['read_by_hq'], $b['message']['read_by_agency']]);
        $hqMsg = $b['message']['id'];
        [$st, $b] = pgCall($e, 'POST', '/v1/agency-messages', ['body' => 'Teşekkürler'], $at);
        same([201, 'agency', $k['ag']], [$st, $b['message']['from_side'], $b['message']['agency_id']]);
        $agMsg = $b['message']['id'];
        same(403, pgCall($e, 'POST', '/v1/agency-messages', ['agency_id' => $ag2, 'body' => 'x'], $at)[0], 'başka acente adına');
        same(403, pgCall($e, 'POST', '/v1/agency-messages', ['body' => 'x'], $k['gt'])[0], 'misafir');
        [, $l] = $get($e, '/v1/agency-messages', [], $at2);
        same([], $l['items'], 'diğer acente görmez');
        same(403, $get($e, '/v1/agency-messages', ['agency_id' => $k['ag']], $at2)[0]);
        [, $l] = $get($e, '/v1/agency-messages', [], $at);
        $ids = array_column($l['items'], 'id');
        sort($ids);
        $exp = [$hqMsg, $agMsg];
        sort($exp);
        same($exp, $ids);
        same(1, pgCall($e, 'POST', '/v1/agency-messages/read', ['ids' => [$hqMsg, $agMsg]], $at)[1]['updated'], 'acente yalnız merkezden geleni okur');
        same(0, pgCall($e, 'POST', '/v1/agency-messages/read', ['ids' => [$hqMsg]], $at2)[1]['updated']);
        same(1, pgCall($e, 'POST', '/v1/agency-messages/read', ['ids' => [$hqMsg, $agMsg]], $dt)[1]['updated']);
        [$st, $b] = pgCall($e, 'POST', '/v1/agency-messages/broadcast', ['agency_ids' => [$k['ag'], $ag2, 'yok-acente'], 'title' => 'Toplu', 'body' => 'Herkese'], $k['st']);
        same([201, 2], [$st, $b['count']]);
        same(2, (int)$e->db->value('SELECT count(*) FROM agency_messages WHERE broadcast_id = ?', [$b['broadcast_id']]));
        same(403, pgCall($e, 'POST', '/v1/agency-messages/broadcast', ['agency_ids' => [$k['ag']], 'body' => 'x'], $at)[0]);
        same(403, pgCall($e, 'DELETE', '/v1/agency-messages/' . $agMsg, null, $dt)[0]);
        same(200, pgCall($e, 'DELETE', '/v1/agency-messages/' . $agMsg, null, $k['st'])[0]);
        ok((int)$e->db->value("SELECT count(*) FROM rt_events WHERE kanal = ? AND tur = 'agency_message_created'", ['agency:' . $ag2]) === 1);
    });

    test('P3 muhasebe: hareket ekle/öde/sil; dönem borcu ücretle aynı ve tek; acente admini yalnız kendi borç/tahsilatı', function () use ($kur, $tok, $get) {
        $k = $kur();
        $e = $k['e'];
        same(403, pgCall($e, 'PUT', '/v1/muhasebe/acente-ucretleri/' . $k['ag'], ['donem' => 'aylik', 'tutar' => 500000], $k['mt'])[0], 'ücreti yalnız süper');
        [$st, $b] = pgCall($e, 'PUT', '/v1/muhasebe/acente-ucretleri/' . $k['ag'], ['donem' => 'aylik', 'tutar' => 500000, 'kisi_basi' => 1000, 'baslangic' => '2027-01-01', 'not' => 'ilk yıl'], $k['st']);
        same([200, 500000], [$st, $b['ucret']['tutar']]);
        same(400, pgCall($e, 'PUT', '/v1/muhasebe/acente-ucretleri/' . $k['ag'], ['donem' => 'yok', 'tutar' => 5], $k['st'])[0]);
        same(400, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'acente_borcu', 'acente_id' => $k['ag'], 'aciklama' => 'Ocak', 'tutar' => 1, 'tarih' => '2027-01-15'], $k['mt'])[0], 'tutar ücretle aynı olmalı');
        [$st, $b] = pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'acente_borcu', 'acente_id' => $k['ag'], 'aciklama' => 'Ocak', 'tutar' => 500000, 'tarih' => '2027-01-15'], $k['mt']);
        same([201, 'acente_' . $k['ag'] . '_2027-01'], [$st, $b['hareket']['id']]);
        same(409, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'acente_borcu', 'acente_id' => $k['ag'], 'aciklama' => 'Ocak 2', 'tutar' => 500000, 'tarih' => '2027-01-20'], $k['mt'])[0], 'aynı dönem iki kez');
        same(201, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'acente_tahsilati', 'acente_id' => $k['ag'], 'aciklama' => 'Havale', 'tutar' => 200000, 'tarih' => '2027-01-20'], $k['mt'])[0]);
        [$st, $b] = pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'borc', 'kategori' => 'vergi', 'aciklama' => 'KDV', 'tutar' => 10000, 'tarih' => '2027-01-31'], $k['st']);
        same(201, $st);
        $borc = $b['hareket']['id'];
        same(400, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'gelir', 'aciklama' => 'x', 'tutar' => 10.5, 'tarih' => '2027-01-31'], $k['st'])[0], 'kuruş tam sayı');
        same(400, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'gelir', 'aciklama' => 'x', 'tutar' => 10, 'tarih' => '2027-02-30'], $k['st'])[0]);
        same(200, pgCall($e, 'PATCH', '/v1/muhasebe/hareketler/' . $borc, ['odenen' => 4000], $k['mt'])[0]);
        same(409, pgCall($e, 'PATCH', '/v1/muhasebe/hareketler/' . $borc, ['odenen' => 3000], $k['mt'])[0], 'ödenen azalamaz');
        same(409, pgCall($e, 'PATCH', '/v1/muhasebe/hareketler/' . $borc, ['odenen' => 20000], $k['mt'])[0], 'tutarı aşamaz');
        $aa = pgUser($e, 'acente_admin', $k['ag']);
        $at = $tok($e, $aa);
        [, $l] = $get($e, '/v1/muhasebe/hareketler', [], $at);
        same(2, count($l['items']), 'yalnız acente borç + tahsilatı');
        same(403, $get($e, '/v1/muhasebe/hareketler', ['acente_id' => pgAgency($e)], $at)[0]);
        same(200, pgCall($e, 'GET', '/v1/muhasebe/acente-ucretleri/' . $k['ag'], null, $at)[0]);
        same(403, pgCall($e, 'POST', '/v1/muhasebe/hareketler', ['tur' => 'gelir', 'aciklama' => 'x', 'tutar' => 10, 'tarih' => '2027-01-31'], $at)[0]);
        same(200, pgCall($e, 'DELETE', '/v1/muhasebe/hareketler/' . $borc, null, $k['mt'])[0]);
        same(403, $get($e, '/v1/muhasebe/hareketler', [], $k['gt'])[0]);
    });

    test('P3 başvurular: LeadService + MailQueue PgLeadStore ile çalışır; HQ yönetir; çifte gönderim yok', function () use ($kur, $tok, $get) {
        $k = $kur();
        $e = $k['e'];
        $store = new PgLeadStore($e->db);
        $svc = new LeadService($store, $e->clock, null, ['yonetim@example.com']);
        $id = $svc->submit('destek', ['adSoyad' => 'Ali Veli', 'eposta' => 'ali@example.com', 'mesaj' => 'Yardım', 'kvkk' => 'on'], []);
        $sil = $svc->submit('silme', ['eposta' => 'sil@example.com', 'kvkk' => 'on'], []);
        ok($sil !== '', 'yalnız e-postalı silme başvurusu');
        $dt = $tok($e, pgUser($e, 'destek'));
        [$st, $b] = pgCall($e, 'GET', '/v1/admin/leads/' . $id, null, $dt);
        same([200, 'yeni', 'Ali Veli', 'sistem'], [$st, $b['lead']['durum'], $b['lead']['ad'], $b['lead']['olaylar'][0]['tip']]);
        same(403, pgCall($e, 'GET', '/v1/admin/leads/' . $id, null, $k['mt'])[0]);
        same(200, pgCall($e, 'PATCH', '/v1/admin/leads/' . $id, ['durum' => 'iletisimde', 'okundu' => true, 'son_islem' => 'Arandı'], $dt)[0]);
        same(400, pgCall($e, 'PATCH', '/v1/admin/leads/' . $id, ['durum' => 'bilinmez'], $dt)[0]);
        same(200, pgCall($e, 'POST', '/v1/admin/leads/' . $id . '/olaylar', ['tip' => 'not', 'metin' => 'Geri dönülecek'], $dt)[0]);
        same(201, pgCall($e, 'POST', '/v1/admin/email-outbox', ['kime' => 'ali@example.com', 'kime_ad' => 'Ali', 'konu' => 'Yanıt', 'govde' => 'Merhaba', 'lead_id' => $id], $dt)[0]);
        same(400, pgCall($e, 'POST', '/v1/admin/email-outbox', ['kime' => 'bozuk', 'konu' => 'x', 'govde' => 'y'], $dt)[0]);
        $mailer = new class implements Mailer {
            public array $sent = [];
            public function send(string $to, string $toName, string $subject, string $body): void
            {
                $this->sent[] = $to;
            }
        };
        $q1 = new MailQueue($store, $mailer, $e->clock);
        $r = $q1->run();
        same(3, $r['sent'], json_encode($r)); // 2 bildirim + 1 yanıt
        same(0, (new MailQueue($store, $mailer, $e->clock))->run()['sent'], 'ikinci çalışma göndermez');
        same(0, (int)$e->db->value("SELECT count(*) FROM email_outbox WHERE durum <> 'gonderildi' AND (lead_id = ? OR kime = 'yonetim@example.com')", [$id]));
        [, $b] = pgCall($e, 'GET', '/v1/admin/leads/' . $id, null, $dt);
        same('E-posta gönderildi: Yanıt', $b['lead']['son_islem']);
        // Yarışan iki çalışma aynı kaydı alamaz (ön koşul durum|hata).
        $e->db->exec("INSERT INTO email_outbox (id, kime, konu, govde) VALUES ('yaris1', 'a@b.co', 'k', 'g')");
        $rows = $store->queryEquals('email_outbox', 'durum', 'bekliyor', 5);
        $path = 'email_outbox/yaris1';
        ok($store->patchIfUnchanged($path, ['durum' => 'gonderiliyor'], $rows[$path]['updateTime']));
        ok(!$store->patchIfUnchanged($path, ['durum' => 'gonderiliyor'], $rows[$path]['updateTime']));
        [, $l] = $get($e, '/v1/admin/leads', ['durum' => 'iletisimde'], $dt);
        ok(in_array($id, array_column($l['items'], 'id'), true));
        same(403, pgCall($e, 'DELETE', '/v1/admin/leads/' . $id, null, $dt)[0]);
        same(200, pgCall($e, 'DELETE', '/v1/admin/leads/' . $id, null, $k['st'])[0]);
    });
};
