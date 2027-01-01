# Sunucu kapsamı: Firebase verisi → PostgreSQL + API

Durum: 2027-01-01. Kaynak: `server/umre-api` (sözleşme `API_SOZLESME.md`). Uçlar `/v1` altındadır.
Yetki ayrıntısı sözleşmededir. Bu tablo yalnız sunucu tarafını anlatır; uygulamanın ve panelin uçları kullanıp
kullanmadığını göstermez (uygulama için `UYGULAMA_KAPSAM.md`).

## Firestore

| Koleksiyon | PG tablosu | Okuma | Yazma |
|---|---|---|---|
| users | users | `/users`, `/me` | `PATCH /users/{id}`, `/me`, `/admin/accounts` |
| users/*/konaklama | konaklama (yeni) | `/me/konaklama`, `/users/{uid}/konaklama` | `PUT/DELETE /me/konaklama` |
| staff_public | users (süzgeçli) | `/users/{id}` (misafire yalnız ad/telefon) | gerekmez |
| login_ids | users.login_id | giriş içinde | hesap açmada |
| auth_secrets, auth_attempts | aynı adlar | yalnız sunucu | `/auth/change-secret`, `/admin/reset-secret` |
| ilk_sifreler | ilk_sifreler | `/ilk-sifreler` | hesap açmada, `DELETE` |
| agencies | agencies | `/agencies`, `/public/acenteler` | `/agencies` |
| acente_girisleri | acente_girisleri | `/public/acente-girisleri`, `/public/acente/{slug}`, `/agencies/{id}/giris` | `PUT/DELETE /agencies/{id}/giris` |
| agency_codes, agency_link_requests | aynı adlar | `/agency-codes/{code}`, `/link-requests` | `/agencies/{id}/codes`, `/link-requests` |
| trips, hotels, rooms | aynı adlar | `/trips`, `/hotels`, `/rooms` | CRUD |
| trip_managers | trip_managers | `/trip-managers` | `POST/DELETE` |
| events, currencies, notifications | aynı adlar | `/events`, `/currencies`, `/notifications` | aynı |
| genel_bildirimler | genel_bildirimler (yeni) | `/genel-bildirimler` | `POST/DELETE` |
| content, ezan vakitleri | content_docs, prayer_times | `/content/{path}`, `/public/prayer-times` | `/content/{path}`, `/admin/prayer-times` |
| cami_bilgileri, cami_bilgi_onerileri | aynı adlar | `/cami/{id}`, `/oneriler` | `PUT/DELETE`, öneri `apply` |
| shops, shop_tokens, shop_transactions, shop_reviews | aynı adlar | `/shops`, `/shop-*` | aynı, merchant-account |
| coupons, coupon_redemptions, point_adjustments | aynı adlar | `/coupons`, `/coupon-redemptions`, `/point-adjustments` | aynı |
| settlements | settlements | `/settlements`, `/finance/settings` | `generate/paid/revert` |
| acente_ucretleri, muhasebe_hareketleri | aynı adlar | `/muhasebe/*` | `/muhasebe/*` |
| paketler, entitlements | aynı adlar | `/public/paketler`, `/me/entitlement`, `/admin/entitlements` | `/admin/paketler`, `/admin/entitlements/*` |
| purchases | purchases | `/admin/purchases` (yeni) | `/purchases/verify` |
| platform_settings | platform_settings | `/settings/{id}`, `/public/settings/app` | `/admin/settings/{id}` |
| audit_logs, reports | aynı adlar | `/admin/audit-logs`, `/admin/reports` | sunucu, `POST /reports` |
| risk_reviews, agency_messages | aynı adlar | `/admin/risk-reviews`, `/agency-messages` | aynı |
| deletion_requests | deletion_requests | `/admin/deletion-requests`, `/me/deletion-request` | aynı, `/web/deletion-request` |
| leads, olaylar, email_outbox | leads, lead_olaylar, email_outbox | `/admin/leads`, `/admin/email-outbox` | `/web/lead` (artık PG), `PATCH`, `POST`, `retry` |
| site_icerik | site_icerik | `/public/site-icerik` | `/admin/site-icerik/{sayfa}` |
| rehber_mekanlar, rehber_gorseller, rehber_notlari, rehber_ai_istekleri | aynı adlar | `/public/rehber-*`, `/admin/rehber-*` | `/admin/rehber-*` |
| hatim_groups, parts | hatim_groups, hatim_members, hatim_parts | `/hatim` | `/hatim/*` |
| hatim_rate, site_sayac | rate_limit_hits | yalnız sunucu | yalnız sunucu |
| sohbetler, mesajlar | sohbetler, sohbet_uyeleri, mesajlar | `/sohbetler` | aynı |
| arkadas_kodlari, arkadasliklar | aynı adlar | aynı yollar | aynı |
| telsiz, talk_requests | telsiz_broadcasts, telsiz_talk_requests | `/telsiz` | `/telsiz/*` |
| tracking_links, views | tracking_links, tracking_link_views | `/tracking-links` | aynı, `/track` |
| sos_alerts, agency_secrets | aynı adlar | `/sos`, `/agency-secrets/{agency}` | `/sos/*` |

## Realtime Database

| Düğüm | PG tablosu | Uç |
|---|---|---|
| roles | users (rol her istekte okunur) | gerekmez |
| locations, personal_locations | user_locations, location_history | `/locations*` |
| guide_assignments | guide_assignments | `/guide-assignments/*` |
| tracking_public | tracking_links | `PUT /tracking-links/{hash}/position` |
| friend_* | friend_* | `/friend/*` |
| sos_relay, sos_pubs | aynı adlar | `/sos-relay/*`, `/me/sos-pub`, `/sos-pubs/{uid}` |
| chat_pubs | chat_pubs (yeni) | `/me/chat-pub`, `/chat-pubs/{uid}` |

`lostAlerts` ve `alertDistance` sunucu verisi değildir (uygulamanın yerel arkadaş takibi tercihleri).
Crashlytics yerine `client_errors` (`/client-errors`, `/admin/client-errors`, 30 gün).

## Worker uçlarının karşılığı

| Worker | Sunucu |
|---|---|
| /push/sos | `POST /sos` push_outbox'a yazar |
| /push/duyuru | `POST /notifications` push_outbox'a yazar |
| /push/genel | `POST /genel-bildirimler` → FCM `genel` konusu |
| /purchase | `POST /purchases/verify` |
| /token | `POST /telsiz/token` |
| /account/delete | `DELETE /users/{id}` (aşağıdaki eksiklerle) |
| /veri, /ceviri | Bu turda incelenmedi |

Push gönderimi: `/etc/cron.d/umre-api` her dakika `bin/push_gonder.php --loop 55` çalıştırıyor. Gerçek cihaza
uçtan uca push bu turda denenmedi.

## Açık kalanlar

- **E-posta gönderimi zamanlanmamış:** `bin/mail_gonder.php` cron'da yok. Onaylanırsa
  `/etc/cron.d/umre-api` içine: `* * * * * nginx php /var/www/umre-api/bin/mail_gonder.php >/dev/null 2>&1`
  (2027-01-01'de kuyrukta bekleyen e-posta yoktu).
- `DELETE /users/{id}`: hatim grup üyeliği ve acente mesajlarındaki `from_name` kopyası temizlenmiyor; kişinin
  sahibi olduğu hatim grupları silinmiyor (Worker siliyordu).
- Duyuru listesinde `created_by_ad` yok.
