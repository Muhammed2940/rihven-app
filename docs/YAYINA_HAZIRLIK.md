# Yayına hazırlık (P7)

Hedef: Plesk sunucusu gelince tek komutla kendi sunucumuza geçebilmek. O güne kadar uygulama
**Firebase ile çalışmaya devam eder** (varsayılan `BACKEND=firebase`; kurallar, Auth ve veriler
olduğu gibi). Yeni yol yalnız `BACKEND=api` ile derlenince devreye girer (`.\derle.ps1 -Sunucu`).

"Yayına hazır" ölçütü:
1. `BACKEND=api` derlemesinde uygulama push (FCM) dışında Firebase'e hiç dokunmaz.
2. Her ekranın API karşılığı var ve testli.
3. Firebase'deki veri PostgreSQL'e taşınabiliyor ve doğrulanabiliyor (betikler testli).
4. Kesme (cutover) adımları yazılı, tek tek denenebilir: **`docs/KESME_PROVASI.md`**.

Durum işaretleri: [ ] yapılacak, [x] bitti, [~] sunucu gelince yapılacak (kodla çözülemez).

## A. Sunucuda eksik uçlar
- [x] Paket hakkı: `GET /v1/me/entitlement`, `POST /v1/purchases/verify` (Google Play / App Store; aynı satın alma
      iki hesapta kullanılamaz), `POST|DELETE /v1/entitlements/full-request`, `GET|PUT|DELETE /v1/admin/entitlements/{uid}`
      (+ `approve`, `extend`).
- [x] Bireysel hesabın kendini silmesi: `DELETE /v1/users/{me}` (push cihazı, takip, paket, konum temizliği sunucuda).
- [x] Son etkinlik: `PATCH /v1/me {touch: true}` (`last_active_at`).
- [x] Yenileme jetonu yarışı: arka plan servisi ve uygulama aynı anda yenilerse 30 sn içinde `409 refresh_race`
      (oturum kapanmaz), sonrası yine `refresh_reused` (çalınan jeton koruması).
- [x] Kontrol Merkezi için: hatim `scope=all` (süper admin), analiz özetinde `users_total`, `active_24h`, `open_agency_messages`.

## B. İstemcide API kipinde Firebase'e giden yerler
- [x] Arka plan konum servisi: oturum `SessionStore`, kullanıcı `/v1/me`, paket hakkı `entitlement`.
- [x] Bireysel hesap silme (`reauth_required` gelirse Google ile yeniden doğrulama).
- [x] Paket hakkı ve mağaza ödemesi (`/purchases/verify`, `/entitlements/full-request`).
- [x] Küçükler: şifre değiştirme, cami düzenleme, konum adı, katılım kartı, silme talebi, aktivite, denetim kaydı.
- [x] Kontrol Merkezi: kupon, sadakat/puan, finans/hak ediş, moderasyon, paketler, risk, kullanıcılar, acente mesajları,
      platform ayarları, denetim kaydı, analiz, ana sayfa sayaçları (personel zaten API'liydi).
- [x] Tarama: `test/p7_api_firebase_tarama_test.dart` (seçicisiz Firebase çağrısı eklenirse kırılır).
- [x] İlk Şifreler ekranı (Yönetici Paneli + Kontrol Merkezi, yalnız API kipinde): taşıma sonrası yeni PIN'lerin dağıtımı.

## C. Veri taşıma (docs/POSTGRES_GECIS.md §6)
- [x] `bin/fs_export.php`: Firestore + alt koleksiyonlar + RTDB → `private/export/<tarih>/*.ndjson`.
- [x] `bin/pg_import.php [--dry-run]`: FK sırası şemadan, yeniden çalıştırılabilir, bozuk kayıt `hatalar.ndjson`'a,
      `firebase_auth.json` (Google/Apple kimlikleri) varsa `auth_identities`'e.
- [x] `bin/pg_verify.php`: eksik/farklı belge, bağlantısız atama, şifresi taşınmayan hesap.
- [x] `bin/pin_uret.php [--yaz]`: şifresi taşınamayan hesaplara yeni PIN (ilk girişte değiştirme zorunlu).
- [x] `bin/seed.php`: demo verisinin tamamı (acente, 7 hesap, seferler, oteller, odalar, döviz, duyuru, etkinlik).
- [~] Gerçek döküm provası: servis hesabı yerelde yok. Sahte kaynakla uçtan uca test var (`p7_tasima_test.php`).
      İlk gerçek çalıştırmada `import_rapor.json` › `skipped_fields` gözden geçirilir.

## D. Yayın
- [x] API kipi derleme: `sunucu.env.example.json` → `sunucu.env.json` (git'e girmez), `.\derle.ps1 -Sunucu`.
      Bu derlemeye LiveKit geliştirici sırrı girmez. Codemagic `BACKEND=api` görünce `API_BASE` https kontrolü yapar.
- [x] Bakım ekranı / en düşük sürüm iki kipte de çalışıyor (API'de `GET /v1/public/settings/app`, girişsiz; testli).
- [x] Kesme provası ve geri dönüş: `docs/KESME_PROVASI.md`.
- [~] Sunucu kurulumu ve ilk prova (Plesk alınınca): `server/umre-api/PLESK_KURULUM.md` + `KESME_PROVASI.md` §0–1.
- [~] Mağaza: iOS (APNs) push ve App Store satın alma doğrulaması gerçek cihazda denenmedi.
- [~] Firebase kapatma (EN SON, sunucu canlıya alındıktan ≥ 2 hafta sonra): `KESME_PROVASI.md` §4. FCM kalır.

## Bilinen küçük konular
- API push kipinde SOS hem push hem yerel SosWatcher bildirimi gösterebilir (çift bildirim). Zararsız; sunucuya geçince
  gözlenip gerekirse yerel izleyici kapatılır.
