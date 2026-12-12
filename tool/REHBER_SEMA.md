# Rehber rolü şeması (12 Aralık 2026)

Tek kaynak bu dosya. Kurallar, uygulama ve web paneli buna uyar.

## Rol
- `users/{uid}.user_type = 'rehber'`, `agency_id` zorunlu (boş olamaz).
- RTDB aynası: `roles/{uid} = { role: 'rehber', agencyId: '<agency_id>' }`.
- Rehber hesabını yalnız kendi acentesinin `acente_admin`'i ya da genel admin (`yonetici`/`super_admin`) açar, düzenler, siler.
- Rehber girişi uygulamadaki gibi: ara modda e-posta/şifre (`id<ID>@umrerehberim.app`), sosyal giriş değil.

## Atama (iki yol, ikisi birlikte geçerli)
1. **Sefer bazlı:** `trip_managers/{tripId}_{rehberUid}` → `{ id, trip_id, user_id, agency_id, created_at }`.
   - Belge kimliği SABİT biçimde `${tripId}_${userId}`. Kurallar `exists()` ile buna bakar.
   - Rehber, `mekke_seferi_id` ya da `medine_seferi_id` bu seferlerden biri olan hacıları görür.
   - Eski rastgele kimlikli `trip_managers` belgeleri okunmaya devam eder (acente_admin geriye uyum), ama rehber yetkisi yalnız sabit kimlikli belgeden doğar.
2. **Kişi bazlı:** `users/{hacıUid}.rehber_uid = '<rehberUid>'` (isteğe bağlı). Aynı acentenin rehberi olmalı.
   - RTDB aynası: `guide_assignments/{rehberUid}/{hacıUid} = true` (acente yazar; kişi bazlı ve sefer bazlı atanan hacıların hepsi için, konum okuma yetkisi buradan).

## Rehber neyi görür / yapar
| Kaynak | Yetki |
|---|---|
| `users` | Okuma: kendi belgesi + atanmış hacılar (sefer ya da `rehber_uid`). Yazma: yok (yalnız kendi belgesinde mevcut self-update alanları). |
| `trips`, `hotels`, `rooms` | Okuma: yalnız atandığı seferler ve onların otel/odaları. Yazma: yok. |
| `events` | Okuma ve yazma: yalnız `trip_id` atandığı sefer olanlar. Ek: acente geneli etkinlikler (`trip_id == null`) yalnız okunur. |
| `notifications` | Oluşturma: yalnız kendi seferine (`trip_id` atandığı sefer, `agency_id` kendi acentesi); düzenleme/silme yok. Okuma: acentenin tüm duyuruları (misafirle aynı; seferlere göre süzme istemcide). |
| `currencies` | Okuma: kendi acentesi. Yazma yok. |
| `trip_managers` | Okuma: yalnız kendi atamaları (`user_id == uid`). Yazma yok. |
| `sos_alerts` | Okuma, "gördüm", "çözüldü": `trip_id` atandığı sefer ya da sahibi `rehber_uid` ile kendisine bağlı. |
| RTDB `locations/{agencyId}/{uid}` | Okuma: yalnız `guide_assignments/{rehberUid}/{uid}` varsa. Acente düğümünün tamamını okuyamaz. Kendi konumunu yazar. |
| Yok | Acentenin diğer seferleri, hesap açma/silme, katılım kodları/talepleri, acente ayarları, döviz, esnaf, finans. |

## Geçiş
- Bugün rehber olarak kullanılan `acente_admin` hesapları otomatik değişmez.
- `tool/rehber_gecis.js`: varsayılan kuru çalıştırma (liste); `--uygula --uid <uid>` ile tek hesabı `rehber`e çevirir, RTDB `roles`'u, `trip_managers` belgelerini sabit kimliğe ve `guide_assignments`'ı günceller.

## Kurallarda uygulanan biçim (firestore.rules, database.rules.json; 12 Aralık 2026)
Liste sorguları kanıtlanabilir olmalı; kurallar bu sorgu biçimlerine izin verir:
- `users`: `where('mekke_seferi_id', isEqualTo: X)` ya da `where('medine_seferi_id', isEqualTo: X)` (X atandığı sefer).
  Kişi bazlı: `where('agency_id', isEqualTo: <acente>).where('rehber_uid', isEqualTo: <uid>)` (acente filtresi ŞART).
  Tek belge `get` her üç yolla.
- `trips`: yalnız `doc(id).get()` (id'ler `trip_managers where user_id == uid` sorgusundan). Liste yok.
- `hotels`: `where('trip_id', isEqualTo: X)` ya da tek belge. `rooms`: `where('hotel_id', isEqualTo: H)` ya da tek belge
  (otelin `trip_id`'si atandığı sefer olmalı).
- `events`: `where('trip_id', isEqualTo: X)`; acente geneli için `where('agency_id', isEqualTo: A).where('trip_id', isNull: true)`.
  `where('agency_id')` tek başına REDDEDİLİR.
- `notifications`: `where('agency_id', isEqualTo: A)` (değişmedi).
- `sos_alerts`: `where('trip_id', isEqualTo: X)` (X atandığı sefer) ya da kişi bazlı `where('agency_id', isEqualTo: A).where('uid', isEqualTo: <hacıUid>)`
  (hacının `rehber_uid`'i rehber olmalı); `status` filtresi eklenebilir.
- `telsiz/{agencyId}_{tripId}`: rehber yalnız atandığı seferin yayınını açar, günceller, siler; söz isteklerini okur ve siler.
  `{agencyId}_all` (acente geneli) yayını açamaz. Telsiz token Worker'ı (`server/telsiz-token-worker/src/yetki.js`) ayrıca
  rehberi yayıncı olarak tanımalı.
- RTDB `guide_assignments/{R}`: rehber silinince düğümün tamamı `null` yapılabilir (acente_admin kendi acentesinin rehberi için, genel admin).
- Rehberlik yetkisi veren `trip_managers` belgesinin `agency_id`'si rehberin acentesi olmalı (başka acentenin
  admini sabit kimlikli belge açsa yetki doğmaz).
- Misafir kendi acentesindeki rehberin `users` belgesini `get` ile okur (Rehber İletişim), RTDB'de rehberin konumunu okur
  (acente_admin/yonetici ile aynı).
- RTDB `roles/{uid}` rol `rehber` ise `agencyId` boş olamaz. `guide_assignments/{rehberUid}/{haciUid}` değeri yalnız `true`;
  yazarken `roles/{rehberUid}.role == 'rehber'` olmalı (silme serbest), acente_admin için iki tarafın `roles.agencyId`'si kendi acentesi.
