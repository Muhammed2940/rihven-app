# Uygulama (Flutter) Firebase kapsamı: `BACKEND=api` derlemesi

Tarih: 1 Ocak 2027. Hedef: `BACKEND=api` derlemesinde uygulama Firebase'e veri yazmaz/okumaz. Yalnız
`firebase_core` + `firebase_messaging` (FCM push taşıyıcısı) kalır. Firebase kipi (eski derleme) aynen çalışır.

Denetim yöntemi: `lib/` altında `cloud_firestore`, `firebase_database`, `firebase_auth`, `cloud_functions`,
`firebase_crashlytics` içe aktaran 95 dosyanın her Firebase çağrısı ve çağrıyı içeren üyenin seçicisi
(`BackendConfig.usesApi/isApi/pick`, `ApiAuthService.enabled`, `CcApi.on`) elle izlendi. Tarama betiği
`test/p7_api_firebase_tarama_test.dart` ile kalıcılaştırıldı.

Durum: **API** = API kipinde yalnız PHP API; **Yerel** = Firebase SDK'sının yalnız yerel (ağsız) işlemi;
**FCM** = bilerek kalan push; **Kapatıldı (P8)** = bu çalışmada kapatılan son yollar.

## 1. Repository / arka uç seçimleri (`BackendConfig.pick`)

| Özellik | Firebase uygulaması | API uygulaması | API uçları | Durum |
|---|---|---|---|---|
| users | `auth/data/firebase_user_repository.dart` (+`firestore_service.dart`, `staff_public` okuma) | `ApiUserRepository` | `/v1/users*`, `/v1/me` | API |
| session | `PerEntitySessionRepository` | `ApiSessionRepository` | `/v1/me/bootstrap` | API |
| agencies, trips, hotels, rooms, events, currencies, notifications | `admin/data/firebase_*_repository.dart` | `Api*Repository` | `/v1/agencies`, `/v1/trips`, `/v1/hotels`, `/v1/rooms`, `/v1/events`, `/v1/currencies`, `/v1/notifications` | API |
| prayerTimes, content, cami, paketler | `home/…firebase_prayer_time_repository`, `cuma/…firebase_content_repository`, `cami/…firebase_cami_bilgi_repository`, `paketler/…firebase_paket_repository` | `Api*Repository` | `/v1/public/prayer-times`, `/v1/content/*`, `/v1/cami/*`, `/v1/public/paketler` | API |
| shops, esnaf | `shops/…firebase_shop_repository`, `esnaf/…firebase_esnaf_repository` | `ApiShopRepository`, `ApiEsnafRepository` | `/v1/shops*`, `/v1/shop-*`, `/v1/me/wallet` | API |
| hatim | `hatim/…firestore_hatim_backend` | `ApiHatimBackend` | `/v1/hatim*` | API |
| mesajlar, arkadaş | `mesajlar/…firestore_mesaj_backend`, `firestore_arkadas_backend` | `ApiMesajBackend`, `ApiArkadasBackend` | `/v1/sohbetler*`, `/v1/arkadas-*` | API |
| rehber kapsamı | `rehber/…firebase_rehber_scope_repository` | `ApiRehberScopeRepository` | `/v1/guide-assignments/*` | API |
| SOS | `sos/…firestore_sos_backend`, `sos_relay_backend.dart` (RTDB `sos_relay`, `sos_pubs`) | `ApiSosBackend`, `ApiSosRelayBackend` | `/v1/sos*`, `/v1/sos-relay/*`, `/v1/me/sos-pub`, `/v1/agency-secrets/*` | API |
| konum | `location_firebase_service.dart` (RTDB `locations`, `personal_locations`) | `ApiLocationBackend` | `/v1/locations*` | API |
| aile takibi | `aile_takibi/…tracking_backend.dart` (Firestore `tracking_links`, RTDB `tracking_public`) | `ApiTrackingBackend` | `/v1/tracking-links*` | API |
| arkadaş takibi (E2E) | `arkadas_takibi/…firebase_friend_backend` | API arka ucu (`friend_backend_factory`) | `/v1/friend/*` | API |
| mesh sohbet anahtarları | `mesh_chat_keys.dart` (RTDB `chat_pubs`) | API | (sözleşmede) | API |
| telsiz durumu | `telsiz_status_service.dart` (Firestore `telsiz`) | `ApiTelsizStatusService` | `/v1/telsiz*` | API |
| telsiz jetonu | `EndpointTokenProvider` (Firebase ID token) | `ApiTokenProvider` | `/v1/telsiz/token` | API |
| push cihaz kaydı | `FirebasePushDeviceService` (users.fcm_token) | `ApiPushDeviceService` | `/v1/push/devices` | API (+FCM) |
| acente katılımı | `acente_katilim_service.dart` (Firestore + RTDB `roles`) | API sınıfı | `/v1/agencies/{id}/codes`, `/v1/link-requests*` | API |
| **konaklama** | `konaklama/…firestore_konaklama_repository` (`users/{uid}/konaklama/bilgi`) | **`ApiKonaklamaRepository` (yeni)** | **`/v1/me/konaklama`, `/v1/users/{uid}/konaklama` (ISTEKLER U2, bekliyor)** | **Kapatıldı (P8)** — önceden `api:` yoktu, API kipinde Firestore'a gidiyordu |

