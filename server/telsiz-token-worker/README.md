# Umre Rehberim sunucusu (Cloudflare Worker)

Sekiz iş yapar. Ücretsiz Cloudflare planı yeterli (günde 100.000 istek).

1. **`POST /token`**: telsiz (LiveKit) erişim token'ı. Mağaza sürümünde LiveKit gizli anahtarı
   uygulamaya **girmez**.
2. **`POST /purchase`**: App Store / Google Play satın alma doğrulaması. Doğrulanınca
   `entitlements/{uid}` (paket hakkı) yazılır. Umre/Aile hakkını yalnız bu uç yazabilir
   (Firestore kuralları istemciye kapalı).
3. **`POST /push/genel`**: süper adminin yazdığı genel bildirimi (`genel_bildirimler/{id}`) FCM ile
   `genel` konusuna gönderir; uygulaması kapalı olanlara da ulaşır. Bütün uygulamalar (Google/Apple/TC
   girişi ya da girişsiz) açılışta bu konuya abone olur. Metin istekten alınmaz, belgeden okunur;
   belgeyi aynı süper admin en fazla 15 dk önce yazmış olmalı (`src/push.js`). Gizli: `FIREBASE_SA_JSON`.
4. **`POST /push/sos`**: açılan SOS uyarısını (`sos_alerts/{id}`) FCM ile `sos_<acente>` konusuna
   gönderir; rehberin / acente yöneticisinin uygulaması kapalıyken de ulaşır. Belge çağıranın kendi
   token'ıyla okunur; çağıran sahibi ya da taşıyan personel olmalı, uyarı açık ve en fazla 15 dk
   önce açılmış olmalı. Bildirim metninde kişi adı yoktur (`src/sos_push.js`). Gizli: `FIREBASE_SA_JSON`.

5. **`POST /push/duyuru`** `{id}`: acente duyurusunu (`notifications/{id}`) `agency_<id>` ya da
   `trip_<id>` konusuna gönderir. Yalnız belgeyi yazan (`created_by`), en fazla 15 dk içinde ve
   kurallardaki create yetkisiyle (rehber: yalnız atandığı sefer). Kişiye özel duyuru konuya gitmez,
   yalnız o kişinin `fcm_token`'ına (`src/duyuru_push.js`). Gizli: `FIREBASE_SA_JSON`.
6. **`POST /account/delete`** `{uid, from}`: Auth hesabını, `users/{uid}`'i ve bağlı Firestore / RTDB
   verilerini siler; yasal saklama gereken kayıtlar (işlem, puan, kupon, satın alma, denetim)
   anonimleşir. Süper admin herkesi (kök hariç); genel yönetici hacı/rehber/acente admini; acente
   admini kendi acentesinin hacı/rehberini; bireysel hesabı yalnız süper admin ya da sahibi.
   `{done:false, next}` dönerse aynı istek `from: next` ile yinelenir (`src/account_delete.js`).
   Gizli: `FIREBASE_SA_JSON` (hizmet hesabı Firestore, Authentication ve Realtime Database
   yöneticisi olmalı; konsoldan indirilen varsayılan `firebase-adminsdk` anahtarı yeterlidir).

7. **`GET /veri`** (kimlik doğrulamasız): Mekke/Medine hava durumu (MET Norway, CC BY 4.0) ve USD
   tabanlı kur (ExchangeRate-API, yedek fawazahmed0; atıf uygulamada). Cron Trigger (`*/30`) KV
   `VERI`'ye çalışma başına en çok bir kez yazar (günde ≤48). `Cache-Control: max-age=900`; ilk cron
   çalışana dek 503 (`src/veri.js`). Ücretsiz planda cron CPU sınırı 10 ms: deploy sonrası
   `npx wrangler tail` ile "exceeded CPU" olmadığı kontrol edilmeli.
8. **`POST /ceviri`** `{q, source, target}` → `{ceviri}`: Workers AI `@cf/meta/m2m100-1.2b`. Firebase
   ID token zorunlu (anonim oturum kabul edilmez), `q` ≤3000, diller tr/en/ar. `⟦Tn⟧` bozulursa 422,
   kota/hız sınırı 429. Metin loglanmaz. Hız sınırı kullanıcı başına 20/dk, bellek içi (isolate
   başına, en iyi çaba); kesin tavan Workers AI günlük ücretsiz kotasıdır (`src/ceviri.js`).

