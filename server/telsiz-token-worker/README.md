# Telsiz token sunucusu (Cloudflare Worker)

Mağaza sürümünde LiveKit gizli anahtarı uygulamaya **girmez**. Uygulama telsize bağlanmadan
önce bu sunucudan kısa ömürlü bir token alır (`TELSIZ_TOKEN_ENDPOINT`).

- Kimlik: Firebase ID token (Google'ın açık anahtarlarıyla doğrulanır).
- Rol ve acente: `users/{uid}`, kullanıcının **kendi** token'ıyla Firestore'dan okunur.
  Hizmet hesabı anahtarı gerekmez.
- Yetki (`src/yetki.js`, `firestore.rules` ile aynı mantık):
  - Süper admin / genel yönetici: her oda, yayıncı.
  - Acente admini: kendi acentesinin odası, yayıncı.
  - Misafir: kendi acentesinin **canlı** yayını, dinleyici. Rehber söz verdiyse
    (`telsiz/{id}.speaker_uid == uid`) yalnız mikrofon yayınlayabilir. Uygulama söz gelince
    yeni token almak için yeniden bağlanır.
  - Acente kimliği oda adının önekiyle değil, `telsiz/{id}.agency_id` alanıyla birebir karşılaştırılır.
- Ücretsiz Cloudflare planı yeterli (günde 100.000 istek).

## Kurulum (bir kez)

```powershell
cd C:\dev\umrerehberim\server\telsiz-token-worker
npm install
npx wrangler login                      # tarayıcıda Cloudflare hesabına izin ver
npx wrangler secret put LIVEKIT_API_KEY      # LiveKit Cloud → Settings → Keys
npx wrangler secret put LIVEKIT_API_SECRET
npx wrangler deploy
```

`deploy` çıktısındaki adresin sonuna `/token` eklenir ve `magaza.env.json` içine yazılır:

```json
{ "LIVEKIT_URL": "wss://umrerehberim-4y16m8km.livekit.cloud",
  "TELSIZ_TOKEN_ENDPOINT": "https://umre-telsiz-token.<hesap>.workers.dev/token" }
```

Mağaza için LiveKit'te **yeni** bir API anahtarı açılması önerilir. Test APK'larında
(`telsiz.env.json`) kullanılan anahtar telefonlara dağıtıldı, mağaza anahtarı ondan ayrı olmalı.
Test APK'ları dağıtımdan çekilince eski anahtar LiveKit'ten silinir.

## Test

```powershell
npm test      # yetki kuralları (10 test)
```
