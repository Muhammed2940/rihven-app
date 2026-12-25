<?php
declare(strict_types=1);

// Demo verisi (PostgreSQL). tool/DEMO_HESAPLARI.md'deki hesaplarla uyumlu: aynı Kullanıcı ID'leri,
// aynı acente/sefer/otel kimlikleri: acente, 7 hesap, Mekke/Medine seferleri, oteller, odalar, döviz,
// duyurular, etkinlik takvimi, rehber ataması. Ezan vakitleri sunucuda hesaplanır (elle düzeltme yok).
// Kullanım:
//   php bin/seed.php                 eksikleri ekler; var olan hesabın PIN/şifresine DOKUNMAZ
//   php bin/seed.php --reset         demo_ kayıtlarını silip baştan kurar (yeni PIN/şifreler)
//   php bin/seed.php --dsn=... --user=postgres
// Üretilen PIN/şifreler ekrana ve <gizli klasör>/seed_sonuc.local.md dosyasına yazılır (git'e girmez).
// config.php gerekir (pepper; PIN özetleri ona bağlıdır). Kök için config.php: 'root_uid' => 'demo_root'.

use UmreApi\Auth\PgAccounts;
use UmreApi\Clock;
use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Factory;
use UmreApi\Secrets;

require __DIR__ . '/_cli.php';

$opts = getopt('', ['dsn:', 'user:', 'pass:', 'reset']);
$privateDir = Factory::privateDir(dirname(__DIR__));
if (!is_file($privateDir . '/config.php')) {
    fwrite(STDERR, "config.php yok: $privateDir (pepper gerekli).\n");
    exit(2);
}
$cfg = Config::withDefaults((array)require $privateDir . '/config.php');
foreach (['dsn' => 'db_dsn', 'user' => 'db_user', 'pass' => 'db_pass'] as $o => $k) {
    $env = getenv('UMRE_DB_' . strtoupper($o));
    if (is_string($opts[$o] ?? null)) {
        $cfg[$k] = $opts[$o];
    } elseif (is_string($env) && $env !== '') {
        $cfg[$k] = $env;
    }
}
if (!Secrets::validPepper($cfg['pepper'] ?? null)) {
    fwrite(STDERR, "config.php: pepper eksik ya da kısa.\n");
    exit(2);
}
$db = Db::fromConfig($cfg);
if ($db === null) {
    fwrite(STDERR, "db_dsn yok.\n");
    exit(2);
}
$clock = new Clock();
$acc = new PgAccounts($db, $clock, (string)$cfg['pepper'], $cfg);

const AG = 'demo_agency_hekzapot';
$users = [
    // id, login_id, user_type, agency, ad, cinsiyet, tc
    ['demo_root', '1000146', 'super_admin', null, 'Süper Admin', 'Erkek', '10000000146'],
    ['demo_acente_admin', '2380412', 'acente_admin', AG, 'Ahmet Yılmaz (Rehber)', 'Erkek', '20000000282'],
    ['demo_yonetici', '2275816', 'yonetici', null, 'Zeynep Arslan (Genel Yönetici)', 'Kadın', '20000000350'],
    ['demo_rehber', '7070701', 'rehber', AG, 'Ömer Faruk Aydın (Rehber)', 'Erkek', null],
    ['demo_misafir_1', '5210116', 'misafir', AG, 'Mehmet Demir', 'Erkek', '30000000328'],
    ['demo_misafir_2', '3747369', 'misafir', AG, 'Ayşe Demir', 'Kadın', '30000000496'],
    ['demo_misafir_3', '5528295', 'misafir', AG, 'Fatma Kaya', 'Kadın', '30000000564'],
];
$rooms = [
    'demo_misafir_1' => ['demo_room_mekke_101', 'demo_room_medine_201'],
    'demo_misafir_2' => ['demo_room_mekke_102', 'demo_room_medine_202'],
    'demo_misafir_3' => ['demo_room_mekke_102', 'demo_room_medine_202'],
];