## 2. Seçicili servisler (dosya içinde dallanır)

| Dosya | Firebase yüzeyi | API kipi | Durum |
|---|---|---|---|
| `features/auth/providers/login_provider.dart` | Auth (e-posta/şifre, custom token, Google/Apple), Firestore `users`, `entitlements` | `ApiAuthService` (`/v1/auth/login`, `/google`), hesap silme `DELETE /v1/users/{id}` | API |
| ↳ esnaf girişi `handleMerchantLogin` | Auth `esnaf_<kod>@umrerehberim.app` | **`ApiAuthService.merchant` → `POST /v1/auth/merchant` (ISTEKLER U1, bekliyor)** | **Kapatıldı (P8)** — önceden API kipinde de Firebase Auth'a gidiyordu |
| `features/auth/data/api_auth_service.dart` | `firebase_token` köprüsü (`signInWithCustomToken`) | **Tam API kipinde köprü açılmaz** (`shouldBridgeFirebase`); yalnız karışık kipte | **Kapatıldı (P8)** |
| `features/splash/providers/splash_provider.dart` | Auth `currentUser`, `signOut` | `_apiUserCheck` (`/v1/me`, `/v1/me/bootstrap`) | API (`signOut` çağrıları Yerel, oturum yoksa işlem yok) |
| `common/services/background_location_service.dart` | Auth, Firestore `users`, `entitlements` | `SessionStore`, `/v1/me` | API |
| `common/services/auth_account_service.dart` | ikincil FirebaseApp ile hesap, RTDB `roles`, Firestore `login_ids` | `/v1/admin/accounts`, `/v1/admin/reset-secret` | API |
| `common/services/auth_api_service.dart` | eski PHP kimliği (AUTH_API → Firebase custom token) | API derlemesinde `AUTH_API` boş; kullanılmaz (`authApiEnabled=false`) | API |
| `common/services/account_delete_service.dart` | Worker + Firebase ID token, Firestore temizliği | `kullanilabilir=false`, `temizle` çıkar; silme `DELETE /v1/users/{id}` | API |
| `common/services/duyuru_push_service.dart`, `genel_push_service.dart`, `sos/data/sos_push_service.dart` | Worker + Firebase ID token | gönderim yok (sunucu push atar) | API |
| `common/services/notification_watcher.dart` | Firestore `notifications` dinleme | `push` API'deyse yalnız push (`_pushOnly`) | API |
| `common/services/guide_assignment_service.dart` | RTDB `guide_assignments` | sunucu yazar (`_serverSide`) | API |
| `common/services/silme_talebi_service.dart` | Firestore `deletion_requests` | `/v1/me/deletion-request`, `/v1/admin/deletion-requests` | API |
| `common/services/staff_public_service.dart` | Firestore `staff_public` | `sync/remove` çıkar; `read` yalnız Firebase deposundan | API |
| `common/widgets/change_secret_tile.dart` | Auth e-posta (`loginIdFromEmail`) | `ApiAuthService.changeSecret` | API |
| `features/admin/providers/esnaf_account_service.dart` | ikincil Auth + Firestore `users` + RTDB `roles` | `/v1/shops/{id}/merchant-account*` | API |
| `features/admin/providers/admin_provider.dart` | — (servisler üzerinden) | seçicili servisler | API |
| `features/paketler/providers/personal_plan_provider.dart` | Firestore `entitlements` | `/v1/me` (`entitlement`), `/v1/entitlements/full-request` | API |
| `features/paketler/services/magaza_odeme_service.dart` | Firebase ID token ile doğrulama | `/v1/purchases/verify` | API |
| `features/control_center/**` (analytics, audit, coupons, finance, loyalty, messages, moderation, packages, risk, settings, staff, users, home) | Firestore (çok koleksiyon), `count()/aggregate` | `CcApi.on` → `/v1/admin/*`, `/v1/coupons`, `/v1/settlements`, `/v1/agency-messages`, `/v1/admin/analytics/summary` … | API (üye üye denetlendi) |
| `features/control_center/home/activity_ping.dart` | Firestore `users.last_active_at` | `PATCH /v1/me {touch}` | API |
| `features/cami/screens/cami_detay_screen.dart` | Auth `currentUser` denetimi | `ApiAuthService.enabled` | API |
| `features/tercuman/services/ceviri_motoru.dart` | Firebase ID token (Worker) | jeton gönderilmez | API |
| `features/home/data/genel_bildirim.dart` | Firestore `genel_bildirimler` | API arka ucu | API (uç: panel isteği İ5) |

