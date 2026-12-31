# rihven.com alan adı kurulumu

Sıra: satın al, DNS, site, SSL, e-posta, sonra uygulama.
Karar (31 Aralık 2026): alan adı `rihven.com`, Natro ya da Bulutova'dan alınacak.

## 1. Kayıt yeri

- Kayıt yeri: Natro ya da Bulutova (kullanıcı kararı). DNS için ücretsiz Cloudflare önerilir.
- Natro ya da Bulutova'dan alınırsa e-posta yönlendirmesi için ad sunucuları (nameserver)
  Cloudflare'e çevrilir.
- Otomatik yenilemeyi ve iki adımlı doğrulamayı açın. Süresi dolan alan adı başkasına geçer
  (eski `hactapot.xyz` şu an park edilmiş durumda).
- Uygulama, KVKK ve mağaza metinlerinde alan adı `rihven.com` (`lib/core/config/site_config.dart`).

## 2. DNS kayıtları (GitHub Pages)

Site `Muhammed2940/rihven` deposunun `gh-pages` dalından yayınlanıyor. Kaynak:
[GitHub Pages özel alan adı belgesi](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site).

Önce (alan adını başkasının bağlamasını önler): GitHub > Settings > Pages > **Add a domain** > `rihven.com`,
verilen `_github-pages-challenge-Muhammed2940` TXT kaydını ekleyin.

| Tür | Ad | Değer |
|---|---|---|
| A | @ | 185.199.108.153 |
| A | @ | 185.199.109.153 |
| A | @ | 185.199.110.153 |
| A | @ | 185.199.111.153 |
| AAAA | @ | 2606:50c0:8000::153 |
| AAAA | @ | 2606:50c0:8001::153 |
| AAAA | @ | 2606:50c0:8002::153 |
| AAAA | @ | 2606:50c0:8003::153 |
| CNAME | www | muhammed2940.github.io |

Cloudflare kullanılıyorsa bu kayıtlar **DNS only** (gri bulut) olsun; yoksa GitHub sertifika üretemez.
Joker (`*`) kayıt eklemeyin.

## 3. Web deposunda yapılacaklar (`umrerehberim-web`)

Kanonik adres `https://www.rihven.com` (site kodu `www.` ekler). `rihven.com` oraya kendiliğinden yönlenir.

1. `site/src/data/ayarlar.json`: `"ALAN": "rihven.com"` (şu an yer tutucu `"ALAN"`), e-postalar `info@rihven.com`
   (e-posta kurulunca; o zamana dek Gmail adresi).
2. `site/public/CNAME` dosyası, içeriği tek satır: `www.rihven.com`. İş akışı `gh-pages` dalını her yayında
   baştan yazdığı için bu dosya olmazsa özel alan adı silinir.
3. `.github/workflows/site-yayin.yml`: `BASE: /` ve `YAYIN_URL: https://www.rihven.com`
   (`BASE` boş bırakılırsa betik `/rihven` kullanır, o yüzden `/`).
4. Yayınlayın, sonra Settings > Pages > Custom domain: `www.rihven.com`.

Eski `muhammed2940.github.io/rihven/...` bağlantılarını GitHub yeni alana yönlendirir; yine de yayından sonra
bir Aile Takibi bağlantısını (`/t/#...`) deneyin.

## 4. SSL

GitHub Pages sertifikayı kendisi üretir (DNS yayıldıktan sonra, genelde dakikalar; en çok 24 saat), ardından
**Enforce HTTPS** işaretlenir. Site sonradan Cloudflare vekiline (turuncu bulut) alınırsa SSL modu
**Full (strict)** olmalı.

## 5. E-posta (ücretsiz)

**Alma:** Cloudflare > Email > Email Routing. `support@`, `info@` adreslerini `<GMAIL_ADRESI>` kutusuna
yönlendirin. MX ve SPF kayıtlarını Cloudflare ekler:

| Tür | Ad | Değer |
|---|---|---|
| MX | @ | `route1.mx.cloudflare.net`, `route2...`, `route3...` (panelin verdiği öncelikler) |
| TXT (SPF) | @ | `v=spf1 include:_spf.mx.cloudflare.net include:_spf.google.com ~all` |
| TXT (DMARC) | _dmarc | `v=DMARC1; p=none; rua=mailto:info@rihven.com` |

