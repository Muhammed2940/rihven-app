# Modül testleri (`tests/modules/*_test.php`)

`tests/run.php`, `UMRE_TEST_DSN` tanımlıysa önce `tests/pg_tests.php`'yi (şemayı silip tüm göçleri
uygular, çekirdek testleri koşar), sonra bu klasördeki `*_test.php` dosyalarını **ada göre sıralı** yükler.
DSN yoksa hiçbiri çalışmaz (PG'siz birim testleri `run.php` içinde kalır).

## Sözleşme

```php
<?php
declare(strict_types=1);

namespace UmreApi\Tests;          // zorunlu: pgEnv/pgUser/... yardımcıları bu ad alanında

return static function (): void { // dosya YALNIZ bir fonksiyon döndürür; üst düzeyde iş yapmaz
    test('P1 trips: misafir sefer oluşturamaz', function () {
        $e = pgEnv();               // temiz saat (PG_T0), hız sınırı/kilit tabloları boş, yeni Api
        $ag = pgAgency($e);
        $m = pgUser($e, 'misafir', $ag);
        [, $b] = pgLogin($e, $m['login_id'], $m['secret']);
        [$st] = pgCall($e, 'POST', '/v1/trips', ['name' => 'x'], $b['access_token']);
        same(403, $st);
    });
};
```

- Dosya adı: `<modul>_test.php` (ör. `p1_trips_test.php`, `p3_esnaf_test.php`). Ad çakışmasın diye paket öneki kullanın.
- Fonksiyon adı tanımlamanız gerekirse (`function x()`) modül önekiyle adlandırın (`p3_odemeYap`), aksi halde
  başka modül dosyasıyla "cannot redeclare" hatası olur. Mümkünse closure kullanın.
- Kullanılabilir yardımcılar (`tests/pg_tests.php`): `pgCfg`, `pgEnv(cfg)`, `pgCall(e, method, path, body, token, ip, headers)`
  → `[status, bodyArray, Response]`, `uniq`, `newLoginId`, `newTc`, `pgAgency`, `pgUser(e, type, agency, extra, secret)`,
  `pgLogin`, `parallel` (yarış testleri). Doğrulama: `test`, `ok`, `same` (`run.php`).
- `$e->db` gerçek `Db`; `$e->clock->advance(n)` zamanı ilerletir; `$e->api->services()` servis kabı.
- Veriyi **benzersiz kimliklerle** üretin (`uniq`, `pgAgency`); testler aynı veritabanını paylaşır,
  sırası değişebilir. Global tabloları (`TRUNCATE`) silmeyin.
- Şema değişikliği test dosyasında yapılmaz; göç dosyası ekleyin (`sql/0NN_*.sql`, bkz. `MODUL_REHBERI.md`).

Çalıştırma: `powershell -File bin\yerel.ps1 test` (yerel PG 5433, `umre_test` veritabanı).