## Telsiz (`/token`, `src/yetki.js`, `firestore.rules` ile aynı mantık)
- Kimlik: Firebase ID token (Google'ın açık anahtarlarıyla doğrulanır).
- Rol ve acente: `users/{uid}`, kullanıcının **kendi** token'ıyla Firestore'dan okunur.
- Süper admin / genel yönetici: her oda, yayıncı. Acente admini: kendi acentesinin odası, yayıncı.
- Rehber: yalnız atandığı seferin odası (`trip_managers/{sefer}_{uid}`), yayıncı. Acente geneli
  (`_all`) oda rehbere kapalı.
- Misafir: kendi acentesinin **canlı** yayını, dinleyici. Rehber söz verdiyse
  (`telsiz/{id}.speaker_uid == uid`) yalnız mikrofon yayınlar. Uygulama söz gelince yeniden bağlanır.
- Google/Apple (bireysel) oturum acentesiz misafirdir, telsize giremez.
- Acente kimliği oda adının önekiyle değil, `telsiz/{id}.agency_id` alanıyla birebir karşılaştırılır.

## Satın alma (`/purchase`, `src/odeme.js`, `src/odeme_kural.js`)
- Yalnız bireysel (Google/Apple) oturum satın alabilir.
- Satın alma **Apple / Google'a sorulur**: iOS'ta App Store Server API, Android'de Play Developer API.
  Uygulamanın gönderdiği veriye güvenilmez.
- Satın alma hesaba bağlıdır: uygulama satın alırken sha256(uid)'den bir işaret gönderir
  (iOS `appAccountToken`, Android `obfuscatedAccountId`), sunucu aynısını karşılaştırır.
- Aynı satın alma ikinci kez kullanılamaz (`purchases/{platform_işlem}`). Hak yazımı atomiktir.
  Erken yenilemede süre üstüne eklenir. Full Umre varken satın alma reddedilir.

## Kurulum (bir kez)

```powershell
cd C:\dev\umrerehberim\server\telsiz-token-worker
npm install
npx wrangler login                          # tarayıcıda Cloudflare hesabına izin ver

# Telsiz
npx wrangler secret put LIVEKIT_API_KEY      # LiveKit Cloud → Settings → Keys (mağaza için YENİ anahtar)
npx wrangler secret put LIVEKIT_API_SECRET

# Satın alma doğrulaması
npx wrangler secret put FIREBASE_SA_JSON     # Firebase → Proje ayarları → Hizmet hesapları → "Yeni özel anahtar" (JSON içeriği)
npx wrangler secret put PLAY_SA_JSON         # Play Console'a bağlı Google Cloud hizmet hesabı JSON'u
npx wrangler secret put ASC_ISSUER_ID        # App Store Connect → Users and Access → Integrations → In-App Purchase
npx wrangler secret put ASC_KEY_ID
npx wrangler secret put ASC_PRIVATE_KEY      # .p8 dosyasının içeriği (BEGIN/END satırları dahil)

# /veri önbelleği: çıkan id wrangler.toml'daki KV_NAMESPACE_ID_BURAYA yerine yazılır
npx wrangler kv namespace create VERI

npx wrangler deploy
```

`deploy` çıktısındaki adres `magaza.env.json`'a yazılır:

```json
{ "LIVEKIT_URL": "wss://umrerehberim-4y16m8km.livekit.cloud",
  "TELSIZ_TOKEN_ENDPOINT": "https://umre-telsiz-token.<hesap>.workers.dev/token",
  "UMRE_WORKER_URL": "https://umre-telsiz-token.<hesap>.workers.dev" }
```

Test APK'larında (`telsiz.env.json`) kullanılan LiveKit anahtarı telefonlara dağıtıldı. Mağaza
anahtarı ondan ayrı olmalı; test APK'ları dağıtımdan çekilince eski anahtar LiveKit'ten silinir.

## Geçiş (Firebase → umre-api, `ARKA_UC`)

`wrangler.toml [vars] ARKA_UC` = `"firebase"` (bugün) | `"api"` (kesmeden sonra). `src/kimlik.js`:

| Uç | `api` kipinde | Sunucudaki karşılığı |
|---|---|---|
| `/token` | 410 `{error:"moved"}` | `POST /v1/telsiz/token` |
| `/purchase` | 410 | `POST /v1/purchases/verify` |
| `/push/genel`, `/push/sos`, `/push/duyuru` | 410 | `POST /v1/genel-bildirimler`, `/v1/sos`, `/v1/notifications` (push_outbox; gönderen `bin/push_gonder.php`) |
| `/account/delete` | 410 | `DELETE /v1/users/{id}` |
| `/ceviri` | çalışır; umre-api erişim jetonu (ES256) `UMRE_API_JWKS` ile doğrulanır, Firebase jetonu reddedilir | — |
| `/veri` | aynen | — |

`UMRE_API_JWKS`: sunucu imza anahtarının **genel** kısmı, JWK kümesi (`{"keys":[{kty,crv,x,y,kid,alg:"ES256"}]}`); gizli değil.
Anahtar döndürmede yeni `kid` eklenir, eskisi 15 dk sonra çıkarılır. `firebase` kipinde de tanımlıysa `/ceviri` iki jetonu
da kabul eder (geçiş dönemi).

Kesme sırası: sunucu uçları + uygulama API kipi yayında → `ARKA_UC = "api"`, `UMRE_API_JWKS` doldur → `npx wrangler deploy`
→ gereksiz gizlileri sil: `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` (sunucu `config.php`'ye taşındı), `FIREBASE_SA_JSON`,
`PLAY_SA_JSON`, `ASC_ISSUER_ID`, `ASC_KEY_ID`, `ASC_PRIVATE_KEY` (`npx wrangler secret delete <AD>`). Kapsam: web deposu
`docs/gecis/WEB_DIGER_KAPSAM.md`.

## Test

```powershell
npm test      # yetki, satın alma, genel bildirim, SOS ve duyuru push, hesap silme, hava/kur, çeviri, geçiş kimliği (taklit servislerle)
```
