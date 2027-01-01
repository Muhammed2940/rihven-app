# Modül rehberi (PostgreSQL modu, `auth_mode = 'pg'`)

Bir özellik paketi (P1 acente, P2 duyuru/içerik, P3 esnaf/finans, P4 hatim/mesaj/arkadaş) **yalnız kendi
klasörüne** yazar. Ortak dosyalara (`Api.php`, `Services.php`, `Router.php`, `tests/run.php`, `pg_tests.php`) dokunmayın.
Ortak değişiklik gerekiyorsa ana oturuma bildirin.

```
src/Modules/<Ad>/boot.php        (isteğe bağlı) servis ve rt kanalı kaydı
src/Modules/<Ad>/routes.php      uçlar
src/Modules/<Ad>/*.php           sınıflar: namespace UmreApi\Modules\<Ad>
sql/0NN_<ad>.sql                 göç (numara aralığı aşağıda)
tests/modules/<paket>_<ad>_test.php
```

Yükleme sırası (`Router::loadModules`): önce **tüm** `boot.php` dosyaları (ada göre), sonra tüm `routes.php`.
Böylece bir modülün uçları başka modülün `boot.php`'de kaydettiği servisi kullanabilir.

## 1. boot.php: servis ve gerçek zaman kanalı

```php
<?php
declare(strict_types=1);

use UmreApi\Auth\Ctx;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;                              // Firebase modunda hiçbir şey kaydetme
    }
    $s->register('trips.repo', static fn(Services $s) => new \UmreApi\Modules\Trips\TripRepo($s->db()));
    $s->rtChannel('hatim', static fn(Ctx $c, string $id): bool => /* bu kişi hatim:<id> kanalını dinleyebilir mi */ true);
};
```

- `register('<modul>.<servis>', factory)`: tembel, tek örnek; `get('<modul>.<servis>')`, `has(...)`. Ad küçük harf + nokta,
  tekrar kayıt `LogicException`.
- `rtChannel('<önek>', fn(Ctx, id): bool)`: önek `[a-z_]{1,30}`, kimlik `[A-Za-z0-9_.-]{1,128}`. Hazır önekler
  (`Realtime/boot.php`): `user:<uid>`, `agency:<id>`, `trip:<id>`. Aynı önek iki kez kaydedilemez; yeni önek
  modül adıyla başlasın (`hatim`, `esnaf`, `msg`).

## 2. routes.php: uçlar

```php
<?php
declare(strict_types=1);

use UmreApi\Auth\Policy;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $r->get('/v1/trips/{id}', static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);              // 401/403; Ctx döner
        Policy::require($s->policy()->tripOf($c, $p['id']) || $c->isGlobal());
        return Json::ok(['trip' => $s->get('trips.repo')->dto($p['id'])]);
    });
    $r->post('/v1/trips', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['name', 'city', 'starts_at']); // bilinmeyen alan -> 400
        // ...
        return Json::ok(['id' => $id], 201);
    });
};
```

- Desen `{param}`; `get/post/put/patch/delete(pattern, handler, opts)`. `opts.body`: `'json'` (varsayılan), `'form'`, `'any'`.
- Yollar `/v1/<kaynak>`; yönetim uçları `/v1/admin/<kaynak>`. Aynı yol+metot iki modülde tanımlanırsa açılışta hata.
- Hata: `throw new ApiException(status, 'kod', 'Türkçe mesaj', [ek alanlar])`. Kodlar `snake_case`
  (`invalid_request`, `not_found`, `forbidden`, `conflict`). Uca özel hız sınırı: `$s->throttle('anahtar:'.$c->uid, limit, pencereSn)`.
- Hassas işlem (şifre, rol, silme) için yakın zamanlı giriş: `authenticate($q, maxAuthAge: 900)` (403 `reauth_required`).
- Yanıt alanları `snake_case`; zaman `Db::iso($row['x'])` (ISO-8601 Z). İstemci sözleşmesini `API_SOZLESME.md`'ye
  kendi bölümünüz olarak ekleyin.

## 3. Ctx ve Policy (yetki)

`Ctx`: `uid`, `role` (`super_admin|yonetici|acente_admin|rehber|misafir|esnaf|destek|muhasebe`), `agency`, `kind`, `amr`,
`shop`, `isRoot`, `user` (satır). Yardımcılar: `is(...roller)`, `isSuper()`, `isGlobal()` (super_admin/yonetici),
`isAgencyAdmin()`, `isAdmin()`, `isHq()`, `isStaff()`, `hasAgency()`, `isSocial()`, `name()`, `actor()`.

`Policy` (statik): `require(bool)`, `requireRole($c, ...)`, `forbidden()`, `sameAgency($c, $ag)` (global her acente),
`myAgency($c, $ag)` (yalnız kendi). Örnek: `$s->policy()`: `tripOf($c, $tripId)`, `managedTrips($c)`,
`rehberSeesUser($c, $userRow)`, `rehberTripDoc($c, $doc)`, `paid($c, $paketler, $now)`.

Kurallar `firestore.rules`'taki karşılığıyla **aynı** olmalı. Her kural için rol×işlem testi yazın (izinli rol 2xx,
diğerleri 403/404). Başka acentenin kaydı için 404 tercih edin (varlık sızdırmayın). Modüle özel karar fonksiyonlarını
modül sınıfında tutun (`Modules/<Ad>/<Ad>Policy.php`); ortak `Policy.php`'ye ekleme gerekiyorsa ana oturuma bildirin.

## 4. Veritabanı ve işlemler

