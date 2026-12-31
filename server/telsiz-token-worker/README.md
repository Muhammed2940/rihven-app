# Umre Rehberim sunucusu (Cloudflare Worker)

Dört iş yapar. Ücretsiz Cloudflare planı yeterli (günde 100.000 istek).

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

## Telsiz (`/token`, `src/yetki.js`, `firestore.rules` ile aynı mantık)
- Kimlik: Firebase ID token (Google'ın açık anahtarlarıyla doğrulanır).
- Rol ve acente: `users/{uid}`, kullanıcının **kendi** token'ıyla Firestore'dan okunur.
- Süper admin / genel yönetici: her oda, yayıncı. Acente admini: kendi acentesinin odası, yayıncı.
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

## Test

```powershell
npm test      # yetki (10) + satın alma (20), genel bildirim, SOS push: Apple/Google/Firestore taklit edilerek
```