Alan adında **tek** SPF kaydı olur; yeni gönderici eklenince aynı satıra `include:` eklenir.

**Gönderme, seçenek A (en basit):** Gmail > Ayarlar > Hesaplar > "Farklı adresten e-posta gönder" >
`info@rihven.com`, SMTP `smtp.gmail.com:587`, kullanıcı `<GMAIL_ADRESI>`, parola Google **uygulama şifresi**.
Bu yolda DKIM imzası alan adınız adına atılmaz; DMARC `p=none` kalmalı, bazı iletiler spam'e düşebilir.

**Seçenek B (önerilen, teslim oranı iyi):** ücretsiz katmanlı bir SMTP servisi (ör. Brevo, Resend).
Aynı Gmail ekranına onun SMTP bilgileri girilir ve servisin verdiği kayıtlar eklenir:

| Tür | Ad | Değer |
|---|---|---|
| TXT/CNAME (DKIM) | `<SECICI>._domainkey` | `<SERVISIN_VERDIGI_DEGER>` |
| TXT (SPF) | @ | mevcut satıra `include:<SERVIS_SPF>` |

İki hafta sorunsuz gönderimden sonra DMARC `p=quarantine` yapılır.

## 6. Diğer ayarlar

- **Firebase:** Authentication > Settings > Authorized domains: `rihven.com`, `www.rihven.com`
  (web panel girişleri için). Web API anahtarı yönlendiren (referrer) ile kısıtlıysa iki adresi de ekleyin.
- **Cloudflare Worker** (`server/telsiz-token-worker`): tarayıcıdan çağrılan bir uç izinli köken listesi
  kullanıyorsa yeni adresi ekleyin.
- **Çevrimdışı harita:** uygulama `<SITE_URL>/maps/manifest.json` adresini okur. Dosyalar web deposunda
  `site/public/maps/` altına konur (GitHub dosya sınırı 100 MB). Paketler henüz yayında değil.
  Ayrıntı: `tool/offline_map/README.md`; paketleme `--base-url https://www.rihven.com/maps`.
- **Mağazalar** (Play Console ve App Store Connect):
  - Web sitesi: `https://www.rihven.com/`
  - Gizlilik: `https://www.rihven.com/yasal/gizlilik/` (EN: `/en/yasal/gizlilik/`)
  - Destek: `https://www.rihven.com/destek/`, hesap silme: `https://www.rihven.com/hesap-silme/`
    (yayından sonra adresleri tarayıcıda doğrulayın)
  - Destek e-postası: `info@rihven.com` (yalnız deneme iletisi ulaştıktan sonra)

## 7. Uygulamada değişecek yapılandırma

Tek dosya: `lib/core/config/site_config.dart`. Derleme bayrağı (ör. `magaza.env.json`) ya da varsayılan:

| Anahtar | Ne zaman | Değer |
|---|---|---|
| `SITE_URL` | site HTTPS ile açılınca | `https://www.rihven.com` (yasal metinler, takip bağlantısı, harita manifesti) |
| `ALAN_EPOSTA` | deneme e-postası ulaşınca | `true` (teknik destekte `support@` ve `info@` görünür; o zamana dek Gmail) |
| `ALAN_ADI` | yalnız farklı alan adı alınırsa | varsayılan `rihven.com` |

`WEB_ORIGIN` env dosyasında tanımlıysa `SITE_URL`'den önce gelir. Süper admin platform ayarlarındaki destek
e-postaları doluysa uygulama onları gösterir; oradaki değerleri de güncelleyin. KVKK metnindeki
`info@rihven.com` e-posta kurulana kadar çalışmaz (aynı cümlede Gmail adresi de var).

## Sizden gerekenler

1. Alan adının alındığı yer ve hesap (parolayı paylaşmayın).
2. E-postaların yönleneceği Gmail adresi.
3. GitHub Pages'te mi kalınacak (öneri), Cloudflare DNS kullanılacak mı.
4. DNS ve GitHub ayarlarını panelden sizin yapmanız (ya da onayınız).
