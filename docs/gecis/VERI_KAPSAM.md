# Veri kapsamı: Firebase → PostgreSQL

Proje `umrerehberim-cc99e`. Liste sabit bir listeden değil, servis hesabıyla **gerçek projeden** çıkarıldı
(Firestore `listCollectionIds` + her belgenin alt koleksiyonları, silinmiş üst belgeler dahil; RTDB kök
`shallow=true`; Auth `accounts:batchGet`; Storage kova listesi). Sayılar 1 Ocak 2027 dökümündendir.
Yeniden denetim: `sudo -u nginx php bin/fs_kapsam.php` (eşlenmeyen kaynak varsa çıkış kodu 1).
Eşlemeler: `server/umre-api/src/Migration/Plan.php`.

## Firestore (veri olan koleksiyonlar)

| Koleksiyon | Belge | PostgreSQL |
|---|---|---|
| agencies | 1 | agencies (logo → files) |
| users | 40 | users (`fcm_token` → push_devices: 16) |
| login_ids | 26 | users.login_id |
| ilk_sifreler | 2 | ilk_sifreler (düz `sifre` → şifreli `sifre_enc`) |
| trips / hotels / rooms / events | 7 / 6 / 16 / 8 | aynı adlar |
| currencies / notifications / trip_managers | 4 / 3 / 3 | aynı adlar |
| genel_bildirimler | 1 | genel_bildirimler |
| agency_link_requests / agency_messages / agency_secrets | 1 / 2 / 1 | aynı adlar |
| acente_girisleri | 1 | acente_girisleri (logo → files) |
| shops / coupons / paketler / entitlements | 3 / 2 / 3 / 2 | aynı adlar |
| shop_tokens / shop_transactions / point_adjustments | 10 / 1 / 1 | aynı adlar; **hepsi bağlantısız** (aşağıda) |
| tracking_links | 4 | tracking_links |
| sos_alerts / telsiz | 2 / 2 | sos_alerts / telsiz_broadcasts |
| arkadas_kodlari / sohbetler | 3 / 1 | aynı adlar + sohbet_uyeleri |
| mekke_prayer_times / medine_prayer_times | 66 / 66 | prayer_times (yalnız elle düzeltilen günler; diğerleri sunucuda hesaplanır) |
| platform_settings | 3 | platform_settings |
| rehber_mekanlar / rehber_gorseller | 1 / 1 | aynı adlar (görsel → files) |
| leads, leads/*/olaylar | 1, 1 | leads, lead_olaylar |
| audit_logs | 7 | audit_logs (yeniden çalıştırmada çoğalmaz) |
| site_sayac | 1 | **aktarılmaz**: site formu hız sayacı |

Şu an boş ama eşlemesi hazır: users/*/konaklama, auth_secrets, deletion_requests, acente_ucretleri,
agency_codes, coupon_redemptions, shop_reviews, settlements, risk_reviews, purchases, hatim_groups
(+parts), reports, arkadasliklar, sohbetler/*/mesajlar, telsiz/*/talk_requests, tracking_links/*/views,
content, cami_bilgileri, cami_bilgi_onerileri, site_icerik, rehber_ai_istekleri, rehber_notlari,
email_outbox, muhasebe_hareketleri. Aktarılmayan sayaçlar: auth_attempts, hatim_rate, system.

## Giden kuyruklar (kesmeden sonra eski ileti gitmesin)

- **email_outbox:** dökümde `bekliyor` / `gonderiliyor` olan kayıt `durum='hata'` ve "Taşıma: kesmede
  bekliyordu, otomatik gönderilmedi." notuyla aktarılır. `bin/mail_gonder.php` yalnız `bekliyor` alır;
  personel gerekirse panelden tek tek yeniden dener. Gönderilmişler olduğu gibi kalır.
- **push_outbox:** Firebase'de karşılığı yok, taşıma hiç satır eklemez. Aktarılan `notifications` kayıtları
  kuyruğa yazılmaz ve yeniden bildirim göndermez.
- 1 Ocak 2027 dökümünde `email_outbox` boş; davranış sentetik kayıtlarla `umre_prova`'da denendi (konaklama,
  chat_pubs dahil; bunlar da gerçek veride henüz boş).

## Realtime Database

| Kök yol | Anahtar | PostgreSQL |
|---|---|---|
| locations | 1 acente | user_locations |
| guide_assignments | 1 rehber | guide_assignments (6) |
| tracking_public | 7 | tracking_links.pub_* (1 eşleşti, 6'sının bağlantı belgesi yok) |
| friend_invites / friend_fixes | 1 / 1 | aynı adlar |
| sos_pubs | 17 | sos_pubs (16) |
| roles | 28 | **aktarılmaz**: users.user_type / agency_id ile aynı bilgi |

Boş ama eşlemesi hazır: personal_locations, friend_codes, friend_requests, friend_links, friend_keys,
friend_msgs, sos_relay, chat_pubs. `friend_requests.secret` yeni şemada yok (davet sırrı istek anında
doğrulanır).

## Firebase Auth (41 hesap)

| Ne | Sayı | PostgreSQL |
|---|---|---|
| Google sağlayıcısı | 12 | auth_identities (`sub`) |
| Şifre özeti olan | 29 | auth_secrets `algo='firebase_scrypt'`: 28 (1'inin users belgesi yok) |

Şifreler korunur: özetler döküme alınır, parametreler `private/firebase_scrypt.json`'a konur, sunucu ilk
başarılı girişte yeni algoritmayla yeniden özetler. TC=şifre hesapları (`<tc>@`) taşınmaz, yeni PIN alır;
tek istisna kök hesap (`root_uid`), şifresi korunur. Bu dökümde yeni PIN alacak hesap: **0**.

## Storage

Kova yok; taşınacak dosya yok. Kova ve dosya çıkarsa `fs_kapsam.php` hata verir (indirme aracı yazılmadı).

## Bilerek dışarıda kalan kayıtlar

Yeni şemada zorunlu bağlantısı silinmiş olduğu için tutulamayan kayıtlar (`import_rapor.json` › `orphans`):

| Tablo | Sayı | Neden |
|---|---|---|
| shop_tokens | 10 | misafir hesabı silinmiş |
| shop_transactions | 1 | token'ı atlandı |
| point_adjustments | 1 | misafir hesabı silinmiş |
| user_locations | 6 | kullanıcı silinmiş |
| sos_pubs | 1 | kullanıcı silinmiş |

Boşaltılan bağlantılar (kayıt taşınır): `shops.owner_uid` 2, `agency_messages.from_uid` 1.
Sütunu olmayan ve taşınmayan alan: yalnız `demo_seed` işareti ve boş (null) alanlar; diğer tüm alanlar
sütuna, ilişkili tabloya ya da `files` deposuna gider (`skipped_fields` boş).

Döküm klasörü (`private/export/…`) bu kayıtların ham halini içerir. Firebase kapatılmadan önce kesme
dökümü şifreli arşive alınmalıdır.