$out = [];
try {
    $db->tx(function (Db $db) use ($opts, $users, $rooms, $acc, &$out): void {
        if (isset($opts['reset'])) {
            $db->exec("DELETE FROM users WHERE id LIKE 'demo\\_%'");
            $db->exec("DELETE FROM agencies WHERE id LIKE 'demo\\_%'");
        }
        $db->exec(
            'INSERT INTO agencies (id, name, phone, email, is_active) VALUES (?, ?, ?, ?, true)
             ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name',
            [AG, 'Hekzapot Turizm', '+90 212 000 00 00', 'bilgi@hekzapot.example']
        );
        $trips = [
            ['demo_trip_mekke', 'Aralık Umresi - Mekke', 'Mekke', '2026-12-05', '2026-12-14', 'Mekke ziyaretleri ve umre ibadeti'],
            ['demo_trip_medine', 'Aralık Umresi - Medine', 'Medine', '2026-12-14', '2026-12-19', 'Mescid-i Nebevi ve Medine ziyaretleri'],
        ];
        foreach ($trips as [$id, $name, $loc, $s, $e, $note]) {
            $db->exec(
                'INSERT INTO trips (id, agency_id, name, location, start_date, end_date, note) VALUES (?, ?, ?, ?, ?, ?, ?)
                 ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, start_date = EXCLUDED.start_date, end_date = EXCLUDED.end_date',
                [$id, AG, $name, $loc, $s . 'T00:00:00Z', $e . 'T00:00:00Z', $note]
            );
        }
        $hotels = [
            ['demo_hotel_mekke', 'demo_trip_mekke', 'Swissotel Al Maqam', 'Mekke', 'Abraj Al Bait, İbrahim Al Khalil Cd., Mekke', 21.4189, 39.8256],
            ['demo_hotel_medine', 'demo_trip_medine', 'Pullman Zamzam Madinah', 'Medine', 'Amr Bin Al Jamouh Cd., Medine', 24.4710, 39.6070],
        ];
        foreach ($hotels as [$id, $trip, $name, $city, $addr, $lat, $lng]) {
            $db->exec(
                'INSERT INTO hotels (id, agency_id, trip_id, name, city, address, capacity, lat, lng) VALUES (?, ?, ?, ?, ?, ?, 40, ?, ?)
                 ON CONFLICT (id) DO NOTHING',
                [$id, AG, $trip, $name, $city, $addr, $lat, $lng]
            );
        }
        foreach ([
            ['demo_room_mekke_101', 'demo_hotel_mekke', '101', 4, 'Erkek'], ['demo_room_mekke_102', 'demo_hotel_mekke', '102', 4, 'Kadın'],
            ['demo_room_mekke_103', 'demo_hotel_mekke', '103', 2, 'Karma'], ['demo_room_medine_201', 'demo_hotel_medine', '201', 4, 'Erkek'],
            ['demo_room_medine_202', 'demo_hotel_medine', '202', 4, 'Kadın'], ['demo_room_medine_203', 'demo_hotel_medine', '203', 2, 'Karma'],
        ] as [$id, $h, $no, $cap, $g]) {
            $db->exec('INSERT INTO rooms (id, agency_id, hotel_id, room_number, capacity, gender, note) VALUES (?, ?, ?, ?, ?, ?, \'\') ON CONFLICT (id) DO NOTHING',
                [$id, AG, $h, $no, $cap, $g]);
        }
        foreach ([['demo_cur_usd', '🇺🇸', 'Amerikan Doları', '42.35'], ['demo_cur_eur', '🇪🇺', 'Euro', '49.10'],
                  ['demo_cur_sar', '🇸🇦', 'Suudi Riyali', '11.29'], ['demo_cur_gbp', '🇬🇧', 'İngiliz Sterlini', '56.40']] as [$id, $em, $name, $v]) {
            $db->exec('INSERT INTO currencies (id, agency_id, name, value, emoji) VALUES (?, ?, ?, ?, ?) ON CONFLICT (id) DO NOTHING', [$id, AG, $name, $v, $em]);
        }
        foreach ([
            ['demo_notif_1', 'Hoş geldiniz', 'Hekzapot Turizm ailesine hoş geldiniz. Umre yolculuğunuzla ilgili tüm duyurular buradan paylaşılacaktır.', 72],
            ['demo_notif_2', 'Pasaport ve vize', 'Pasaportlarınızın en az 6 ay geçerli olduğundan emin olunuz. Vize işlemleri için belgelerinizi rehberinize teslim ediniz.', 26],
            ['demo_notif_3', 'Bilgilendirme toplantısı', "Umre öncesi bilgilendirme toplantımız yarın saat 20:00'de acentemizde yapılacaktır. Katılımınızı rica ederiz.", 2],
        ] as [$id, $t, $m, $h]) {
            $db->exec('INSERT INTO notifications (id, agency_id, title, message, created_at) VALUES (?, ?, ?, ?, now() - make_interval(hours => ?)) ON CONFLICT (id) DO NOTHING',
                [$id, AG, $t, $m, $h]);
        }
        foreach ([
            ['demo_event_1', 'demo_trip_mekke', 'Umre ibadeti (ihram, tavaf, sa\'y)', 'Otel lobisinde toplanılacak, ihramlar otelde giyilecek.', '2026-12-06', '09:00', '4 saat'],
            ['demo_event_2', 'demo_trip_mekke', 'Mekke ziyaretleri', 'Sevr, Arafat, Müzdelife ve Mina ziyareti.', '2026-12-09', '08:30', '5 saat'],
            ['demo_event_3', 'demo_trip_medine', 'Medine ziyaretleri', 'Kuba Mescidi, Uhud ve Kıbleteyn ziyareti.', '2026-12-16', '09:00', '4 saat'],
        ] as [$id, $trip, $t, $d, $day, $time, $dur]) {
            $db->exec('INSERT INTO events (id, agency_id, trip_id, title, description, date, time, duration) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                       ON CONFLICT (id) DO NOTHING', [$id, AG, $trip, $t, $d, $day . 'T06:00:00Z', $time, $dur]);
        }
        $db->exec("INSERT INTO platform_settings (id, data) VALUES ('app', '{\"maintenance_mode\": false, \"min_build\": 0}'::jsonb) ON CONFLICT (id) DO NOTHING");

        foreach ($users as [$id, $lid, $type, $ag, $name, $g, $tc]) {
            $isMisafir = $type === 'misafir';
            [$mo, $me] = $rooms[$id] ?? [null, null];
            $db->exec(
                'INSERT INTO users (id, login_id, user_type, account_kind, agency_id, user_name, user_tc, cinsiyet, auth_provider,
                                    mekke_seferi_id, medine_seferi_id, mekke_otel_id, medine_otel_id, mekke_oda_id, medine_oda_id, auth_migrated)
                 VALUES (?, ?, ?, \'standart\', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, true)
                 ON CONFLICT (id) DO UPDATE SET login_id = EXCLUDED.login_id, user_type = EXCLUDED.user_type, agency_id = EXCLUDED.agency_id,
                   user_name = EXCLUDED.user_name, disabled = false, deleted_at = NULL',
                [$id, $lid, $type, $ag, $name, $tc, $g, $isMisafir ? 'pin' : 'password',
                 $isMisafir ? 'demo_trip_mekke' : null, $isMisafir ? 'demo_trip_medine' : null,
                 $isMisafir ? 'demo_hotel_mekke' : null, $isMisafir ? 'demo_hotel_medine' : null, $mo, $me]
            );
            $has = $db->value('SELECT 1 FROM auth_secrets WHERE user_id = ?', [$id]) !== null;
            if (!$has) {
                $kind = PgAccounts::kindFor($type);
                $secret = $kind === 'pin' ? Secrets::pin() : Secrets::password(10);
                $acc->storeSecret($id, $kind, $secret, null);
                $out[] = [$lid, $type, $name, $secret];
            }
        }
        $db->exec("UPDATE users SET rehber_uid = 'demo_rehber' WHERE id = 'demo_misafir_1'");
        $db->exec("INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES ('demo_trip_mekke_demo_rehber', 'demo_trip_mekke', 'demo_rehber', ?)
                   ON CONFLICT (id) DO NOTHING", [AG]);
        $db->exec("INSERT INTO guide_assignments (rehber_id, haci_id) VALUES ('demo_rehber', 'demo_misafir_1') ON CONFLICT DO NOTHING");
    });
} catch (\Throwable $e) {
    fwrite(STDERR, 'Seed başarısız: ' . $e->getMessage() . "\n");
    exit(1);
}

echo "Demo verisi hazır (acente " . AG . ").\n";
if (($cfg['root_uid'] ?? null) !== 'demo_root') {
    echo "Not: kök için config.php'de 'root_uid' => 'demo_root' olmalı.\n";
}
if ($out === []) {
    echo "Yeni PIN/şifre üretilmedi (hesapların özeti zaten var; yenilemek için --reset).\n";
    exit(0);
}
$md = "# Seed sonucu (GİZLİ, git'e girmez)\n\n" . gmdate('Y-m-d H:i') . " UTC\n\n| Kullanıcı ID | Tip | Ad | PIN/Şifre |\n|---|---|---|---|\n";
foreach ($out as [$lid, $type, $name, $secret]) {
    $md .= "| `$lid` | $type | $name | `$secret` |\n";
    printf("%s  %-13s %-32s %s\n", $lid, $type, $name, $secret);
}
$file = $privateDir . '/seed_sonuc.local.md';
file_put_contents($file, $md);
@chmod($file, 0600);
echo "Yazıldı: $file\n";
