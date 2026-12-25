<?php
declare(strict_types=1);

namespace UmreApi\Tests;

use UmreApi\Migration\Exporter;
use UmreApi\Migration\Importer;
use UmreApi\Migration\Ndjson;
use UmreApi\Migration\Schema;
use UmreApi\Migration\SecretIssuer;
use UmreApi\Modules\Users\IlkSifreler;
use UmreApi\Migration\Verifier;
use UmreApi\RealtimeClient;
use UmreApi\Ts;

final class P7FakeRtdb implements RealtimeClient
{
    /** @param array<string,mixed> $tree */
    public function __construct(private array $tree)
    {
    }

    public function get(string $path)
    {
        return $this->tree[$path] ?? null;
    }
}

// P7 taşıma araçları: Firestore/RTDB dökümü → PostgreSQL içe aktarma → doğrulama (sahte kaynakla).
return static function (): void {
    $tmp = static function (): string {
        $d = sys_get_temp_dir() . '/umre_tasima_' . bin2hex(random_bytes(4));
        mkdir($d, 0700, true);
        return $d;
    };

    test('P7 taşıma: döküm → içe aktarma → doğrulama; dönüşümler, yetim referans, bozuk satır, yeniden çalıştırma', function () use ($tmp) {
        $e = pgEnv();
        $ag = uniq('tag');
        $u1 = uniq('tu1');
        $u2 = uniq('tu2');
        $u3 = uniq('tu3');
        $trip = uniq('ttrip');
        $grp = uniq('tgrp');
        $sh = 'dm_' . uniq('ts');
        $lid = newLoginId();
        $code = 'TK' . strtoupper(bin2hex(random_bytes(3)));
        $t = new Ts(PG_T0 - 86400);

        $fs = new FakeFirestore();
        $fs->docs = [
            "agencies/$ag" => ['name' => 'Taşıma Turizm', 'is_active' => true, 'created_at' => $t, 'logo_url' => 'x'],
            "users/$u1" => ['user_name' => 'Ali Veli', 'user_type' => 'misafir', 'agency_id' => $ag, 'mekke_seferi_id' => $trip,
                'mekke_otel_id' => 'yok-otel', 'fcm_token' => 'fcm-token-12345', 'location_consent' => true, 'created_at' => $t, 'user_tc' => ''],
            "users/$u2" => ['user_name' => 'Rehber', 'user_type' => 'rehber', 'agency_id' => $ag, 'created_at' => $t],
            // Silinmiş acenteye bağlı misafir: agency_id NULL yapılır, sonra users_misafir_acente kısıtına takılır → hata, durmaz.
            "users/$u3" => ['user_name' => 'Yetim', 'user_type' => 'misafir', 'agency_id' => uniq('silinmis'), 'created_at' => $t],
            "login_ids/$lid" => ['uid' => $u1, 'created_at' => $t],
            "auth_secrets/$u1" => ['hash' => 'bcrypt-hmac-ozet', 'kind' => 'pin', 'updated_at' => $t, 'updated_by' => $u2],
            "trips/$trip" => ['name' => 'Ocak Umresi', 'agency_id' => $ag, 'location' => 'mekke', 'start_date' => $t, 'created_at' => $t],
            "coupons/$code" => ['title' => 'Kış', 'type' => 'percent', 'value' => 10, 'agency_id' => 'all', 'shop_id' => 'all',
                'active' => true, 'valid_from' => $t, 'valid_until' => new Ts(PG_T0 + 86400 * 30), 'used_count' => 0, 'created_at' => $t],
            "entitlements/$u1" => ['paket' => 'aile', 'status' => 'active', 'source' => 'admin', 'paid_until' => new Ts(PG_T0 + 86400 * 10),
                'mekke_start' => new Ts(PG_T0), 'mekke_hotel' => 'Hilton', 'updated_at' => $t],
            "hatim_groups/$grp" => ['name' => 'Aile Hatmi', 'niyet' => '', 'unit' => 'cuz', 'total' => 30, 'round' => 1, 'done_count' => 1,
                'status' => 'active', 'is_public' => false, 'agency_id' => $ag, 'owner_uid' => $u1, 'member_count' => 2,
                'members' => [$u1, $u2], 'holds' => [$u1 => 1], 'created_at' => $t, 'updated_at' => $t],
            "hatim_groups/$grp/parts/3" => ['round' => 1, 'uid' => $u1, 'name' => 'Ali', 'status' => 'done', 'taken_at' => $t, 'done_at' => new Ts(PG_T0)],
            "sohbetler/$sh" => ['tur' => 'dm', 'agency_id' => $ag, 'uyeler' => [$u1, $u2], 'adlar' => [$u1 => 'Ali', $u2 => 'Rehber'],
                'okundu' => [$u1 => $t], 'son_mesaj' => ['metin' => 'Selam', 'gonderen' => $u1], 'guncellendi' => $t, 'olusturuldu' => $t],
            "sohbetler/$sh/mesajlar/m1" => ['gonderen' => $u1, 'gonderen_ad' => 'Ali', 'tur' => 'yazi', 'metin' => 'Selam', 'zaman' => $t],
            'mekke_prayer_times/2026-12-24' => ['day' => 'Perşembe', 'hicri' => 'x', 'imsak' => '05:40', 'manual' => true],
            'mekke_prayer_times/2026-12-23' => ['day' => 'Çarşamba', 'imsak' => '05:39'], // otomatik: aktarılmaz
        ];
        $rt = new P7FakeRtdb(['locations' => [$ag => [$u1 => ['latitude' => 21.42, 'longitude' => 39.82, 'timestamp' => PG_T0 * 1000, 'userName' => 'Ali']]]]);
        $dir = $tmp();
        $ex = new Exporter($fs, $rt);
        $ex->run($dir);
        same(3, $ex->counts['users']);
        same(1, $ex->counts['hatim_groups/*/parts']);
        ok(is_file($dir . '/ozet.json') && is_file(Ndjson::file($dir, 'rtdb')), 'özet ve rtdb dökümü');
        $line = json_decode((string)strtok((string)file_get_contents(Ndjson::file($dir, 'agencies')), "\n"), true);
        same(['__ts' => PG_T0 - 86400], $line['data']['created_at'], 'zaman damgası korunur');
        // firebase auth:export çıktısı: Google kimliği auth_identities'e (u1 PIN'li, ek olarak Google da bağlı).
        $sub = 'gsub-' . bin2hex(random_bytes(4));
        file_put_contents($dir . '/firebase_auth.json', json_encode(['users' => [
            ['localId' => $u1, 'email' => 'ali@x.test', 'emailVerified' => true, 'createdAt' => (string)(PG_T0 * 1000),
                'providerUserInfo' => [['providerId' => 'google.com', 'rawId' => $sub, 'email' => 'ali@x.test'], ['providerId' => 'password', 'rawId' => 'x']]],
        ]]));
        // Bozuk satır: okuma hatası sayılır, durmaz.
        file_put_contents(Ndjson::file($dir, 'currencies'), "{bozuk\n", FILE_APPEND);

        $db = $e->db;
        $schema = new Schema($db);
        ok(array_search('agencies', $schema->order(['users', 'agencies', 'trips']), true) === 0, 'FK sırası: acente önce');

        // Prova: hiçbir şey yazılmaz.
        $rep = (new Importer($db, $schema, PG_T0))->run($dir, true);
        same(['ok' => 2, 'error' => 1], $rep['tables']['users'], 'provada da sayılır');
        same(0, (int)$db->value('SELECT count(*) FROM users WHERE id = ?', [$u1]), 'prova geri alındı');

        $rep = (new Importer($db, $schema, PG_T0))->run($dir);
        same(['ok' => 2, 'error' => 1], $rep['tables']['users'], 'iki kullanıcı, biri hata');
        ok($rep['errors'] >= 2, 'yetim misafir + bozuk satır');
        same(1, $rep['warnings']['yetim_referans:users.agency_id'] ?? 0);
        ok(($rep['skipped_fields']['agencies.logo_url'] ?? 0) === 1, 'bilinmeyen alan raporlanır');
        $errs = array_map(static fn($l) => json_decode($l, true), array_filter(explode("\n", (string)file_get_contents($dir . '/hatalar.ndjson'))));
        ok(in_array("users/$u3", array_column($errs, 'src'), true), 'hata dosyasında kaynak');

        $u = $db->one('SELECT * FROM users WHERE id = ?', [$u1]);
        same([$lid, $trip, null, null, true], [$u['login_id'], $u['mekke_seferi_id'], $u['mekke_otel_id'], $u['user_tc'], $u['location_consent']], "olmayan otel NULL, '' NULL");
        same(1, $rep['warnings']['yetim_referans:users.mekke_otel_id'] ?? 0);
        same(['google', $u1, true], array_values($db->one('SELECT provider, user_id, email_verified FROM auth_identities WHERE subject = ?', [$sub])));
        same(['fcm', 'android', $u1], array_values($db->one('SELECT provider, platform, user_id FROM push_devices WHERE token = ?', ['fcm-token-12345'])));
        same('bcrypt_hmac', $db->value('SELECT algo FROM auth_secrets WHERE user_id = ?', [$u1]));
        same([null, null], array_values($db->one('SELECT agency_id, shop_id FROM coupons WHERE id = ?', [$code])), "'all' → NULL");
        $plan = json_decode((string)$db->value('SELECT plan FROM entitlements WHERE user_id = ?', [$u1]), true);
        ksort($plan);
        same(['mekke_hotel' => 'Hilton', 'mekke_start' => gmdate('Y-m-d', PG_T0)], $plan);
        same(2, (int)$db->value('SELECT count(*) FROM hatim_members WHERE group_id = ?', [$grp]));
        same(1, (int)$db->value('SELECT holds FROM hatim_members WHERE group_id = ? AND user_id = ?', [$grp, $u1]));
        same([3, 'done'], array_values($db->one('SELECT n, status FROM hatim_parts WHERE group_id = ?', [$grp])));
        same(['Selam', $u1], array_values($db->one('SELECT son_mesaj_metin, son_mesaj_gonderen FROM sohbetler WHERE id = ?', [$sh])));
        same(2, (int)$db->value('SELECT count(*) FROM sohbet_uyeleri WHERE sohbet_id = ?', [$sh]));
        same('Selam', $db->value('SELECT metin FROM mesajlar WHERE sohbet_id = ? AND id = ?', [$sh, 'm1']));
        same(['Perşembe', '05:40'], array_values($db->one("SELECT gun, imsak FROM prayer_times WHERE city = 'mekke' AND day = '2026-12-24'")));
        same(0, (int)$db->value("SELECT count(*) FROM prayer_times WHERE city = 'mekke' AND day = '2026-12-23'"), 'otomatik gün aktarılmaz');
        same([21.42, $ag], [(float)$db->value('SELECT latitude FROM user_locations WHERE user_id = ?', [$u1]), $db->value('SELECT agency_id FROM user_locations WHERE user_id = ?', [$u1])]);

        // Yeniden çalıştırma: çoğalma yok, değişiklik güncellenir.
        $fs->docs["agencies/$ag"]['name'] = 'Taşıma Turizm 2';
        (new Exporter($fs, $rt))->run($dir);
        $rep2 = (new Importer($db, $schema, PG_T0))->run($dir);
        same(['ok' => 2, 'error' => 1], $rep2['tables']['users']);
        same('Taşıma Turizm 2', $db->value('SELECT name FROM agencies WHERE id = ?', [$ag]));
        same(1, (int)$db->value('SELECT count(*) FROM push_devices WHERE token = ?', ['fcm-token-12345']));
        same(1, (int)$db->value('SELECT count(*) FROM mesajlar WHERE sohbet_id = ?', [$sh]));

        $v = (new Verifier($db))->run($dir);
        same(1, $v['collections']['users']['missing'], 'aktarılamayan misafir eksik görünür');
        ok(!$v['ok'], 'eksik varsa doğrulama başarısız');
        same(0, $v['collections']['agencies']['missing'] + $v['collections']['agencies']['mismatch']);
        ok(isset($v['orphan_assignments']['mekke_otel_id'], $v['no_secret_accounts']), 'atama ve şifre raporu');
        // Hatalı kullanıcı düzeltilirse doğrulama geçer.
        unset($fs->docs["users/$u3"]);
        (new Exporter($fs, $rt))->run($dir);
        (new Importer($db, $schema, PG_T0))->run($dir);
        ok((new Verifier($db))->run($dir)['ok'], 'doğrulama geçti');

        // Şifresi taşınamayan rehber ($u2): yeni şifre, ilk girişte değiştirme zorunlu, düz metin şifreli ilk_sifreler'de.
        $svc = $e->api->services();
        $iss = new SecretIssuer($svc);
        ok(in_array($u2, array_column($iss->pending(), 'uid'), true) && !in_array($u1, array_column($iss->pending(), 'uid'), true));
        $done = $iss->issue($ag);
        same([$u2], array_column($done, 'uid'));
        ok(preg_match('/^\d{7}$/', $done[0]['login_id']) === 1, 'Kullanıcı ID ayrıldı');
        $sec = $db->one('SELECT * FROM auth_secrets WHERE user_id = ?', [$u2]);
        same(['password', true], [$sec['kind'], $sec['must_change']]);
        $plain = (new IlkSifreler($svc))->decrypt($u2, (string)$db->value('SELECT sifre_enc FROM ilk_sifreler WHERE user_id = ?', [$u2]));
        ok(is_string($plain) && $svc->accounts()->verify($plain, $sec), 'ilk şifre özetle eşleşir');
        same([], $iss->issue($ag), 'ikinci çalıştırma bir şey üretmez');
    });
};