## 3. Uygulama geneli

| Konu | Önce | Şimdi (P8) |
|---|---|---|
| **Crashlytics** | `main.dart` sürüm derlemesinde her iki kipte Crashlytics'e yazıyordu (API kipinde de hatalar Google'a gidiyordu). | `core/utils/crash_reporting.dart`: API kipinde `setCrashlyticsCollectionEnabled(false)` (native toplama da kapanır, ayar cihazda kalıcı) ve hatalar `ClientErrorReporter` ile `POST /v1/client-errors`'a (ISTEKLER U3, bekliyor; uç yoksa oturumda bir daha denemez). Firebase kipi eskisi gibi. |
| **Eski derlemeden kalanlar** | Firebase derlemesinden API derlemesine güncelleyen cihazda kalıcı Firebase Auth oturumu ve Firestore disk önbelleği kalıyordu (SDK kendiliğinden jeton yenileyebilir; önbellekte kişisel veri). | `core/utils/firebase_artik_temizligi.dart`: API kipinde açılışta yerel `signOut` + bir kez `clearPersistence()` (ağsız). |
| **cloud_functions** | `pubspec.yaml`'da vardı, `lib/` kullanmıyordu. | Bağımlılık kaldırıldı (Firebase kipini etkilemez). |
| `firebase_auth`, `cloud_firestore`, `firebase_database` | Firebase kipi için gerekli. | Kalır (Firebase kipi yayında). API kipinde çağrılmaz. Kesmeden sonra kaldırılabilir. |
| `firebase_core` + `firebase_messaging` | FCM. | Kalır (her iki kip). Firebase Installations/FCM jeton alımı Google'a gider (bilinçli, push taşıyıcısı). |

## 4. Bilerek seçicisiz kalanlar (tarama izinli listesi)

`google_auth_service.dart` (Firebase giriş akışı; API kipinde yalnız `googleIdToken()`/Google `signOut`),
`telsiz_token_provider.dart` (`EndpointTokenProvider`; API kipinde `ApiTokenProvider` önce seçilir),
`firebase_messaging_service.dart` ve `notification_topic_service.dart` (FCM). `main.dart` artık izinli listede değil.

Adında `firebase|firestore|rtdb` geçen dosyalar Firebase uygulamasıdır ve yalnız seçicilerden oluşturulur.

## 5. Tarama testi (kalıcı koruma) — `test/p7_api_firebase_tarama_test.dart`

1. Seçicisiz Firebase çağrısı (Firestore/Auth/RTDB/Storage/Functions/**Crashlytics**) yok.
2. **Her `BackendConfig.pick` bir `api:` uygulaması verir** (konaklama açığını bu yakalardı).
3. `main.dart` Firebase veri servislerine ve Crashlytics'e doğrudan dokunmaz.
4. Crashlytics yalnız `crash_reporting.dart`'ta ve orada API kipinde kapatılıyor.
5. `cloud_functions` bağımlılığı ve içe aktarımı yok.

Birim testleri: `test/p8_firebase_kesme_test.dart` (köprü kararı, konaklama API yolları, esnaf girişi gövdesi,
hata kaydı partisi/tekilleştirme/404'te kapanma/üst sınır).

## 6. Kalan / bekleyen

- Sunucu uçları: U1 `/v1/auth/merchant`, U2 `/v1/me/konaklama`, U3 `/v1/client-errors` (`ISTEKLER.md`). Uç gelene kadar
  API derlemesinde esnaf girişi hata verir, konaklama yalnız cihazda kalır, hata kaydı gönderilmez — hiçbiri Firebase'e düşmez.
- Android `AndroidManifest.xml`: `firebase_crashlytics_collection_enabled=false` meta-verisi önerilir (ilk açılıştan önceki
  native çökmeler de toplanmasın); uygulama Firebase kipinde sürüm derlemesinde toplamayı açar. (`android/` bu ajanın alanı değil.)
- API kipinde kalan `FirebaseAuth.instance.signOut()` çağrıları (çıkış, pasif acente) yerel ve oturum yokken işlemsizdir.
- Arka plan servis isolate'inde (`onStart`) hata kaydı kurulmuyor (önceden de Crashlytics yoktu).
