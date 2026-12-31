# E-posta: kutular kendi sunucumuzda, giden posta Brevo üzerinden

Karar (31 Aralık 2026, sahip): posta kutuları VPS'te (Bursa); gelen posta doğrudan bu sunucuya, dışarı giden
her posta Brevo SMTP relay üzerinden (VPS IP'sinin itibarı yeni olduğundan spam riskini azaltmak için).
İki alan adı da posta alanıdır: `rihven.com` ve `rıhven.com` (`xn--rhven-n4a.com`).

Betikler: `server/kurulum/04_posta.sh` (kurulum), `posta_kullanici.sh` (kutu/şifre), `posta_brevo.sh` (Brevo).
Şifre ve anahtar bu belgeye, depoya ya da sohbete yazılmaz.

## Bileşenler (sunucu)

| Parça | Görev |
|---|---|
| Postfix 3.5 (`mail.rihven.com`) | 25: gelen posta; 587 (STARTTLS) ve 465 (SSL): girişli gönderim; giden `relayhost [smtp-relay.brevo.com]:587` |
| Dovecot 2.3 | IMAPS 993 (düz 143 kapalı), kutular `/var/vmail/<alan>/<ad>/Maildir`, kullanıcılar `/etc/dovecot/kullanicilar` (SHA512-CRYPT) |
| OpenDKIM | giden postayı kendi anahtarımızla imzalar (seçici `rihven`, 2048 bit, iki alan adı); gelende doğrular |
| unbound | yerel DNS çözümleyici (127.0.0.1); posta sunucusu dış önbelleğe bağlı kalmasın |
| Let's Encrypt | `mail.rihven.com` (webroot `/var/www/certbot`), yenilenince postfix/dovecot yeniden yüklenir |
| firewalld | smtp, smtps, smtp-submission, imaps (+ http, https, 4383/tcp) |
| fail2ban | `postfix` (aggressive: SASL dahil), `dovecot`, `sshd` |
| Yedek | her gece 03:15 `/var/backups/posta/posta-<tarih>.tgz` (kutular + ayarlar), 14 gün. **Sunucu dışı kopya yok** |

Takma adlar (`/etc/postfix/virtual`), hepsi `info@rihven.com` kutusuna: `destek@`, `kvkk@`, `dmarc@`,
`bildirim@`, `postmaster@`, `abuse@` (rihven.com) ve `info@`, `destek@`, `kvkk@`, `postmaster@`, `abuse@`
(rıhven.com). Olmayan adres SMTP aşamasında reddedilir (`virtual_mailbox_maps`), açık relay yok.
Girişli kullanıcı yalnız kendi adresiyle (ve `info@` takma adlarıyla) gönderebilir (`reject_sender_login_mismatch`).

## DNS (Bulutova, ad sunucuları dns1/dns2.ovadns.com)

Değişiklik öncesi yedek: `C:\dev\umrerehberim-gizli\dns-yedek\`.

| Alan | Kayıt | Değer |
|---|---|---|
| rihven.com | A `mail` | 45.195.75.82 |
| her ikisi | MX `@` | 10 mail.rihven.com |
| her ikisi | TXT `@` (tek SPF) | `v=spf1 mx include:spf.brevo.com ~all` |
| her ikisi | TXT `rihven._domainkey` | kendi DKIM anahtarımız (`/etc/opendkim/keys/<alan>/rihven.txt`) |
| her ikisi | TXT `_dmarc` | `v=DMARC1; p=none; rua=mailto:dmarc@rihven.com; adkim=r; aspf=r; fo=1` (izleme) |
| rihven.com | TXT `xn--rhven-n4a.com._report._dmarc` | `v=DMARC1` (rıhven.com raporları rihven.com'a gelebilsin) |
| her ikisi | Brevo doğrulama TXT + DKIM CNAME | **Brevo hesabı açılınca** Brevo panelindeki değerlerle |

DMARC 2-4 hafta raporlar temizse `p=quarantine`, sonra `p=reject`. SPF ileride `-all` yapılabilir.

## Bekleyenler

1. **Brevo hesabı (sahip):** brevo.com ücretsiz hesap; Senders & Domains'te `rihven.com` (ve istenirse
   rıhven.com) doğrulanır, Brevo'nun verdiği TXT/CNAME kayıtları DNS'e girilir; `bildirim@rihven.com` ve
   `info@rihven.com` gönderici olarak eklenir. SMTP & API > SMTP'den Login ve SMTP key alınır, sunucuda:
   `ssh -t -i "$env:USERPROFILE\.ssh\rihven_vps" -p 4383 root@45.195.75.82 "bash /root/posta_brevo.sh"`.
   O zamana dek giden posta kuyrukta bekler (`defer_transports = smtp`), kaybolmaz; iç teslim çalışır.
2. **PTR/rDNS (Bulutova):** 45.195.75.82 → `mail.rihven.com`. Gelen posta için şart değil; doğrudan
   gönderim yapmadığımız sürece etkisi az, ama doğru yapılandırma için istenmeli.
3. **info@ şifresi (sahip):** `bash /root/posta_kullanici.sh info@rihven.com` (şifre gizli sorulur).
4. **Sunucu dışı yedek:** veritabanı ve posta yedekleri yalnız aynı diskte.
5. **KVKK:** giden posta (alıcı adresi, içerik) Brevo (Fransa/AB) üzerinden geçer: yurt dışına aktarım.
   Hukuki değerlendirme ayrı yapılacak (md. 9 standart sözleşme, Kurum bildirimi, aydınlatma metni);
   bu belge bunu çözülmüş saymaz. Bkz. `docs/HUKUKI_INCELEME.md`.

## Uygulama (PHP API) SMTP

`private/config.php` → `smtp`: `mail.rihven.com:587` STARTTLS, kullanıcı `bildirim@rihven.com` (şifre
sunucuda rastgele üretildi, yalnız config.php'de), gönderen `bildirim@rihven.com` / "Rıhven". API posta
sunucumuza bağlanır, OpenDKIM imzalar, Postfix Brevo'ya iletir. Yanıtlar `bildirim@` → `info@` kutusuna düşer.

## Telefonda hesap (Gmail / Outlook uygulaması)

Hesap türü IMAP. Kullanıcı adı tam adres (`info@rihven.com`).
- Gelen: `mail.rihven.com`, port 993, SSL/TLS
- Giden: `mail.rihven.com`, port 587 STARTTLS (ya da 465 SSL/TLS), kimlik doğrulama açık, aynı kullanıcı/şifre

## Testler (31 Aralık 2026, sunucu dış IP'sinden)

Gelen: info@, kvkk@ (rihven.com), info@ ve destek@ (rıhven.com) teslim; olmayan adres 5.1.1 red; yabancı
alıcıya aktarma 5.7.1 red. Gönderim: 587 ve 465 girişli kabul; başka adresle gönderme 5.7.1 red; girişsiz red;
TLS'siz AUTH sunulmuyor. IMAPS: doğru şifre giriş + klasörler (Drafts/Sent/Junk/Trash), yanlış şifre red.
DKIM: `opendkim-testkey` iki alan adı için "key OK"; giden posta `d=rihven.com; s=rihven` imzalı.
API SmtpMailer → info@ teslim (UTF-8 konu, DKIM imzalı). **Dışarıya (Gmail vb.) teslim, Brevo girilmeden test
edilemedi**; Brevo sonrası mail-tester.com ve Gmail "Orijinali göster" (SPF/DKIM/DMARC PASS) ile denenecek.

## Brevo bağlantısı ve dış teslim testi (31 Aralık 2026)

- Brevo hesabı ücretsiz planda (günde 300 ileti). `rihven.com` Brevo'da **Authenticated**: `brevo-code` TXT, `brevo1._domainkey` ve `brevo2._domainkey` CNAME kayıtları eklendi, DMARC kaydımız aynen kabul edildi.
- Brevo göndericileri: `Rıhven <bildirim@rihven.com>`, `Rıhven Destek <info@rihven.com>` (doğrulandı).
- SMTP anahtarı kullanıcı tarafından `/root/posta_brevo.sh` ile girildi; `defer_transports` kaldırıldı.
- OpenDKIM `Mode v` (yalnız doğrulama) yapıldı. Neden: Brevo iletiyi HTML'e çevirip izleme pikseli eklediği için bizim `rihven` imzamız alıcıda `fail` çıkıyordu. Artık giden ileti yalnız Brevo'nun `d=rihven.com s=brevo1` imzasını taşıyor.
- **mail-tester.com sonucu (2. test): 7.1/10.** SPF pass, DKIM pass (brevo1, d=rihven.com, hizalı), DMARC pass.
  - Puan kayıpları bizim alanımızdan değil: Brevo düz metni yalnız-HTML'e çevirip izleme pikseli ekliyor (`HTML_IMAGE_ONLY_12`, `MIME_HTML_ONLY`), Brevo'nun paylaşılan IP'si bir kara listede görünüyor, Return-Path Brevo alanında (`HEADER_FROM_DIFFERENT_DOMAINS`).
  - İyileştirme: uygulama e-postalarını metni bol, düzgün HTML gövdeyle göndermek; ileride Brevo'da "branded subdomain" (ör. `em.rihven.com`) kurmak.
- Brevo → internet → MX `mail.rihven.com` döngüsü test edildi: ileti `info@` kutusuna ulaştı, `dkim=pass`.
- **Gmail testi (31 Aralık 2026): GEÇTİ.** İleti Gelen Kutusu'na düştü; "Orijinali göster" sayfasında SPF, DKIM ve DMARC PASS (kullanıcı doğruladı).
- Henüz yapılmayan: Outlook/Hotmail denemesi, PTR kaydı (Bulutova destek talebi), `info@` şifresi, şablon/puan iyileştirme (ayrı "profesyonel e-posta çalışması").

## Panel gelen kutusu (1 Ocak 2027)

- Panel: `https://www.rihven.com/yonetim/#/gelenkutusu` (yalnız süper admin). Kod: web deposu `site/src/yonetim/gelen-kutusu.ts`.
- API: `server/umre-api/src/Modules/Posta` → `/v1/admin/posta/{kutular,iletiler,ileti,ek,isaretle,tasi,gonder}` (CORS: `panel_origins`).
- Okuma: PHP `php-imap` ile Dovecot'a **ana kullanıcı** girişi (`info@rihven.com*rihven-panel`). Ana kullanıcı `/etc/dovecot/master-users`, yalnız `127.0.0.1`'den (`allow_nets`). `local.conf`'ta `auth_master_user_separator = *` + `master = yes` passdb. Şifre yalnız API `private/config.php` → `posta.master_pass`.
- Gönderme: `127.0.0.1:25` (mynetworks, kimlik doğrulamasız) → Postfix → Brevo. Kopya IMAP ile `Sent`'e; yanıtta `In-Reply-To`/`References` + özgün iletiye `\Answered`.
- Yetki: kendi JWT'miz (süper admin / destek) **ya da** köprü: Firebase ID token, yalnız `root_uid` ve `posta.firebase_uids`. Kesme sonrası köprü kaldırılabilir.
- `posta.kutular = ['info@rihven.com']` (bildirim@ gelenleri zaten info@'ya yönlenir).
- HTML postalar korumalı iframe'de (betik yok); panel CSP'si dış görselleri (izleme pikseli) yüklemez.
- Test (sunucuda, gerçek kutu): listeleme, gönderme, okuma, yanıt başlıkları, dışarıdan gelen iletiyi okuma (dkim=pass) geçti. Panel arayüzü sahte veriyle denendi; gerçek oturumla deneme kullanıcıda.
