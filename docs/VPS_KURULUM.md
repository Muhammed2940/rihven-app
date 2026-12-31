# Rıhven API ve site: VPS kurulumu (AlmaLinux 9.8, Plesk'siz)

**Karar (31 Aralık 2026):** Firebase Spark planında RTDB en çok 100 eşzamanlı bağlantıya izin verir.
Bu sınır yüzünden ilk adımda **konum** kendi VPS'imizdeki PHP API + PostgreSQL'e taşınıyor. Blaze plana
geçilmiyor. Diğer özellikler aynı altyapıyla adım adım taşınır: `BACKEND_API_FEATURES`
(`docs/POSTGRES_GECIS.md`, `docs/KESME_PROVASI.md`). Site de aynı sunucudadır (`docs/ALAN_ADI_KURULUM.md`).

Sunucu:
- **İşletim sistemi:** AlmaLinux 9.8.
- **Erişim:** SSH, port 4383, yalnız anahtarla.
- **Yazılımlar:** nginx, php-fpm 8.3 (Remi, `pm = ondemand`, kullanıcı `nginx`), PostgreSQL 16.
- **Koruma ve bakım:** firewalld, fail2ban, dnf-automatic, certbot.
- **Adresler:** `https://api.rihven.com` (önek yok, uçlar `/v1/...`), `https://www.rihven.com` (site).

> Komutlar VPS'te SSH ile çalışır (`ssh -p 4383 <kullanıcı>@<IP>`). Şifre, anahtar ve `config.php`
> içeriği bu belgeye, git'e ya da sohbete yazılmaz.

---

## 1. Güvenlik

- SSH: port **4383**, `PasswordAuthentication no`, giriş yalnız anahtarla. Port değişikliğinde
  SELinux etiketi de gerekir (`semanage port -a -t ssh_port_t -p tcp 4383`). Açık oturumu
  kapatmadan ikinci bir pencereden girişi deneyin.
- firewalld yalnız `http`, `https` ve `4383/tcp` açar:

```bash
sudo firewall-cmd --permanent --add-service=http --add-service=https --add-port=4383/tcp
sudo firewall-cmd --reload && sudo firewall-cmd --list-all
```