`$db = $s->db()` (DB yoksa 503). `one/all/value` okuma, `exec` yazma (etkilenen satır), `run` deyim.
Parametreler `?` ile; `bool/int/null` doğru bağlanır, dizi JSON'a çevrilir (jsonb sütunu için). PG dizi sütunu için
`MeService::textArray($ids)` ya da `= ANY(?::text[])`.

```php
$id = $db->tx(function (Db $d) use ($c, $b) {
    $row = $d->one('SELECT * FROM trips WHERE id = ? FOR UPDATE', [$b['id']]);
    // ... yazmalar
    RtEvents::publish($d, 'trip:' . $b['id'], 'trip_updated', $b['id']);
    return $b['id'];
});
```

- Birden çok yazma ya da oku-sonra-yaz her zaman `tx()` içinde. `tx` iç içe çağrılabilir (SAVEPOINT); 40001/40P01
  (serileştirme/kilitlenme) hatalarında fonksiyon baştan **yeniden çalıştırılır**: fonksiyon içinde dış yan etki
  (HTTP, e-posta, dosya) yapmayın, sonradan yapın ya da kuyruğa yazın.
- Tekil çakışma: `Db::isUniqueViolation($e)` → 409 `conflict`.
- Kimlik üretimi: `\UmreApi\Auth\RefreshTokens::newId()` (uuid v4) ya da tablonun varsayılanı.
- Uzun iş/temizlik: dakikalık cron'a güvenmeyin. İstek sırasında küçük partiyle tetiklenebilen bir fonksiyon yazın;
  genel temizlik `Maintenance.php`'de (ortak dosya, ekleme gerekiyorsa bildirin).

## 5. Gerçek zaman: RtEvents::publish

`RtEvents::publish(Db $d, 'kanal:id', 'tur', ?refId, payload = []): int seq`. **Aynı işlem içinde** çağırın (veri yazılmadan
olay görünmesin). Olay yalnız "şu değişti" bildirir; istemci `/v1/rt/poll` ile alır ve ilgili GET ucunu yeniden çağırır.
Payload'a kişisel veri koymayın (kanal yetkisi kaba taneli). `tur` adları `<kaynak>_<fiil>`: `trip_updated`, `room_assigned`.
7 günden eski olaylar silinir.

## 6. Denetim (audit)

Yönetim işlemleri (kişi/rol/şifre/silme/para) denetlenir:

```php
$audit = $s->audit();
$uid = RefreshTokens::newId();                       // hedef kimliğini ÖNCE üret: target_id sonradan değiştirilemez (tetikleyici)
$aid = $audit->start($c->actor(), 'user_create', 'user', $uid, $ad, ['type' => $tip]);
try {
    $db->tx(fn(Db $d) => /* ... */ null);
    $audit->finish($aid, ['status' => 'ok']);
} catch (\Throwable $e) {
    $audit->finish($aid, ['status' => 'failed', 'details' => ['error' => $e->getMessage()]]);
    throw $e;
}
```

Tek adımlı işlem: `$audit->record($c->actor(), 'action', 'type', $id, $details)`. Durumlar yalnız `started|ok|failed`.
Denetim satırına şifre/PIN/TC/telefon yazmayın.

## 7. Göç numaraları

| Paket | Aralık |
|---|---|
| Çekirdek (P0) | 001–009 |
| P1 acente çekirdeği | 010–019 |
| P2 duyuru/içerik | 020–029 |
| P3 esnaf/finans | 030–039 |
| P4 hatim/mesaj/arkadaş | 040–049 |
| P5 konum/SOS/aile takibi/telsiz | 050–059 |
| (`059_gecis_ek`: P8 boşluk tabloları; `src/Modules/Ek`) | 059 |

Dosya `sql/0NN_<kisa_ad>.sql` (küçük harf, `_`). `Migrator` ada göre sıralar, uygulanmamış olanları **sırayla** uygular,
boşluk olabilir (ör. 020, 010'dan önce eklenebilir). Dosyada `BEGIN` yoksa tek işlemle sarılır. Uygulanmış göçü
değiştirmeyin, yeni dosya ekleyin. `001_sema.sql` tabloları zaten içerir: önce oraya bakın, yalnız eksik sütun/indeks/tablo ekleyin.
Uygulama: `php bin/migrate.php` (yerel: `bin\yerel.ps1 testdb` / `api` öncesi).

## 8. Test

`tests/modules/<paket>_<ad>_test.php`, sözleşme `tests/modules/README.md`. Çalıştırma:
`powershell -File bin\yerel.ps1 test` (PG'li tüm testler) ve DSN'siz `php tests/run.php` (PG'siz testler). İkisi de
geçmeden iş bitmiş sayılmaz. Asgari: her uç için mutlu yol, rol×işlem yetki matrisi, başka acente erişimi,
doğrulama hataları, yarışa açık yerlerde `parallel()` testi.

## 9. Kontrol listesi

- [ ] Yalnız kendi `src/Modules/<Ad>/`, `sql/0NN_*`, `tests/modules/*` dosyaları değişti.
- [ ] `pgMode()` değilse kayıt yok.
- [ ] Her uçta `authenticate` + Policy kontrolü; `Json::only` ile alan beyaz listesi.
- [ ] Yazmalar `tx()` içinde; `RtEvents::publish` aynı işlemde.
- [ ] Yönetim işlemleri denetimli; hedef kimliği önceden üretildi.
- [ ] `API_SOZLESME.md`'de kendi bölümü.
- [ ] Her iki test modu geçiyor.
