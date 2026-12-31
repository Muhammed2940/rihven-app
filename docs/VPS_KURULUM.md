# Rıhven API: VPS kurulumu (Ubuntu 24.04, Plesk'siz)

**Karar (31 Aralık 2026):** Firebase Spark planında RTDB en çok 100 eşzamanlı bağlantıya izin verir.
Bu sınır yüzünden ilk adımda **konum** kendi VPS'imizdeki PHP API + PostgreSQL'e taşınıyor. Blaze plana
geçilmiyor. Diğer özellikler aynı altyapıyla adım adım taşınır: `BACKEND_API_FEATURES`
(`docs/POSTGRES_GECIS.md`, `docs/KESME_PROVASI.md`).

VPS'te Plesk varsa bu belge yerine `server/umre-api/PLESK_KURULUM.md` izlenir.

Gerekenler:
- **VPS:** önerilen en az 2 vCPU, 4 GB RAM, 40 GB SSD; Ubuntu 24.04 LTS.
- **Erişim:** root ya da sudo yetkili bir kullanıcı.
- **Alan adı:** `api.rihven.com` (A kaydı VPS'in IP adresine).

> Komutlar VPS'te SSH ile çalışır. Şifre, anahtar ve `config.php` içeriği bu belgeye, git'e ya da sohbete yazılmaz.

---

## 1. İlk güvenlik (10 dk)

```bash
adduser rihven && usermod -aG sudo rihven         # root yerine bu kullanıcıyla çalışın
# Kendi bilgisayarınızdan: ssh-copy-id rihven@<IP>  (SSH anahtarıyla giriş)
sudo sed -i 's/^#\?PasswordAuthentication .*/PasswordAuthentication no/; s/^#\?PermitRootLogin .*/PermitRootLogin no/' /etc/ssh/sshd_config
sudo systemctl restart ssh
sudo ufw allow OpenSSH && sudo ufw allow 80,443/tcp && sudo ufw enable
sudo apt update && sudo apt -y upgrade && sudo apt -y install unattended-upgrades fail2ban
sudo timedatectl set-timezone Europe/Istanbul
```

## 2. Yazılımlar

```bash
sudo apt -y install nginx postgresql postgresql-contrib \
  php8.3-fpm php8.3-pgsql php8.3-curl php8.3-mbstring php8.3-xml php8.3-intl php8.3-bcmath \
  certbot python3-certbot-nginx unzip
php -m | grep -E 'pdo_pgsql|openssl|sodium|mbstring|curl'   # beşi de görünmeli
```

## 3. PostgreSQL

```bash
sudo -u postgres psql -c "CREATE ROLE umre LOGIN PASSWORD '<güçlü-şifre>';"
sudo -u postgres psql -c "CREATE DATABASE umre OWNER umre ENCODING 'UTF8';"
```

PostgreSQL yalnız yerelden dinlesin; varsayılan ayar budur, `listen_addresses` değiştirilmez.

## 4. Uygulamanın yüklenmesi

Kendi bilgisayarınızda paketi hazırlayın:

```powershell
cd C:\dev\umrerehberim\server\umre-api
.\paketle.ps1          # dist\umre-api.zip; gizli dosyalar pakete girmez
```

VPS'e gönderin ve açın:

```bash
scp dist/umre-api.zip rihven@<IP>:/tmp/          # kendi bilgisayarınızdan
sudo mkdir -p /var/www/umre-api && sudo unzip -o /tmp/umre-api.zip -d /var/www/umre-api
sudo chown -R www-data:www-data /var/www/umre-api
sudo chmod 750 /var/www/umre-api/private
```

`config.php` ve servis hesabı yerleştirilir:
- `private/config.php`: `config.example.php` kopyalanıp şunlar doldurulur: `db_dsn` (`pgsql:host=127.0.0.1;dbname=umre`), `db_user`, `db_pass`, `pepper`, `jwt_keys` (`php bin/jwt_keygen.php`), `push.fcm_project`, `root_uid` (`dulhBAG4clY2PY2x41kfXclAJij2`).
- `private/service-account.json`: Firebase hizmet hesabı.

```bash
cd /var/www/umre-api && sudo -u www-data php bin/migrate.php --status && sudo -u www-data php bin/migrate.php
```

## 5. Nginx

`/etc/nginx/sites-available/umre-api`:

```nginx
server {
    listen 80;
    server_name api.rihven.com;
    root /var/www/umre-api/public;          # YALNIZ public internete açık
    index index.php;
    client_max_body_size 12m;

    location / { try_files $uri /index.php?$query_string; }
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php8.3-fpm.sock;
        fastcgi_read_timeout 70s;            # Realtime uzun yoklama için
    }
    location ~ /\. { deny all; }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/umre-api /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d api.rihven.com --redirect      # Let's Encrypt; yenileme otomatik
curl -s https://api.rihven.com/v1/health               # {"ok":true}
```

## 6. Zamanlanmış görevler

`sudo crontab -u www-data -e`:

```cron
* * * * * php /var/www/umre-api/bin/push_gonder.php --loop 55 >/dev/null 2>&1
7 * * * * php /var/www/umre-api/bin/cleanup.php >/dev/null 2>&1
```

## 7. Yedekleme

```bash
sudo mkdir -p /var/backups/umre && sudo chown postgres /var/backups/umre
# postgres kullanıcısının crontab'ı (sudo crontab -u postgres -e):
# 30 3 * * * pg_dump -Fc umre > /var/backups/umre/umre_$(date +\%F).dump && find /var/backups/umre -mtime +14 -delete
```

Yedekleri haftada bir VPS dışına alın: sağlayıcının anlık görüntü (snapshot) özelliği ya da şifreli bir arşiv.
Yedek kişisel veri içerir.

## 8. Konumun taşınması (ilk adım)

1. **Veri:** konum yetkisi için kullanıcı, acente, sefer ve rehber atamaları PostgreSQL'de olmalı. `docs/KESME_PROVASI.md` §1'deki prova ve içe aktarma (`fs_export`, `pg_import`, `pg_verify`) yapılır.
2. **Uygulama derlemesi:** env dosyasına `"API_BASE": "https://api.rihven.com"` ve `"BACKEND_API_FEATURES": "location"` eklenir. Giriş ve diğer özellikler Firebase'de kalır; API Firebase kimlik jetonunu doğrular (`IdTokenVerifier`).
3. **Test:** acenteli misafir ve rehberle konum yazma ve haritayı deneyin. Arka plan gönderimi kullanıcı başına 10 sn sınırına takılmamalı.
4. **Dağıtım:** yeni APK dağıtılır. Eski APK'lar RTDB'ye yazmaya devam eder; geçiş döneminde rehber haritası iki kaynağı da okumalı (bkz. `POSTGRES_GECIS.md`, konum satırı). Bu, geçiş öncesinde kodda kontrol edilecek.
5. Bu adımdan sonra sırayla diğer özellikler taşınır. SOS ve duyuru push'u API'de zaten var; Worker'a gerek kalmaz.

## 9. Kullanıcıdan istenenler

- VPS sağlayıcısı, IP adresi, işletim sistemi; Plesk kurulu mu?
- SSH erişim yöntemi. Şifreyi sohbete yazmayın; komutları kendiniz çalıştırın ya da `!` ile bu oturumda çalıştırın.
- `rihven.com` DNS paneli: `api` A kaydı.

## 10. KVKK notu

Uygulama ve site metinleri "veriler Türkiye'deki sunucularda saklanır" diyor; karar bu metnin korunması
(31 Aralık 2026). Bunun doğru olması için:
- **VPS:** fiziksel olarak Türkiye'de (İstanbul) olmalı. Sağlayıcının veri merkezi konumu sözleşmede yazmalı.
- **Kişisel veriler:** tamamı taşınmalı. Yalnız konumun taşınması yetmez; kullanıcılar, seferler, otel ve oda, duyurular, mesajlar ve Auth da taşınır. Tam kesme `docs/KESME_PROVASI.md` ile yapılır. Kesmeden sonra Firebase'deki kişisel veri silinir.
- **Kalan yurt dışı hizmetler** metinde ayrıca anılmalı:
  - FCM: bildirim jetonu ve bildirim içeriği.
  - Crashlytics: hata kaydı.
  - Google ile giriş.
- **Yedekler:** Türkiye'de tutulmalı, ya da yurt dışına aktarım açıkça belirtilmeli.