- `fail2ban` (sshd jail'i 4383 portuna ayarlı) ve güvenlik güncellemeleri için `dnf-automatic` açık:

```bash
sudo systemctl enable --now fail2ban dnf-automatic.timer
sudo timedatectl set-timezone Europe/Istanbul
```

## 2. Yazılımlar

```bash
sudo dnf -y install epel-release https://rpms.remirepo.net/enterprise/remi-release-9.rpm
sudo dnf module reset php && sudo dnf -y module enable php:remi-8.3
sudo dnf module reset postgresql && sudo dnf -y module enable postgresql:16
sudo dnf -y install nginx postgresql-server postgresql-contrib \
  php-fpm php-cli php-pgsql php-mbstring php-xml php-intl php-bcmath php-sodium \
  certbot python3-certbot-nginx fail2ban dnf-automatic unzip
php -m | grep -E 'pdo_pgsql|openssl|sodium|mbstring|curl'   # beşi de görünmeli
```

`/etc/php-fpm.d/www.conf`: `user = nginx`, `group = nginx`, `pm = ondemand`.

```bash
sudo systemctl enable --now php-fpm nginx
```

## 3. PostgreSQL 16

```bash
sudo postgresql-setup --initdb && sudo systemctl enable --now postgresql
sudo -u postgres psql -c "CREATE ROLE umre LOGIN PASSWORD '<güçlü-şifre>';"
sudo -u postgres psql -c "CREATE DATABASE umre OWNER umre ENCODING 'UTF8';"
```

PostgreSQL yalnız yerelden dinler (`listen_addresses` değiştirilmez). Uygulama `127.0.0.1` üzerinden
şifreyle bağlandığı için `pg_hba.conf` içindeki yerel `host` satırları `scram-sha-256` olmalı.

## 4. Uygulamanın yüklenmesi

Kendi bilgisayarınızda paketi hazırlayın:

```powershell
cd C:\dev\umrerehberim\server\umre-api
.\paketle.ps1          # dist\umre-api.zip; gizli dosyalar pakete girmez
```

VPS'e gönderin ve açın:

```bash
scp -P 4383 dist/umre-api.zip <kullanıcı>@<IP>:/tmp/     # kendi bilgisayarınızdan
sudo mkdir -p /var/www/umre-api && sudo unzip -o /tmp/umre-api.zip -d /var/www/umre-api
sudo chown -R nginx:nginx /var/www/umre-api
sudo chmod 700 /var/www/umre-api/private
sudo restorecon -R /var/www/umre-api
```

`config.php` ve servis hesabı yerleştirilir:
- `private/config.php`: `config.example.php` kopyalanıp şunlar doldurulur: `db_dsn` (`pgsql:host=127.0.0.1;dbname=umre`), `db_user`, `db_pass`, `pepper`, `jwt_keys` (`php bin/jwt_keygen.php`), `push.fcm_project`, `root_uid`.
- `private/service-account.json`: Firebase hizmet hesabı.

```bash
cd /var/www/umre-api && sudo -u nginx php bin/migrate.php --status && sudo -u nginx php bin/migrate.php
```

SELinux açıksa php-fpm'in dışarıya bağlanması (FCM) için `sudo setsebool -P httpd_can_network_connect on`.

## 5. Nginx

`/etc/nginx/conf.d/umre-api.conf` (belge kökü yalnız `public`):

```nginx
server {
    listen 80;
    server_name api.rihven.com;
    root /var/www/umre-api/public;          # YALNIZ public internete açık
    index index.php;
    client_max_body_size 12m;

    location / { try_files $uri /index.php?$query_string; }
    location ~ \.php$ {
        try_files $uri =404;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        fastcgi_pass unix:/run/php-fpm/www.sock;
        fastcgi_read_timeout 70s;            # Realtime uzun yoklama için
    }
    location ~ /\. { deny all; }
}
```

```bash
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d api.rihven.com --redirect      # Let's Encrypt; yenileme otomatik
systemctl list-timers | grep certbot                   # yoksa: sudo systemctl enable --now certbot-renew.timer
curl -s https://api.rihven.com/v1/health               # {"ok":true}
```

## 6. Zamanlanmış görevler

`/etc/cron.d/umre-api` (altıncı alan çalıştıran kullanıcıdır; `%` işareti `\%` yazılır):

```cron
* * * * *  nginx    php /var/www/umre-api/bin/push_gonder.php --loop 55 >/dev/null 2>&1
7 * * * *  nginx    php /var/www/umre-api/bin/cleanup.php >/dev/null 2>&1
30 3 * * * postgres pg_dump -Fc umre > /var/lib/pgsql/yedek/umre_$(date +\%F).dump && find /var/lib/pgsql/yedek -name '*.dump' -mtime +14 -delete
```

## 7. Yedekleme

Her gece 03:30'da `pg_dump`, `/var/lib/pgsql/yedek` içine yazar; 14 günden eskisi silinir (§6). Klasör:

```bash
sudo install -d -o postgres -g postgres -m 700 /var/lib/pgsql/yedek
```

Yedekleri haftada bir VPS dışına alın: sağlayıcının anlık görüntü (snapshot) özelliği ya da şifreli bir arşiv.
Yedek kişisel veri içerir.

## 8. Konumun taşınması (ilk adım)

1. **Veri:** konum yetkisi için kullanıcı, acente, sefer ve rehber atamaları PostgreSQL'de olmalı. `docs/KESME_PROVASI.md` §1'deki prova ve içe aktarma (`fs_export`, `pg_import`, `pg_verify`) yapılır.
2. **Uygulama derlemesi:** env dosyasına `"API_BASE": "https://api.rihven.com"` ve `"BACKEND_API_FEATURES": "location"` eklenir. Giriş ve diğer özellikler Firebase'de kalır; API Firebase kimlik jetonunu doğrular (`IdTokenVerifier`).
3. **Test:** acenteli misafir ve rehberle konum yazma ve haritayı deneyin. Arka plan gönderimi kullanıcı başına 10 sn sınırına takılmamalı.
4. **Dağıtım:** yeni APK dağıtılır. Eski APK'lar RTDB'ye yazmaya devam eder; geçiş döneminde rehber haritası iki kaynağı da okumalı (bkz. `POSTGRES_GECIS.md`, konum satırı). Bu, geçiş öncesinde kodda kontrol edilecek.
5. Bu adımdan sonra sırayla diğer özellikler taşınır. SOS ve duyuru push'u API'de zaten var; Worker'a gerek kalmaz.

## 9. KVKK notu

Uygulama ve site metinleri "veriler Türkiye'deki sunucularda saklanır" diyor; karar bu metnin korunması
(31 Aralık 2026). Bunun doğru olması için:
- **VPS:** fiziksel olarak Türkiye'de (İstanbul) olmalı. Sağlayıcının veri merkezi konumu sözleşmede yazmalı.
- **Kişisel veriler:** tamamı taşınmalı. Yalnız konumun taşınması yetmez; kullanıcılar, seferler, otel ve oda, duyurular, mesajlar ve Auth da taşınır. Tam kesme `docs/KESME_PROVASI.md` ile yapılır. Kesmeden sonra Firebase'deki kişisel veri silinir.
- **Kalan yurt dışı hizmetler** metinde ayrıca anılmalı:
  - FCM: bildirim jetonu ve bildirim içeriği.
  - Crashlytics: hata kaydı.
  - Google ile giriş.
- **Yedekler:** Türkiye'de tutulmalı, ya da yurt dışına aktarım açıkça belirtilmeli.
