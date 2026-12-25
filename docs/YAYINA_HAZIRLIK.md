# Yayına hazırlık (P7)

Hedef: Plesk sunucusu gelince tek komutla kendi sunucumuza geçebilmek. O güne kadar uygulama
**Firebase ile çalışmaya devam eder** (varsayılan `BACKEND=firebase`; kurallar, Auth ve veriler
olduğu gibi). Yeni yol yalnız `BACKEND=api` ile derlenince devreye girer.

"Yayına hazır" ölçütü:
1. `BACKEND=api` derlemesinde uygulama push (FCM) dışında Firebase'e hiç dokunmaz.
2. Her ekranın API karşılığı var ve testli.
3. Firebase'deki veri PostgreSQL'e taşınabiliyor ve doğrulanabiliyor (betikler testli).
4. Kesme (cutover) adımları yazılı, tek tek denenebilir.

Durum işaretleri: [ ] yapılacak, [x] bitti.

## A. Sunucuda eksik uçlar
- [ ] Paket hakkı: `GET /v1/me/entitlement`, `POST /v1/purchases/verify` (Worker `/purchase` taşınır:
      Google Play / App Store doğrulama, aynı satın alma iki kez kullanılamaz), `POST|DELETE /v1/entitlements/full-request`,
      `GET|PATCH /v1/admin/entitlements/{uid}`.
- [ ] Bireysel hesabın kendini silmesi: `DELETE /v1/me` (hatim, arkadaş, takip, konum, paket temizliği sunucuda).
- [ ] Son etkinlik (`activity_ping`): `PATCH /v1/me` `last_active_at` ya da ayrı uç.

## B. İstemcide API kipinde Firebase'e giden yerler
- [ ] Arka plan konum servisi (`background_location_service.dart`): oturum, kullanıcı ve paket hakkı Firebase'den okunuyor.
- [ ] Bireysel hesap silme (`login_provider.dart deleteBireyselAccount`).
- [ ] Paket hakkı dinleme (`personal_plan_provider.dart`) ve mağaza ödemesi (`magaza_odeme_service.dart`).
- [ ] Küçükler: `change_secret_tile.dart`, `cami_detay_screen.dart`, `location_tracking_provider.dart`,
      `katilim_talepleri_card.dart`, `silme_talebi_service.dart`, `activity_ping.dart`, `audit_log.dart`.
- [ ] Kontrol Merkezi (süper admin paneli) API istemcileri: kupon, sadakat/puan, finans/hak ediş, moderasyon,
      paketler, risk, kullanıcılar, acente mesajları, platform ayarları, denetim kaydı, analiz, personel.
- [ ] Tarama: `BACKEND=api` derlemesinde Firebase çağrısı kalmadığını gösteren test/betik.

## C. Veri taşıma (docs/POSTGRES_GECIS.md §6)
- [ ] `bin/fs_export.php`: Firestore + RTDB → `private/export/<tarih>/*.ndjson`.
- [ ] `bin/pg_import.php`: FK sırasıyla, yeniden çalıştırılabilir; bozuk kayıt `hatalar.ndjson`'a.
- [ ] `bin/pg_verify.php`: sayım, örneklem, yetim kayıt raporu.
- [ ] `bin/seed.php`: demo verisinin tamamı (yalnız P0 çekirdeği vardı).

## D. Yayın
- [ ] API kipi derleme ayarı (`env/api.json` örneği) ve derleme komutu.
- [ ] Bakım ekranı / en düşük sürüm (`platform_settings/app.maintenance_mode`, `min_build`) iki kipte de çalışıyor.
- [ ] Kesme provası adımları (`PLESK_KURULUM.md` + bu dosya).
- [ ] Firebase kapatma (EN SON, sunucu canlıya alındıktan sonra): kurallar `deny all`, Auth tembel taşıma
      penceresi bitince kapanır, `pubspec.yaml` temizliği. FCM projesi push için kalır.
