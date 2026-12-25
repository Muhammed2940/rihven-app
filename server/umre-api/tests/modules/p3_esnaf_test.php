<?php
declare(strict_types=1);

namespace UmreApi\Tests;

use UmreApi\Modules\Coupons\CouponRules;
use UmreApi\Request;

// P3 esnaf: dükkan, QR kodu, işlem (sunucuda hesap), kupon, puan, iptal, cüzdan, değerlendirme.
// Kabul ölçütleri: aynı QR iki kez kullanılamaz (paralel), kupon max_uses yarışı aşılamaz (paralel),
// istemcinin gönderdiği indirim yok sayılır, esnaf 24 saatten sonra iptal edemez.

return static function (): void {
    /** Ortak kurulum: acente, dükkan (%10 indirim, %8 komisyon), esnaf, misafir, süper. */
    $kur = static function (array $shop = []): array {
        $e = pgEnv();
        $ag = pgAgency($e);
        $shopId = uniq('shop');
        $row = $shop + ['id' => $shopId, 'agency_id' => $ag, 'name' => 'Dükkan ' . $shopId, 'discount_percent' => 10, 'commission_percent' => 8];
        $cols = array_keys($row);
        $e->db->exec('INSERT INTO shops (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($row));
        $tok = static function (array $u) use ($e): string {
            [, $b] = pgLogin($e, $u['login_id'], $u['secret']);
            return (string)$b['access_token'];
        };
        $esnaf = pgUser($e, 'esnaf', null, ['shop_id' => $shopId]);
        $guest = pgUser($e, 'misafir', $ag);
        $e->db->exec('UPDATE users SET user_name = ? WHERE id = ?', ['Ayşe Nur Demir', $guest['id']]);
        $super = pgUser($e, 'super_admin');
        return ['e' => $e, 'ag' => $ag, 'shop' => $shopId, 'esnaf' => $esnaf, 'guest' => $guest, 'super' => $super,
            'et' => $tok($esnaf), 'gt' => $tok($guest), 'st' => $tok($super), 'tok' => $tok];
    };
    $get = static function (PgEnv $e, string $path, array $query, string $token): array {
        $r = $e->api->handle(new Request('GET', $path, ['authorization' => 'Bearer ' . $token], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    $coupon = static function (PgEnv $e, array $o = []): string {
        $id = strtoupper(str_replace('_', '', uniq('K')));
        $row = $o + ['id' => $id, 'title' => 'Kupon', 'type' => 'percent', 'value' => 20, 'valid_from' => '2020-01-01T00:00:00Z', 'valid_until' => '2099-01-01T00:00:00Z'];
        $cols = array_keys($row);
        $e->db->exec('INSERT INTO coupons (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($row));
        return $id;
    };

    test('P3 hesap tablosu: indirim, kupon tavanı, puanla ödeme, kazanılan puan (kuruş)', function () {
        $c = ['type' => 'percent', 'value' => '20', 'min_spend' => '50', 'max_discount' => '15'];
        $r = CouponRules::calculate(10000, 10.0, 'nakit', $c);           // 100 SAR, %10 -> 90; %20 = 20 ama tavan 15
        same(['discount' => 1000, 'coupon' => 1500, 'payable' => 7500, 'points_spent' => 0, 'points_earned' => 75], $r);
        $r = CouponRules::calculate(4000, 10.0, 'kart', $c);             // brüt < alt limit: kupon 0
        same(0, $r['coupon']);
        $r = CouponRules::calculate(1001, 0.0, 'puan', null);             // 10,01 SAR / 0,05 -> 200,2 -> 201 puan
        same(201, $r['points_spent']);
        same(0, $r['points_earned']);
        $a = ['type' => 'amount', 'value' => '50', 'min_spend' => '0', 'max_discount' => '0'];
        $r = CouponRules::calculate(3000, 10.0, 'nakit', $a);             // 30 -> 27; 50 SAR kupon kalanı aşmaz
        same([2700, 0], [$r['coupon'], $r['payable']]);
        same(1234, CouponRules::calculate(12345, 0.0, 'nakit', ['type' => 'percent', 'value' => '10', 'min_spend' => '0', 'max_discount' => '0'])['coupon'], 'kupon aşağı yuvarlanır');
    });

    test('P3 dükkan: vitrin herkese, acenteye özel yalnız acentesine; esnaf yalnız vitrin alanı; komisyon gizli', function () use ($kur, $get) {
        $k = $kur();
        $e = $k['e'];
        [$st, $b] = pgCall($e, 'POST', '/v1/shops', ['name' => 'Tüm Acenteler', 'agency_id' => 'all', 'discount_percent' => 5, 'commission_percent' => 3], $k['st']);
        same(201, $st);
        $allId = $b['shop']['id'];
        same('all', $b['shop']['agency_id']);
        same(3, $b['shop']['commission_percent']);
        [$st, $b] = pgCall($e, 'GET', '/v1/public/shops');
        same(200, $st);
        $ids = array_column($b['items'], 'id');
        ok(in_array($allId, $ids, true) && !in_array($k['shop'], $ids, true), 'vitrinde yalnız all');
        ok(!array_key_exists('commission_percent', $b['items'][0]), 'vitrinde komisyon yok');
        // Başka acentenin misafiri acenteye özel dükkanı görmez.
        $ag2 = pgAgency($e);
        $m2 = pgUser($e, 'misafir', $ag2);
        $t2 = ($k['tok'])($m2);
        same(404, pgCall($e, 'GET', '/v1/shops/' . $k['shop'], null, $t2)[0]);
        same(200, pgCall($e, 'GET', '/v1/shops/' . $k['shop'], null, $k['gt'])[0]);
        same(403, $get($e, '/v1/shops', ['agency_id' => $ag2], $k['gt'])[0], 'başka acente süzgeci');
        [, $b] = $get($e, '/v1/shops', [], $k['gt']);
        ok(in_array($k['shop'], array_column($b['items'], 'id'), true) && !array_key_exists('commission_percent', $b['items'][0]));
        // Esnaf: vitrin alanı serbest, indirim yasak.
        same(200, pgCall($e, 'PATCH', '/v1/shops/' . $k['shop'], ['working_hours' => '09-22', 'phone' => '+966'], $k['et'])[0]);
        same(400, pgCall($e, 'PATCH', '/v1/shops/' . $k['shop'], ['discount_percent' => 50], $k['et'])[0]);
        same(403, pgCall($e, 'PATCH', '/v1/shops/' . $allId, ['phone' => '1'], $k['et'])[0], 'başka dükkan');
        same(403, pgCall($e, 'POST', '/v1/shops', ['name' => 'x'], $k['gt'])[0]);
        // Yönetici dükkan yönetemez (yalnız süper).
        $y = pgUser($e, 'yonetici');
        same(403, pgCall($e, 'PATCH', '/v1/shops/' . $allId, ['name' => 'y'], ($k['tok'])($y))[0]);
        // Görüntülenme: 10 dk'da bir.
        same(['counted' => true], pgCall($e, 'POST', '/v1/shops/' . $allId . '/view', null, $k['gt'])[1]);
        same(['counted' => false], pgCall($e, 'POST', '/v1/shops/' . $allId . '/view', null, $k['gt'])[1]);
        same(1, (int)$e->db->value('SELECT view_count FROM shops WHERE id = ?', [$allId]));
        same(404, pgCall($e, 'POST', '/v1/shops/' . $k['shop'] . '/view', null, $t2)[0]);
        // Sıra ve silme.
        same(200, pgCall($e, 'PUT', '/v1/shops/order', ['ids' => [$allId, $k['shop']]], $k['st'])[0]);
        same(1, (int)$e->db->value('SELECT sort_order FROM shops WHERE id = ?', [$k['shop']]));
        same(200, pgCall($e, 'DELETE', '/v1/shops/' . $allId, null, $k['st'])[0]);
        ok((int)$e->db->value("SELECT count(*) FROM audit_logs WHERE target_id = ? AND action IN ('shop_create','shop_delete')", [$allId]) === 2, 'denetim');
    });

    test('P3 QR: misafir açar, esnaf okur; istemcinin indirimi yok sayılır; sunucu hesabı yazılır', function () use ($kur) {
        $k = $kur();
        $e = $k['e'];
        [$st, $b] = pgCall($e, 'POST', '/v1/shop-tokens', ['trip_name' => 'Ocak'], $k['gt']);
        same(201, $st);
        $t = $b['token'];
        ok(preg_match('/^[A-Za-z0-9]{15,40}$/', $t['id']) === 1, 'QR kimliği istemci biçimine uygun');
        same('Ayşe Nur D.', $t['guest_name']);
        same($k['ag'], $t['agency_id']);
        same(0, $t['points_available']);
        same(200, pgCall($e, 'GET', '/v1/shop-tokens/' . $t['id'], null, $k['et'])[0], 'esnaf okur');
        $other = pgUser($e, 'misafir', $k['ag']);
        same(404, pgCall($e, 'GET', '/v1/shop-tokens/' . $t['id'], null, ($k['tok'])($other))[0], 'başka misafir okuyamaz');
        same(403, pgCall($e, 'POST', '/v1/shop-tokens', [], $k['et'])[0], 'esnaf kod açamaz');
        same(403, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t['id'], 'amount_gross' => 100, 'payment_method' => 'nakit'], $k['gt'])[0], 'misafir işlem açamaz');
        // İstemci %90 indirim ve sahte puan gönderir: yok sayılır.
        [$st, $b] = pgCall($e, 'POST', '/v1/shop-transactions', [
            'token_id' => $t['id'], 'amount_gross' => 200, 'payment_method' => 'nakit', 'note' => 'not',
            'discount_percent' => 90, 'discount_amount' => 180, 'amount_net' => 20, 'points_earned' => 99999, 'commission_percent' => 0,
        ], $k['et']);
        same(201, $st, json_encode($b));
        $tx = $b['transaction'];
        same([200, 10, 20, 180, 8, 180, 0], [$tx['amount_gross'], $tx['discount_percent'], $tx['discount_amount'], $tx['amount_net'], $tx['commission_percent'], $tx['points_earned'], $tx['points_spent']]);
        same($t['id'], $tx['id']);
        same('Ayşe Nur D.', $tx['guest_name']);
        same(400, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t['id'], 'amount_gross' => 1, 'payment_method' => 'nakit', 'x' => 1], $k['et'])[0], 'bilinmeyen alan');
        // İkinci kullanım reddedilir.
        same(409, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t['id'], 'amount_gross' => 50, 'payment_method' => 'kart'], $k['et'])[1]['error'] === 'code_used' ? 409 : 0);
        [, $b] = pgCall($e, 'GET', '/v1/shop-tokens/' . $t['id'], null, $k['gt']);
        same(true, $b['token']['used']);
        same(409, pgCall($e, 'DELETE', '/v1/shop-tokens/' . $t['id'], null, $k['gt'])[0], 'kullanılmış kod silinmez');
        // Cüzdan: 180 puan.
        [, $w] = pgCall($e, 'GET', '/v1/me/wallet', null, $k['gt']);
        same(180, $w['balance']);
        same(1, count($w['transactions']));
        // rt olayı yazıldı.
        ok((int)$e->db->value("SELECT count(*) FROM rt_events WHERE kanal = ? AND tur = 'shop_tx_created'", ['user:' . $k['guest']['id']]) === 1);
        // Doğrulama hataları.
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        same(400, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 20000.01, 'payment_method' => 'nakit'], $k['et'])[0]);
        same(400, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 10.001, 'payment_method' => 'nakit'], $k['et'])[0]);
        same(400, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 10, 'payment_method' => 'bitcoin'], $k['et'])[0]);
        same(404, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => 'yokyokyokyokyokyok', 'amount_gross' => 10, 'payment_method' => 'nakit'], $k['et'])[0]);
        same(200, pgCall($e, 'DELETE', '/v1/shop-tokens/' . $b['token']['id'], null, $k['gt'])[0], 'kullanılmamış kod silinir');
    });

    test('P3 QR: 3 dakikadan eski kod reddedilir; başka acentenin dükkanı reddedilir; pasif dükkan reddedilir', function () use ($kur) {
        $k = $kur();
        $e = $k['e'];
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        $e->clock->advance(181);
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 10, 'payment_method' => 'nakit'], $k['et']);
        same([409, 'code_expired'], [$st, $r['error']]);
        // Başka acentenin misafiri bu acenteye özel dükkanda kullanamaz.
        $ag2 = pgAgency($e);
        $m2 = pgUser($e, 'misafir', $ag2);
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], ($k['tok'])($m2));
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 10, 'payment_method' => 'nakit'], $k['et']);
        same([403, 'shop_not_allowed'], [$st, $r['error']]);
        $e->db->exec('UPDATE shops SET is_active = false WHERE id = ?', [$k['shop']]);
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        same(409, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 10, 'payment_method' => 'nakit'], $k['et'])[0]);
        // Acentesiz (paketsiz) bireysel ve personelsiz: kod açamaz.
        $bir = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel']);
        same(403, pgCall($e, 'POST', '/v1/shop-tokens', [], ($k['tok'])($bir))[0]);
    });

    test('P3 yarış: aynı QR ile 12 paralel işlem -> tam 1 başarı, tek kayıt', function () use ($kur) {
        $k = $kur();
        $e = $k['e'];
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        $id = $b['token']['id'];
        $res = parallel(12, static fn(int $i) => ['method' => 'POST', 'path' => '/v1/shop-transactions',
            'body' => ['token_id' => $id, 'amount_gross' => 10 + $i, 'payment_method' => 'nakit'], 'token' => $k['et']], pgCfg(), PG_T0);
        $codes = array_count_values(array_map(static fn($r) => $r['status'], $res));
        same(1, $codes[201] ?? 0, json_encode($codes));
        same(11, $codes[409] ?? 0, json_encode($res[0]));
        same(1, (int)$e->db->value('SELECT count(*) FROM shop_transactions WHERE id = ?', [$id]));
    });

    test('P3 yarış: max_uses=3 kupon, 10 misafir paralel -> en çok 3 kullanım; misafir başına tek', function () use ($kur, $coupon) {
        $k = $kur();
        $e = $k['e'];
        $code = $coupon($e, ['max_uses' => 3, 'agency_id' => $k['ag']]);
        $tokens = [];
        for ($i = 0; $i < 10; $i++) {
            $g = pgUser($e, 'misafir', $k['ag']);
            [$st, $b] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => strtolower($code)], ($k['tok'])($g));
            same(201, $st, json_encode($b));
            $tokens[] = $b['token']['id'];
        }
        $res = parallel(10, static fn(int $i) => ['method' => 'POST', 'path' => '/v1/shop-transactions',
            'body' => ['token_id' => $tokens[$i], 'amount_gross' => 100, 'payment_method' => 'kart', 'coupon_discount' => 99], 'token' => $k['et']], pgCfg(), PG_T0);
        $ok = array_values(array_filter($res, static fn($r) => $r['status'] === 201));
        same(3, count($ok), json_encode(array_map(static fn($r) => [$r['status'], $r['body']['error'] ?? ''], $res)));
        foreach ($ok as $r) {
            same([20.0, 70.0], [(float)$r['body']['transaction']['coupon_discount'], (float)$r['body']['transaction']['amount_net']], 'kupon sunucuda: brüt 100, %10 dükkan = 90, kupon %20 brüt üzerinden = 20 -> 70');
        }
        foreach ($res as $r) {
            if ($r['status'] !== 201) {
                same([409, 'coupon_invalid', 'exhausted'], [$r['status'], $r['body']['error'], $r['body']['reason']]);
            }
        }
        same(3, (int)$e->db->value('SELECT used_count FROM coupons WHERE id = ?', [$code]));
        same(3, (int)$e->db->value('SELECT count(*) FROM coupon_redemptions WHERE coupon_id = ?', [$code]));
        // Tükenmiş kupon artık kod açarken de reddedilir.
        [$st, $b] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code], $k['gt']);
        same([409, 'exhausted'], [$st, $b['reason']]);
    });

    test('P3 kupon: misafir başına tek kullanım, alt limit, sıfır indirim, başka dükkan, /me/coupons', function () use ($kur, $coupon, $get) {
        $k = $kur();
        $e = $k['e'];
        $code = $coupon($e, ['min_spend' => 50]);
        $other = $coupon($e, ['shop_id' => $k['shop'], 'agency_id' => pgAgency($e)]);
        [, $b] = $get($e, '/v1/me/coupons', ['shop_id' => $k['shop']], $k['gt']);
        $codes = array_column($b['items'], 'code');
        ok(in_array($code, $codes, true) && !in_array($other, $codes, true), 'başka acentenin kuponu listelenmez');
        [, $t1] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code], $k['gt']);
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t1['token']['id'], 'amount_gross' => 40, 'payment_method' => 'nakit'], $k['et']);
        same([409, 'min_spend'], [$st, $r['reason']]);
        [, $t2] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code], $k['gt']);
        same(201, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $t2['token']['id'], 'amount_gross' => 60, 'payment_method' => 'nakit'], $k['et'])[0]);
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code], $k['gt']);
        same([409, 'already_used'], [$st, $r['reason']]);
        // Kod açıldıktan sonra kullanıldıysa (iki kod aynı kuponla) işlemde de reddedilir.
        $code2 = $coupon($e);
        [, $a] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code2], $k['gt']);
        [, $c] = pgCall($e, 'POST', '/v1/shop-tokens', ['coupon_id' => $code2], $k['gt']);
        same(201, pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $a['token']['id'], 'amount_gross' => 60, 'payment_method' => 'nakit'], $k['et'])[0]);
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $c['token']['id'], 'amount_gross' => 60, 'payment_method' => 'nakit'], $k['et']);
        same([409, 'already_used'], [$st, $r['reason']]);
        [, $b] = $get($e, '/v1/me/coupons', [], $k['gt']);
        ok(!in_array($code, array_column($b['items'], 'code'), true), 'kullanılan kupon listeden düşer');
    });

    test('P3 puan: bakiye kadar harcanır; paralel çifte harcama yok; iptal puanı geri verir', function () use ($kur) {
        $k = $kur(['discount_percent' => 0]);
        $e = $k['e'];
        $e->db->exec("INSERT INTO point_adjustments (id, guest_uid, points, reason, created_at) VALUES (?, ?, 400, 'hediye', now())", [uniq('pa'), $k['guest']['id']]);
        $toks = [];
        for ($i = 0; $i < 6; $i++) {
            [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
            $toks[] = $b['token']['id'];
        }
        same(400, pgCall($e, 'GET', '/v1/shop-tokens/' . $toks[0], null, $k['et'])[1]['token']['points_available']);
        // Her biri 15 SAR = 300 puan; 400 puanla yalnız biri geçer.
        $res = parallel(6, static fn(int $i) => ['method' => 'POST', 'path' => '/v1/shop-transactions',
            'body' => ['token_id' => $toks[$i], 'amount_gross' => 15, 'payment_method' => 'puan', 'points_spent' => 0], 'token' => $k['et']], pgCfg(), PG_T0);
        $ok = array_values(array_filter($res, static fn($r) => $r['status'] === 201));
        same(1, count($ok), json_encode(array_map(static fn($r) => [$r['status'], $r['body']['error'] ?? ''], $res)));
        same(300, $ok[0]['body']['transaction']['points_spent']);
        same(100, (int)$e->db->value('SELECT bakiye FROM v_puan_bakiye WHERE guest_uid = ?', [$k['guest']['id']]));
        // İptal: puan geri gelir.
        same(200, pgCall($e, 'POST', '/v1/shop-transactions/' . $ok[0]['body']['transaction']['id'] . '/cancel', ['reason' => 'hata'], $k['et'])[0]);
        [, $w] = pgCall($e, 'GET', '/v1/me/wallet', null, $k['gt']);
        same(400, $w['balance']);
        same(1, count($w['adjustments']));
    });

    test('P3 iptal: esnaf 24 saat içinde, sonra 403; süper her zaman; iki kez iptal 409; başka dükkan 404', function () use ($kur) {
        $k = $kur();
        $e = $k['e'];
        $yap = static function () use ($k, $e): string {
            [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
            [$st, $r] = pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 30, 'payment_method' => 'kart'], $k['et']);
            same(201, $st);
            return $r['transaction']['id'];
        };
        $a = $yap();
        $b2 = $yap();
        $c3 = $yap();
        $e->clock->advance(86399);
        // Yeni girişle (saat ilerledi, erişim jetonu süresi doldu) esnaf ve süper jetonları.
        $et = ($k['tok'])($k['esnaf']);
        $st = ($k['tok'])($k['super']);
        same(200, pgCall($e, 'POST', '/v1/shop-transactions/' . $a . '/cancel', ['reason' => 'yanlış tutar'], $et)[0], '23:59:59');
        [$s2, $r] = pgCall($e, 'POST', '/v1/shop-transactions/' . $a . '/cancel', ['reason' => 'x'], $et);
        same([409, 'already_cancelled'], [$s2, $r['error']]);
        $e->clock->advance(1);
        [$s2, $r] = pgCall($e, 'POST', '/v1/shop-transactions/' . $b2 . '/cancel', ['reason' => 'geç'], $et);
        same([403, 'cancel_window_closed'], [$s2, $r['error']]);
        same('ok', $e->db->value('SELECT status FROM shop_transactions WHERE id = ?', [$b2]));
        same(200, pgCall($e, 'POST', '/v1/shop-transactions/' . $b2 . '/cancel', ['reason' => 'risk', 'alarm_id' => 'a1'], $st)[0], 'süper her zaman');
        same(400, pgCall($e, 'POST', '/v1/shop-transactions/' . $c3 . '/cancel', [], $st)[0], 'neden zorunlu');
        // Başka dükkanın esnafı.
        $shop2 = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, agency_id, name) VALUES (?, NULL, ?)', [$shop2, 'İkinci']);
        $es2 = pgUser($e, 'esnaf', null, ['shop_id' => $shop2]);
        same(404, pgCall($e, 'POST', '/v1/shop-transactions/' . $c3 . '/cancel', ['reason' => 'x'], ($k['tok'])($es2))[0]);
        same(403, pgCall($e, 'POST', '/v1/shop-transactions/' . $c3 . '/cancel', ['reason' => 'x'], ($k['tok'])($k['guest']))[0]);
        ok((int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'shop_tx_cancel' AND target_id IN (?, ?)", [$a, $b2]) === 2, 'iptal denetimi');
    });

    test('P3 liste: esnaf yalnız kendi dükkanı, misafir yalnız kendisi, süper/muhasebe süzgeçli; yönetici 403 değil kendi', function () use ($kur, $get) {
        $k = $kur();
        $e = $k['e'];
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 30, 'payment_method' => 'kart'], $k['et']);
        $id = $b['token']['id'];
        $shop2 = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, agency_id, name) VALUES (?, NULL, ?)', [$shop2, 'İkinci']);
        $es2 = pgUser($e, 'esnaf', null, ['shop_id' => $shop2]);
        $t2 = ($k['tok'])($es2);
        [, $l] = $get($e, '/v1/shop-transactions', ['shop_id' => $k['shop']], $t2);
        same([], $l['items'], 'esnafın shop_id süzgeci yok sayılır, kendi dükkanı');
        same(404, pgCall($e, 'GET', '/v1/shop-transactions/' . $id, null, $t2)[0]);
        [, $l] = $get($e, '/v1/shop-transactions', [], $k['et']);
        same([$id], array_column($l['items'], 'id'));
        $other = pgUser($e, 'misafir', $k['ag']);
        [, $l] = $get($e, '/v1/shop-transactions', ['guest_uid' => $k['guest']['id']], ($k['tok'])($other));
        same([], $l['items']);
        $mu = pgUser($e, 'muhasebe');
        [, $l] = $get($e, '/v1/shop-transactions', ['guest_agency_id' => $k['ag'], 'status' => 'ok'], ($k['tok'])($mu));
        same([$id], array_column($l['items'], 'id'));
        same(400, $get($e, '/v1/shop-transactions', ['status' => 'x'], $k['st'])[0]);
        same(200, pgCall($e, 'GET', '/v1/shop-transactions/' . $id, null, $k['gt'])[0]);
    });

    test('P3 değerlendirme: yalnız işlemi yapan misafir, bir kez; iptal edilen olmaz; esnaf kendi dükkanını okur; süper siler', function () use ($kur, $get) {
        $k = $kur();
        $e = $k['e'];
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 30, 'payment_method' => 'kart'], $k['et']);
        $id = $b['token']['id'];
        $other = pgUser($e, 'misafir', $k['ag']);
        same(404, pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $id, 'rating' => 5], ($k['tok'])($other))[0]);
        same(400, pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $id, 'rating' => 6], $k['gt'])[0]);
        same(400, pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $id, 'rating' => 4, 'comment' => str_repeat('a', 501)], $k['gt'])[0]);
        [$st, $r] = pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $id, 'rating' => 2, 'comment' => 'yavaş', 'complaint' => true], $k['gt']);
        same(201, $st);
        same([$k['shop'], true], [$r['review']['shop_id'], $r['review']['complaint']]);
        same(409, pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $id, 'rating' => 5], $k['gt'])[0]);
        [, $l] = $get($e, '/v1/shop-reviews', [], $k['et']);
        same([$id], array_column($l['items'], 'tx_id'));
        [, $w] = pgCall($e, 'GET', '/v1/me/wallet', null, $k['gt']);
        same(1, count($w['reviews']));
        same(403, pgCall($e, 'DELETE', '/v1/shop-reviews/' . $id, null, $k['et'])[0]);
        same(200, pgCall($e, 'DELETE', '/v1/shop-reviews/' . $id, null, $k['st'])[0]);
        // İptal edilen alışveriş değerlendirilemez.
        [, $b] = pgCall($e, 'POST', '/v1/shop-tokens', [], $k['gt']);
        pgCall($e, 'POST', '/v1/shop-transactions', ['token_id' => $b['token']['id'], 'amount_gross' => 30, 'payment_method' => 'kart'], $k['et']);
        pgCall($e, 'POST', '/v1/shop-transactions/' . $b['token']['id'] . '/cancel', ['reason' => 'x'], $k['et']);
        same(409, pgCall($e, 'POST', '/v1/shop-reviews', ['tx_id' => $b['token']['id'], 'rating' => 3], $k['gt'])[0]);
    });


    test('P3 esnaf hesabı: süper admin açar (kod + PIN), ikinci kez 409, PIN sıfırlama oturumu kapatır, kapatma yumuşak siler', function () use ($kur, $get) {
        $k = $kur();
        $e = $k['e'];
        $shop = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, agency_id, name, phone) VALUES (?, ?, ?, ?)', [$shop, $k['ag'], 'Hurmacı', '0555']);
        same(403, pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", [], $k['et'])[0], 'esnaf açamaz');
        same(400, pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", ['pin' => '12'], $k['st'])[0]);
        same(400, pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", ['pin' => '111111'], $k['st'])[0], 'zayıf PIN');
        [$st, $b] = pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", ['pin' => '583920'], $k['st']);
        same(201, $st);
        same('583920', $b['pin']);
        ok(preg_match('/^[A-Z2-9]{6}$/', $b['merchant_code']) === 1, 'kod biçimi');
        $uid = $b['uid'];
        $u = $e->db->one('SELECT user_type, shop_id, agency_id, user_name, user_tel FROM users WHERE id = ?', [$uid]);
        same(['esnaf', $shop, $k['ag'], 'Hurmacı', '0555'], [$u['user_type'], $u['shop_id'], $u['agency_id'], $u['user_name'], $u['user_tel']]);
        same([$uid, $b['merchant_code']], array_values($e->db->one('SELECT owner_uid, merchant_code FROM shops WHERE id = ?', [$shop])));
        same('pin', $e->db->value('SELECT kind FROM auth_secrets WHERE user_id = ?', [$uid]));
        same(409, pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", [], $k['st'])[0], 'ikinci hesap yok');
        $code = $b['merchant_code'];
        $hash = $e->db->value('SELECT hash FROM auth_secrets WHERE user_id = ?', [$uid]);

        [$st, $b] = pgCall($e, 'POST', "/v1/shops/$shop/merchant-account/reset", [], $k['st']);
        same(200, $st);
        same([$uid, $code], [$b['uid'], $b['merchant_code']], 'aynı hesap, aynı kod');
        ok(preg_match('/^\d{6}$/', $b['pin']) === 1);
        ok($hash !== $e->db->value('SELECT hash FROM auth_secrets WHERE user_id = ?', [$uid]), 'PIN değişti');

        same(200, pgCall($e, 'DELETE', "/v1/shops/$shop/merchant-account", null, $k['st'])[0]);
        same(null, $e->db->value('SELECT owner_uid FROM shops WHERE id = ?', [$shop]));
        ok($e->db->value('SELECT deleted_at FROM users WHERE id = ?', [$uid]) !== null, 'yumuşak silindi');
        same(null, $e->db->value('SELECT kind FROM auth_secrets WHERE user_id = ?', [$uid]));
        same(404, pgCall($e, 'POST', "/v1/shops/$shop/merchant-account/reset", [], $k['st'])[0], 'hesapsız sıfırlama');
        [$st, $b] = pgCall($e, 'POST', "/v1/shops/$shop/merchant-account", [], $k['st']);
        same(201, $st, 'kapatıldıktan sonra yeniden açılır');
        same($code, $b['merchant_code'], 'dükkan kodu korunur');
        ok($b['uid'] !== $uid);
        $n = (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE target_type = 'shop' AND target_id = ? AND action IN ('merchant_create', 'user_delete')", [$shop]);
        ok($n >= 4, "denetim kaydı: $n");

        // Acente admini esnaf raporunda yalnız kendi acentesinin misafir işlemlerini görür.
        $aa = pgUser($e, 'acente_admin', $k['ag']);
        [$st, $l] = $get($e, '/v1/shop-transactions', ['guest_agency_id' => 'baska'], ($k['tok'])($aa));
        same(200, $st);
        ok(array_filter($l['items'], static fn($t) => $t['guest_agency_id'] !== $k['ag']) === [], 'yalnız kendi acentesi');
    });

    test('P3 rt: esnaf kanalı yalnız kendi dükkanı', function () use ($kur) {
        $k = $kur();
        $s = $k['e']->api->services();
        $esnaf = $s->auth();
        $ctx = static function (array $u) use ($k, $s) {
            $row = $k['e']->db->one('SELECT * FROM users WHERE id = ?', [$u['id']]);
            return \UmreApi\Auth\Ctx::fromUser($row, 'pin', false);
        };
        ok($s->rtCan($ctx($k['esnaf']), 'esnaf:' . $k['shop']));
        ok(!$s->rtCan($ctx($k['esnaf']), 'esnaf:baska'));
        ok(!$s->rtCan($ctx($k['guest']), 'esnaf:' . $k['shop']));
        ok($s->rtCan($ctx($k['super']), 'esnaf:' . $k['shop']));
        unset($esnaf);
    });
};
