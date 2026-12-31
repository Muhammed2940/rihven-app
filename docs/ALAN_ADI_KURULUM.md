# rihven.com alan adı kurulumu

Güncel durum (31 Aralık 2026). Site ve API kendi VPS'imizde; sunucu kurulumu: `docs/VPS_KURULUM.md`.

## 1. Alan adları ve kalıcı adresler

`rihven.com` ve `rıhven.com` (punycode: `xn--rhven-n4a.com`) Bulutova'da kayıtlı.
Ad sunucuları: `dns1.ovadns.com`, `dns2.ovadns.com`.

| Ne | Adres |
|---|---|
| Site (kanonik) | `https://www.rihven.com` |
| API (yol öneki yok, uçlar `/v1/...`) | `https://api.rihven.com` |
| `rihven.com`, `rıhven.com`, `www.rıhven.com` | `https://www.rihven.com` adresine yönlenir |

Otomatik yenilemeyi ve iki adımlı doğrulamayı açın. Süresi dolan alan adı başkasına geçer.

## 2. DNS kayıtları

| Alan adı | Tür | Ad | Değer |
|---|---|---|---|
| rihven.com | A | @ | 45.195.75.82 |
| rihven.com | A | www | 45.195.75.82 |
| rihven.com | A | api | 45.195.75.82 |
| rıhven.com | A | @ | 45.195.75.82 |
| rıhven.com | A | www | 45.195.75.82 |

Joker (`*`) kayıt eklemeyin. Sunucuda IPv6 ayarlanmadan AAAA kaydı eklemeyin.

## 3. Site

Site VPS'te nginx ile sunulur. `rihven.com` ve `xn--rhven-n4a.com` için nginx 301 ile
`https://www.rihven.com` adresine yönlendirir (yol korunur).

Uygulamanın beklediği yollar:

- Yasal metinler: `/yasal/{kvkk,gizlilik,acik-riza,kullanim-kosullari}/` (EN: `/en/...`, AR: `/ar/...`)
- Destek: `/destek/`, hesap silme: `/hesap-silme/`
- Aile Takibi: `/t/#<jeton>`
- Çevrimdışı harita: `/maps/manifest.json` (paketler henüz yayında değil, `tool/offline_map/README.md`)

## 4. SSL

Sertifikalar Let's Encrypt'ten `certbot --nginx` ile alınır ve kendiliğinden yenilenir. Sertifika
yönlendirilen adları da kapsamalı (`rihven.com`, `www.rihven.com`, `xn--rhven-n4a.com`,
`www.xn--rhven-n4a.com`, `api.rihven.com`); yoksa yönlendirmeden önce tarayıcı uyarı verir.
Yenileme denemesi: `sudo certbot renew --dry-run`.

## 5. E-posta: karar bekliyor

Alan adında e-posta sağlayıcısı henüz seçilmedi; MX, SPF, DKIM, DMARC kayıtları sağlayıcı seçilince
eklenir. O zamana dek uygulama ve mağaza formları mevcut Gmail destek adresini gösterir
(`kDestekEposta`, `lib/core/config/site_config.dart`). Deneme iletisi ulaşınca derlemede
`ALAN_EPOSTA=true` verilir. KVKK metninde yazan `info@rihven.com` e-posta kurulana kadar çalışmaz.

## 6. Diğer ayarlar

- **Firebase** (Firebase girişi kullanıldığı sürece): Authentication > Settings > Authorized domains:
  `rihven.com`, `www.rihven.com`. Web API anahtarı yönlendiren (referrer) ile kısıtlıysa ekleyin.
- **Cloudflare Worker** (`server/telsiz-token-worker`): tarayıcıdan çağrılan bir uç izinli köken
  listesi kullanıyorsa `https://www.rihven.com` eklenir.
- **API CORS** (`panel_origins`): web panel `https://www.rihven.com` kökeninden bağlanır.
- **Mağazalar** (Play Console, App Store Connect): web sitesi `https://www.rihven.com/`, gizlilik
  `https://www.rihven.com/yasal/gizlilik/`, destek `https://www.rihven.com/destek/`, hesap silme
  `https://www.rihven.com/hesap-silme/`.

## 7. Uygulama yapılandırması

`lib/core/config/site_config.dart`; varsayılanlar doğru, ek derleme bayrağı gerekmez.

| Anahtar | Varsayılan | Not |
|---|---|---|
| `SITE_URL` | `https://www.rihven.com` | yasal metinler, takip bağlantısı, harita manifesti |
| `ALAN_ADI` | `rihven.com` | e-posta adresleri buradan türer |
| `ALAN_EPOSTA` | `false` | deneme e-postası ulaşınca `true` |

`WEB_ORIGIN` env dosyasında tanımlıysa takip bağlantısında `SITE_URL`'den önce gelir. API adresi env
dosyasındaki `API_BASE` (`https://api.rihven.com`). Süper admin platform ayarlarında eski site ya da
destek adresi kayıtlıysa güncelleyin.
