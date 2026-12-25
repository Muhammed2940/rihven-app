-- =============================================================================
-- Rıhven (Umre Rehberim): Firebase'den PostgreSQL'e geçiş, ilk şema.
-- Plan ve gerekçeler: docs/POSTGRES_GECIS.md
--
-- Hedef: PostgreSQL 14+ (gen_random_uuid() çekirdekte; eklenti gerekmez).
-- Çalıştırma:  psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f server/umre-api/sql/001_sema.sql
-- Dosya tek bir işlemdir: hata olursa hiçbir şey oluşmaz.
--
-- Kurallar:
--   * Kimlikler TEXT. Firestore belge kimlikleri ve Firebase uid'leri (28 karakter) olduğu gibi
--     taşınır; yeni kayıtlarda varsayılan gen_random_uuid()::text. Bileşik kimlikler
--     (fr_<a>_<b>, dm_<a>_<b>, ar_<a>_<b>, ag_<acente>, <sefer>_<uid>) korunur.
--   * Firestore'daki '' (boş acente) => NULL. 'all' (tüm acenteler / tüm dükkanlar) => NULL
--     ve açıklamada belirtilir (shops.agency_id, coupons.agency_id, coupons.shop_id).
--   * Zaman damgaları timestamptz; "sunucu zamanı" (request.time) => DEFAULT now() / API.
--   * JSONB yalnız gerçekten yapısız alanlarda (çok dilli metin haritaları, ayarlar,
--     denetim ayrıntısı, şifreli paketler değil).
--   * Yetki API katmanında (PHP) uygulanır; bkz. plan bölüm 4. RLS bu dosyada kapalı.
-- =============================================================================

BEGIN;

SET client_min_messages = warning;

-- -----------------------------------------------------------------------------
-- Yardımcılar
-- -----------------------------------------------------------------------------

-- Firestore uyumlu kimlik: harf, rakam, alt çizgi, tire, nokta; 1-128 karakter.
CREATE DOMAIN kimlik AS text
    CHECK (VALUE ~ '^[A-Za-z0-9_.-]{1,128}$');

-- Kullanıcı ID (giriş): 7 haneli (1-9 ile başlar) ya da 2 büyük harf + 6 rakam.
CREATE DOMAIN giris_kimligi AS text
    CHECK (VALUE ~ '^([1-9][0-9]{6}|[A-Z]{2}[0-9]{6})$');

CREATE DOMAIN enlem  AS double precision CHECK (VALUE BETWEEN -90 AND 90);
CREATE DOMAIN boylam AS double precision CHECK (VALUE BETWEEN -180 AND 180);

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;

-- =============================================================================
-- 1. KİMLİK VE KULLANICILAR
-- =============================================================================

CREATE TABLE agencies (
    id           kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name         text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 160),
    address      text,
    phone        text,
    email        text,
    description  text,
    is_active    boolean NOT NULL DEFAULT true,
    giris_slug   text UNIQUE CHECK (giris_slug ~ '^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$'),
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now()
);

-- Yüklenen dosyalar (logo, rehber görseli, başvuru belgesi). Bayt sunucu diskinde ya da
-- S3 uyumlu depoda; burada yalnız üst bilgi. (Firestore'daki *_base64 alanlarının yerine.)
CREATE TABLE files (
    id            kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    owner_uid     kimlik,                       -- FK aşağıda (users oluşunca)
    kind          text NOT NULL CHECK (kind IN ('shop_logo', 'agency_logo', 'rehber_gorsel',
                                                'lead_belge', 'diger')),
    mime          text NOT NULL CHECK (mime IN ('image/jpeg', 'image/png', 'image/webp',
                                                'application/pdf')),
    size_bytes    integer NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    sha256        text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
    storage_path  text NOT NULL UNIQUE,         -- ör. 'disk:2026/12/<id>.jpg' ya da 's3:<anahtar>'
    width         integer,
    height        integer,
    created_at    timestamptz NOT NULL DEFAULT now()
);

-- Anlaşmalı dükkanlar. agency_id NULL = tüm acentelere açık (Firestore'da 'all').
CREATE TABLE shops (
    id                  kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id           kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    owner_uid           kimlik,                 -- FK aşağıda
    name                text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 160),
    category            text,
    description         text,
    address             text,
    city                text,
    phone               text,
    whatsapp            text,
    working_hours       text,
    latitude            enlem,
    longitude           boylam,
    logo_file_id        kimlik REFERENCES files(id) ON DELETE SET NULL,
    merchant_code       text UNIQUE,
    qr_data             text,
    discount_percent    numeric(5,2) NOT NULL DEFAULT 0 CHECK (discount_percent BETWEEN 0 AND 100),
    discount_note       text,
    commission_percent  numeric(5,2) NOT NULL DEFAULT 0 CHECK (commission_percent BETWEEN 0 AND 100),
    is_active           boolean NOT NULL DEFAULT true,
    sort_order          integer NOT NULL DEFAULT 0,
    view_count          bigint NOT NULL DEFAULT 0 CHECK (view_count >= 0),
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX shops_agency_idx ON shops (agency_id, sort_order);

-- Kullanıcılar. Firestore users/{uid} karşılığı; id = eski Firebase uid (taşınan) ya da uuid.
CREATE TABLE users (
    id                kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    login_id          giris_kimligi UNIQUE,     -- esnaf ve bireyselde boş olabilir
    user_type         text NOT NULL CHECK (user_type IN ('super_admin', 'yonetici', 'acente_admin',
                                                          'rehber', 'misafir', 'esnaf', 'destek',
                                                          'muhasebe')),
    -- standart: acentenin/merkezin açtığı hesap; bireysel: Google/Apple ile kendi açtığı hesap.
    account_kind      text NOT NULL DEFAULT 'standart' CHECK (account_kind IN ('standart', 'bireysel')),
    agency_id         kimlik REFERENCES agencies(id) ON DELETE RESTRICT,
    shop_id           kimlik REFERENCES shops(id) ON DELETE SET NULL,
    rehber_uid        kimlik REFERENCES users(id) ON DELETE SET NULL,
    user_name         text NOT NULL CHECK (char_length(user_name) BETWEEN 1 AND 80),
    user_tc           text CHECK (user_tc ~ '^[1-9][0-9]{10}$'),
    user_tel          text CHECK (char_length(user_tel) <= 30),
    email             text CHECK (char_length(email) <= 254),
    auth_provider     text NOT NULL DEFAULT 'password' CHECK (auth_provider IN ('password', 'pin', 'google', 'apple')),
    cinsiyet          text,
    dogum_tarihi      date,
    kvkk_version      text,
    kvkk_accepted_at  timestamptz,
    location_consent  boolean NOT NULL DEFAULT false,
    mekke_seferi_id   kimlik,                   -- FK'ler trips/hotels/rooms oluşunca
    medine_seferi_id  kimlik,
    mekke_otel_id     kimlik,
    medine_otel_id    kimlik,
    mekke_oda_id      kimlik,
    medine_oda_id     kimlik,
    disabled          boolean NOT NULL DEFAULT false,
    auth_migrated     boolean NOT NULL DEFAULT false,
    last_active_at    timestamptz,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),
    deleted_at        timestamptz,              -- yumuşak silme (KVKK süresi dolunca kalıcı silinir)
    CONSTRAINT users_bireysel_misafir CHECK (account_kind <> 'bireysel' OR user_type = 'misafir'),
    CONSTRAINT users_acente_gerekli   CHECK (user_type NOT IN ('acente_admin', 'rehber') OR agency_id IS NOT NULL),
    CONSTRAINT users_misafir_acente   CHECK (user_type <> 'misafir' OR account_kind = 'bireysel' OR agency_id IS NOT NULL),
    CONSTRAINT users_esnaf_dukkan     CHECK (user_type <> 'esnaf' OR shop_id IS NOT NULL),
    CONSTRAINT users_rehber_kendisi   CHECK (rehber_uid IS NULL OR rehber_uid <> id)
);
CREATE INDEX users_agency_type_idx  ON users (agency_id, user_type) WHERE deleted_at IS NULL;
CREATE INDEX users_rehber_idx       ON users (rehber_uid) WHERE rehber_uid IS NOT NULL;
CREATE INDEX users_mekke_sefer_idx  ON users (mekke_seferi_id) WHERE mekke_seferi_id IS NOT NULL;
CREATE INDEX users_medine_sefer_idx ON users (medine_seferi_id) WHERE medine_seferi_id IS NOT NULL;
CREATE INDEX users_shop_idx         ON users (shop_id) WHERE shop_id IS NOT NULL;
CREATE UNIQUE INDEX users_tc_uniq   ON users (user_tc) WHERE user_tc IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX users_email_idx        ON users (lower(email)) WHERE email IS NOT NULL;

ALTER TABLE files ADD CONSTRAINT files_owner_fk FOREIGN KEY (owner_uid) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE shops ADD CONSTRAINT shops_owner_fk FOREIGN KEY (owner_uid) REFERENCES users(id) ON DELETE SET NULL;

-- Gizli bilgi (PIN / şifre). Özet: bcrypt(base64(HMAC-SHA256(pepper, gizli))) ya da argon2id
-- (aynı biberle); algo alanı hangisi olduğunu söyler. auth_secrets (Firestore) aynen taşınır.
CREATE TABLE auth_secrets (
    user_id      kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    kind         text NOT NULL CHECK (kind IN ('pin', 'password')),
    algo         text NOT NULL DEFAULT 'bcrypt_hmac' CHECK (algo IN ('bcrypt_hmac', 'argon2id_hmac',
                                                                    'firebase_scrypt')),
    hash         text NOT NULL,
    -- Firebase scrypt (auth:export) ile taşınan eski şifre için tuz; ilk başarılı girişte yeniden özetlenir.
    legacy_salt  text,
    must_change  boolean NOT NULL DEFAULT false,
    updated_by   kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at   timestamptz NOT NULL DEFAULT now()   -- Lockout "kuşağı" (generation)
);

-- Dış kimlikler: Google / Apple (bireysel), gerekirse ileride başkaları.
CREATE TABLE auth_identities (
    provider        text NOT NULL CHECK (provider IN ('google', 'apple')),
    subject         text NOT NULL CHECK (char_length(subject) BETWEEN 1 AND 255),  -- OIDC 'sub'
    user_id         kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    email           text,
    email_verified  boolean NOT NULL DEFAULT false,
    created_at      timestamptz NOT NULL DEFAULT now(),
    last_login_at   timestamptz,
    PRIMARY KEY (provider, subject)
);
CREATE INDEX auth_identities_user_idx ON auth_identities (user_id);

-- Yenileme jetonları (opak, 32 bayt rastgele; yalnız SHA-256 özeti saklanır).
-- Dönüşümlü (rotation): her kullanımda yenisi verilir, eskisi replaced_by ile işaretlenir.
-- Aynı ailede kullanılmış jeton yeniden gelirse (çalınma) tüm aile iptal edilir.
CREATE TABLE auth_refresh_tokens (
    id            kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id       kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    family_id     kimlik NOT NULL,
    token_hash    text NOT NULL UNIQUE CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    device_id     kimlik,
    platform      text CHECK (platform IN ('android', 'ios', 'web', 'diger')),
    user_agent    text,
    ip_hash       text,
    created_at    timestamptz NOT NULL DEFAULT now(),
    last_used_at  timestamptz,
    expires_at    timestamptz NOT NULL,
    revoked_at    timestamptz,
    revoke_reason text,
    replaced_by   kimlik REFERENCES auth_refresh_tokens(id) ON DELETE SET NULL
);
CREATE INDEX auth_refresh_user_idx   ON auth_refresh_tokens (user_id) WHERE revoked_at IS NULL;
CREATE INDEX auth_refresh_family_idx ON auth_refresh_tokens (family_id);
CREATE INDEX auth_refresh_expiry_idx ON auth_refresh_tokens (expires_at);

-- Erişim jetonu (JWT) erken iptali için kullanıcı başına kuşak: JWT 'gen' iddiası bundan
-- küçükse reddedilir (şifre değişimi, hesap kapatma, rol değişimi).
CREATE TABLE auth_user_state (
    user_id     kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    token_gen   integer NOT NULL DEFAULT 1 CHECK (token_gen >= 1),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Giriş kilidi ve deneme sayaçları (Lockout sınıfı; Firestore auth_attempts karşılığı).
-- key = HMAC(pepper, tür|uid|ağ|kuşak|dilim) ilk 40 hane; IP ya da gizli bilgi saklanmaz.
CREATE TABLE auth_attempts (
    key           text PRIMARY KEY CHECK (key ~ '^[0-9a-f]{40}$'),
    user_id       kimlik,
    n             integer NOT NULL DEFAULT 0,
    locked_until  timestamptz,
    expires_at    timestamptz NOT NULL
);
CREATE INDEX auth_attempts_expiry_idx ON auth_attempts (expires_at);

-- Hesap açılırken üretilen ilk gizli bilgi (panelde "giriş bilgisini sonradan gönder").
-- DÜZ METİN DEĞİL: uygulama anahtarıyla (config.php 'data_key', AES-256-GCM) şifreli; süreli.
CREATE TABLE ilk_sifreler (
    user_id      kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    agency_id    kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    user_type    text NOT NULL,
    login_id     giris_kimligi NOT NULL,
    sifre_enc    text NOT NULL,              -- base64(nonce|şifreli|etiket)
    created_at   timestamptz NOT NULL DEFAULT now(),
    expires_at   timestamptz NOT NULL DEFAULT now() + interval '30 days'
);
CREATE INDEX ilk_sifreler_agency_idx ON ilk_sifreler (agency_id);

-- Hesap silme talebi (acente hesabı; bireysel kendi siler).
CREATE TABLE deletion_requests (
    user_id     kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    user_name   text NOT NULL CHECK (char_length(user_name) <= 60),
    user_type   text NOT NULL,
    agency_id   kimlik REFERENCES agencies(id) ON DELETE SET NULL,
    login_id    text CHECK (char_length(login_id) <= 40),
    source      text NOT NULL DEFAULT 'app' CHECK (source IN ('app', 'web')),
    created_at  timestamptz NOT NULL DEFAULT now()
);

-- =============================================================================
-- 2. ACENTE VERİSİ: SEFER, OTEL, ODA, ETKİNLİK, DÖVİZ, DUYURU
-- =============================================================================

CREATE TABLE trips (
    id          kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id   kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    name        text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 160),
    location    text NOT NULL,              -- 'mekke' / 'medine' (orijinal metin korunur)
    start_date  timestamptz,
    end_date    timestamptz,
    note        text,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT trips_tarih CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date),
    UNIQUE (id, agency_id)
);
CREATE INDEX trips_agency_start_idx ON trips (agency_id, start_date);

CREATE TABLE hotels (
    id          kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id   kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    trip_id     kimlik REFERENCES trips(id) ON DELETE SET NULL,
    name        text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 160),
    address     text,
    city        text,
    phone       text,
    capacity    integer CHECK (capacity >= 0),
    lat         enlem,
    lng         boylam,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX hotels_agency_name_idx ON hotels (agency_id, name);
CREATE INDEX hotels_trip_idx        ON hotels (trip_id);

CREATE TABLE rooms (
    id           kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id    kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    hotel_id     kimlik NOT NULL REFERENCES hotels(id) ON DELETE CASCADE,
    room_number  text NOT NULL CHECK (char_length(room_number) BETWEEN 1 AND 40),
    capacity     integer CHECK (capacity >= 0),
    gender       text,
    note         text,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX rooms_agency_number_idx ON rooms (agency_id, room_number);
CREATE INDEX rooms_hotel_idx         ON rooms (hotel_id);

ALTER TABLE users
    ADD CONSTRAINT users_mekke_sefer_fk  FOREIGN KEY (mekke_seferi_id)  REFERENCES trips(id)  ON DELETE SET NULL,
    ADD CONSTRAINT users_medine_sefer_fk FOREIGN KEY (medine_seferi_id) REFERENCES trips(id)  ON DELETE SET NULL,
    ADD CONSTRAINT users_mekke_otel_fk   FOREIGN KEY (mekke_otel_id)    REFERENCES hotels(id) ON DELETE SET NULL,
    ADD CONSTRAINT users_medine_otel_fk  FOREIGN KEY (medine_otel_id)   REFERENCES hotels(id) ON DELETE SET NULL,
    ADD CONSTRAINT users_mekke_oda_fk    FOREIGN KEY (mekke_oda_id)     REFERENCES rooms(id)  ON DELETE SET NULL,
    ADD CONSTRAINT users_medine_oda_fk   FOREIGN KEY (medine_oda_id)    REFERENCES rooms(id)  ON DELETE SET NULL;

-- Etkinlik takvimi. trip_id NULL = acente geneli.
CREATE TABLE events (
    id           kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id    kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    trip_id      kimlik REFERENCES trips(id) ON DELETE CASCADE,
    title        text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 200),
    description  text,
    date         timestamptz NOT NULL,
    time         text,                      -- 'HH:MM' (orijinaldeki gibi metin)
    duration     text,
    created_by   kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX events_agency_date_idx ON events (agency_id, date);
CREATE INDEX events_trip_date_idx   ON events (trip_id, date);

CREATE TABLE currencies (
    id          kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id   kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    name        text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    value       numeric(14,4) NOT NULL CHECK (value >= 0),
    emoji       text,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (agency_id, name)
);

-- Duyurular. trip_id NULL = tüm acente; target_user_id = tek kişiye (eski user_token).
CREATE TABLE notifications (
    id              kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id       kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    trip_id         kimlik REFERENCES trips(id) ON DELETE CASCADE,
    target_user_id  kimlik REFERENCES users(id) ON DELETE CASCADE,
    title           text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 200),
    message         text NOT NULL CHECK (char_length(message) <= 4000),
    created_by      kimlik REFERENCES users(id) ON DELETE SET NULL,
    push_sent_at    timestamptz,
    created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notifications_agency_created_idx ON notifications (agency_id, created_at DESC);
CREATE INDEX notifications_trip_created_idx   ON notifications (trip_id, created_at DESC) WHERE trip_id IS NOT NULL;

-- Rehber/yönetici sefer ataması (Firestore id: <tripId>_<uid>).
CREATE TABLE trip_managers (
    id          kimlik PRIMARY KEY,
    trip_id     kimlik NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    user_id     kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    agency_id   kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    created_at  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (trip_id, user_id),
    -- Atama yalnız seferin kendi acentesinde (başka acente sabit kimlikle yetki doğuramaz).
    FOREIGN KEY (trip_id, agency_id) REFERENCES trips (id, agency_id) ON DELETE CASCADE
);
CREATE INDEX trip_managers_user_idx ON trip_managers (user_id);

-- Rehber ↔ hacı kişi bazlı atama (RTDB guide_assignments). users.rehber_uid ile birlikte tutulur.
CREATE TABLE guide_assignments (
    rehber_id   kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    haci_id     kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (rehber_id, haci_id),
    CHECK (rehber_id <> haci_id)
);
CREATE INDEX guide_assignments_haci_idx ON guide_assignments (haci_id);

-- =============================================================================
-- 3. ACENTEYE KATILIM, ACENTE GİRİŞİ, MERKEZ MESAJLARI
-- =============================================================================

CREATE TABLE agency_codes (
    code         text PRIMARY KEY CHECK (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
    agency_id    kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    agency_name  text NOT NULL CHECK (char_length(agency_name) <= 80),
    note         text NOT NULL DEFAULT '' CHECK (char_length(note) <= 60),
    created_by   kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at   timestamptz NOT NULL DEFAULT now(),
    expires_at   timestamptz NOT NULL,
    CHECK (expires_at > created_at AND expires_at <= created_at + interval '7 days')
);
CREATE INDEX agency_codes_agency_idx ON agency_codes (agency_id);

-- Bireysel kullanıcının acenteye katılım talebi (kullanıcı başına tek açık talep).
CREATE TABLE agency_link_requests (
    user_id          kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    agency_id        kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    agency_name      text,
    code             text NOT NULL,         -- kullanılan (artık silinmiş) kod
    code_note        text NOT NULL DEFAULT '',
    user_name        text NOT NULL CHECK (char_length(user_name) <= 60),
    email            text CHECK (char_length(email) <= 120),
    phone            text CHECK (char_length(phone) <= 30),
    provider         text CHECK (char_length(provider) <= 20),
    gender           text CHECK (char_length(gender) <= 20),
    birth_date       text CHECK (char_length(birth_date) <= 30),
    lang             text CHECK (char_length(lang) <= 5),
    account_created  timestamptz,
    created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX agency_link_requests_agency_idx ON agency_link_requests (agency_id, created_at);

-- Acentenin web giriş sayfası (herkese açık: ad + logo).
CREATE TABLE acente_girisleri (
    slug          text PRIMARY KEY CHECK (slug ~ '^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$'),
    agency_id     kimlik NOT NULL UNIQUE REFERENCES agencies(id) ON DELETE CASCADE,
    ad            text NOT NULL CHECK (char_length(ad) BETWEEN 2 AND 120),
    logo_file_id  kimlik REFERENCES files(id) ON DELETE SET NULL,
    aktif         boolean NOT NULL DEFAULT true,
    updated_by    kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at    timestamptz NOT NULL DEFAULT now()
);

-- Merkez ↔ acente mesajları.
CREATE TABLE agency_messages (
    id              kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    agency_id       kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    from_uid        kimlik REFERENCES users(id) ON DELETE SET NULL,
    from_name       text,
    from_side       text NOT NULL CHECK (from_side IN ('hq', 'agency')),
    title           text,
    body            text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 8000),
    broadcast_id    kimlik,                 -- toplu gönderimde ortak kimlik
    read_by_hq      boolean NOT NULL DEFAULT false,
    read_by_agency  boolean NOT NULL DEFAULT false,
    created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX agency_messages_agency_created_idx ON agency_messages (agency_id, created_at);

-- =============================================================================
-- 4. TELSİZ (LiveKit yayın durumu)
-- =============================================================================

-- id = <agencyId>_<tripId|all>. trip_id NULL = 'all'.
CREATE TABLE telsiz_broadcasts (
    id            kimlik PRIMARY KEY,
    agency_id     kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    trip_id       kimlik REFERENCES trips(id) ON DELETE CASCADE,
    live          boolean NOT NULL DEFAULT false,
    room          text,
    guide_id      kimlik REFERENCES users(id) ON DELETE SET NULL,
    guide_name    text,
    speaker_uid   kimlik REFERENCES users(id) ON DELETE SET NULL,
    speaker_name  text,
    started_at    timestamptz,
    updated_at    timestamptz NOT NULL DEFAULT now()
);
-- Acente + sefer başına tek yayın ('all' dahil). (NULLS NOT DISTINCT PG15 ister; ifade indeksi 14'te de çalışır.)
CREATE UNIQUE INDEX telsiz_broadcasts_uniq ON telsiz_broadcasts (agency_id, COALESCE(trip_id, 'all'));

CREATE TABLE telsiz_talk_requests (
    broadcast_id  kimlik NOT NULL REFERENCES telsiz_broadcasts(id) ON DELETE CASCADE,
    user_id       kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name          text NOT NULL CHECK (char_length(name) <= 80),
    requested_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (broadcast_id, user_id)
);

-- =============================================================================
-- 5. ESNAF: QR KODU, İŞLEM, KUPON, PUAN, DEĞERLENDİRME, HAK EDİŞ
-- =============================================================================

-- Kuponlar (id = kod, büyük harf). agency_id / shop_id NULL = 'all'.
CREATE TABLE coupons (
    id            text PRIMARY KEY CHECK (id ~ '^[A-Z0-9_-]{3,40}$'),
    title         text NOT NULL,
    description   text,
    type          text NOT NULL CHECK (type IN ('percent', 'amount')),
    value         numeric(12,2) NOT NULL CHECK (value > 0),
    min_spend     numeric(12,2) NOT NULL DEFAULT 0 CHECK (min_spend >= 0),
    max_discount  numeric(12,2) NOT NULL DEFAULT 0 CHECK (max_discount >= 0),  -- 0 = sınırsız
    max_uses      integer NOT NULL DEFAULT 0 CHECK (max_uses >= 0),            -- 0 = sınırsız
    used_count    integer NOT NULL DEFAULT 0 CHECK (used_count >= 0),
    agency_id     kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    shop_id       kimlik REFERENCES shops(id) ON DELETE CASCADE,
    active        boolean NOT NULL DEFAULT true,
    valid_from    timestamptz NOT NULL,
    valid_until   timestamptz NOT NULL,
    last_tx_id    kimlik,
    created_by    kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now(),
    CHECK (valid_until > valid_from),
    CHECK (type <> 'percent' OR value <= 100),
    CHECK (max_uses = 0 OR used_count <= max_uses)
);
CREATE INDEX coupons_active_agency_idx ON coupons (active, agency_id);

-- Misafirin esnafa gösterdiği tek kullanımlık QR kodu (3 dk geçerli).
CREATE TABLE shop_tokens (
    id                 kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    guest_uid          kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    agency_id          kimlik REFERENCES agencies(id) ON DELETE CASCADE,  -- NULL: paketli bireysel
    agency_name        text,
    guest_name         text,
    trip_name          text,
    coupon_id          text REFERENCES coupons(id) ON DELETE SET NULL,
    points_available   integer NOT NULL CHECK (points_available >= 0),
    used               boolean NOT NULL DEFAULT false,
    used_by_shop       kimlik REFERENCES shops(id) ON DELETE SET NULL,
    used_by_shop_name  text,
    used_at            timestamptz,
    created_at         timestamptz NOT NULL DEFAULT now(),
    expires_at         timestamptz NOT NULL DEFAULT now() + interval '3 minutes',
    CHECK (used = (used_at IS NOT NULL))
);
CREATE INDEX shop_tokens_guest_idx ON shop_tokens (guest_uid, created_at DESC);

-- Esnaftaki alışveriş. id = QR kodunun id'si (bir kod en fazla bir işlemde).
CREATE TABLE shop_transactions (
    id                  kimlik PRIMARY KEY REFERENCES shop_tokens(id) ON DELETE RESTRICT,
    shop_id             kimlik NOT NULL REFERENCES shops(id) ON DELETE RESTRICT,
    shop_name           text,
    shop_agency_id      kimlik REFERENCES agencies(id) ON DELETE SET NULL,  -- NULL = 'all' dükkan
    cashier_uid         kimlik NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    guest_uid           kimlik NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    guest_name          text,
    guest_agency_id     kimlik REFERENCES agencies(id) ON DELETE SET NULL,
    payment_method      text NOT NULL CHECK (payment_method IN ('nakit', 'kart', 'puan')),
    amount_gross        numeric(12,2) NOT NULL CHECK (amount_gross > 0 AND amount_gross <= 20000),
    discount_percent    numeric(5,2) NOT NULL DEFAULT 0,
    discount_amount     numeric(12,2) NOT NULL DEFAULT 0,
    commission_percent  numeric(5,2) NOT NULL DEFAULT 0,
    coupon_id           text REFERENCES coupons(id) ON DELETE RESTRICT,
    coupon_discount     numeric(12,2) NOT NULL DEFAULT 0 CHECK (coupon_discount >= 0),
    amount_net          numeric(12,2) NOT NULL CHECK (amount_net >= 0),
    points_spent        integer NOT NULL DEFAULT 0 CHECK (points_spent >= 0),
    points_earned       integer NOT NULL DEFAULT 0 CHECK (points_earned >= 0),
    note                text,
    status              text NOT NULL DEFAULT 'ok' CHECK (status IN ('ok', 'iptal')),
    cancel_reason       text,
    cancelled_at        timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    CHECK (amount_net <= amount_gross),
    CHECK ((coupon_id IS NULL) = (coupon_discount = 0)),
    CHECK ((status = 'iptal') = (cancelled_at IS NOT NULL))
);
CREATE INDEX shop_tx_shop_created_idx         ON shop_transactions (shop_id, created_at DESC);
CREATE INDEX shop_tx_guest_created_idx        ON shop_transactions (guest_uid, created_at DESC);
CREATE INDEX shop_tx_guest_agency_created_idx ON shop_transactions (guest_agency_id, created_at DESC);
CREATE INDEX shop_tx_shop_agency_created_idx  ON shop_transactions (shop_agency_id, created_at DESC);
CREATE INDEX shop_tx_status_created_idx       ON shop_transactions (status, created_at);

-- Kupon kullanımı: misafir başına tek kullanım.
CREATE TABLE coupon_redemptions (
    coupon_id   text NOT NULL REFERENCES coupons(id) ON DELETE CASCADE,
    guest_uid   kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tx_id       kimlik NOT NULL UNIQUE REFERENCES shop_transactions(id) ON DELETE CASCADE,
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (coupon_id, guest_uid)
);

-- Elle puan hareketi. Geri alma: ters işaretli yeni kayıt (reverts_id) + asılda reverted.
CREATE TABLE point_adjustments (
    id               kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    guest_uid        kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    guest_name       text,
    guest_agency_id  kimlik REFERENCES agencies(id) ON DELETE SET NULL,
    points           integer NOT NULL CHECK (points <> 0 AND points BETWEEN -100000 AND 100000),
    reason           text,
    batch_id         kimlik,
    reverts_id       kimlik REFERENCES point_adjustments(id) ON DELETE SET NULL,
    reverted         boolean NOT NULL DEFAULT false,
    reverted_by_id   kimlik REFERENCES point_adjustments(id) ON DELETE SET NULL,
    reverted_at      timestamptz,
    created_by       kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX point_adjustments_guest_idx ON point_adjustments (guest_uid, created_at DESC);

-- Değerlendirme/şikâyet: alışveriş başına bir kez.
CREATE TABLE shop_reviews (
    tx_id            kimlik PRIMARY KEY REFERENCES shop_transactions(id) ON DELETE CASCADE,
    shop_id          kimlik NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
    guest_uid        kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    guest_agency_id  kimlik REFERENCES agencies(id) ON DELETE SET NULL,
    rating           smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment          text CHECK (char_length(comment) <= 500),
    complaint        boolean NOT NULL DEFAULT false,
    created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX shop_reviews_shop_idx ON shop_reviews (shop_id, created_at DESC);

-- Hak ediş dönemleri (eski id: <shopId>_<YYYY-MM>).
CREATE TABLE settlements (
    id                      kimlik PRIMARY KEY,
    shop_id                 kimlik NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
    shop_name               text,
    shop_agency_id          kimlik REFERENCES agencies(id) ON DELETE SET NULL,
    period                  text NOT NULL CHECK (period ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
    period_from             timestamptz,
    period_to               timestamptz,
    tx_count                integer NOT NULL DEFAULT 0,
    gross                   numeric(14,2) NOT NULL DEFAULT 0,
    net                     numeric(14,2) NOT NULL DEFAULT 0,
    discount_total          numeric(14,2) NOT NULL DEFAULT 0,
    coupon_total            numeric(14,2) NOT NULL DEFAULT 0,
    commission_total        numeric(14,2) NOT NULL DEFAULT 0,
    platform_share_percent  numeric(5,2) NOT NULL DEFAULT 0,
    platform_share          numeric(14,2) NOT NULL DEFAULT 0,
    agency_share            numeric(14,2) NOT NULL DEFAULT 0,
    status                  text NOT NULL DEFAULT 'acik' ,
    note                    text,
    paid_at                 timestamptz,
    paid_by                 kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at              timestamptz NOT NULL DEFAULT now(),
    UNIQUE (shop_id, period)
);

-- Puan bakiyesi = alışveriş puanları (ok) + elle hareketler.
CREATE VIEW v_puan_bakiye AS
SELECT u.id AS guest_uid,
       COALESCE((SELECT sum(t.points_earned - t.points_spent) FROM shop_transactions t
                 WHERE t.guest_uid = u.id AND t.status = 'ok'), 0)
     + COALESCE((SELECT sum(p.points) FROM point_adjustments p WHERE p.guest_uid = u.id), 0) AS bakiye
FROM users u
WHERE u.user_type = 'misafir';

-- Risk alarmı incelemeleri (alarm id'si istemcide/serviste üretilir).
CREATE TABLE risk_reviews (
    alarm_id          text PRIMARY KEY CHECK (char_length(alarm_id) BETWEEN 1 AND 200),
    alarm_type        text NOT NULL,
    severity          text,
    source            text,
    status            text NOT NULL,
    note              text,
    details           jsonb NOT NULL DEFAULT '{}'::jsonb,  -- alarm türüne göre değişen bağlam
    reviewed_by       kimlik REFERENCES users(id) ON DELETE SET NULL,
    reviewed_by_name  text,
    reviewed_at       timestamptz NOT NULL DEFAULT now()
);

-- =============================================================================
-- 6. BİREYSEL PAKETLER, MAĞAZA SATIN ALMALARI
-- =============================================================================

CREATE TABLE paketler (
    id           text PRIMARY KEY CHECK (id IN ('ucretsiz', 'umre', 'aile', 'full')),
    sira         integer NOT NULL,
    aktif        boolean NOT NULL DEFAULT true,
    ad           jsonb NOT NULL,            -- {tr,en,ar}
    rozet        jsonb,
    sure_metni   jsonb,
    fiyat        numeric(12,2) NOT NULL CHECK (fiyat >= 0),
    para         text NOT NULL CHECK (para IN ('TRY', 'USD')),
    sure_gun     integer CHECK (sure_gun >= 0),
    kisi         integer CHECK (kisi >= 0),
    maddeler     jsonb NOT NULL CHECK (jsonb_typeof(maddeler) = 'array'
                                       AND jsonb_array_length(maddeler) BETWEEN 1 AND 12),
    magaza_urun  jsonb,                     -- {android: '<ürün>', ios: '<ürün>'}
    updated_by   kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE entitlements (
    user_id       kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    paket         text NOT NULL CHECK (paket IN ('umre', 'aile', 'full')),
    status        text NOT NULL CHECK (status IN ('active', 'pending_approval', 'expired', 'revoked')),
    paid_until    timestamptz NOT NULL,
    source        text NOT NULL CHECK (source IN ('google_play', 'app_store', 'request', 'admin', 'demo')),
    -- Full Umre planı (mekke/medine otel ve tarihleri): değişken yapı.
    plan          jsonb,
    approved_by   kimlik REFERENCES users(id) ON DELETE SET NULL,
    approved_at   timestamptz,
    updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX entitlements_status_idx ON entitlements (status, paid_until);

-- Mağaza satın alma kayıtları (aynı satın alma iki kez kullanılmasın). Yalnız sunucu yazar.
CREATE TABLE purchases (
    id              text PRIMARY KEY,       -- sha256(platform|purchaseToken / transactionId)
    user_id         kimlik REFERENCES users(id) ON DELETE SET NULL,
    platform        text NOT NULL CHECK (platform IN ('google_play', 'app_store')),
    product_id      text NOT NULL,
    order_id        text,
    paket           text NOT NULL CHECK (paket IN ('umre', 'aile', 'full')),
    purchased_at    timestamptz,
    expires_at      timestamptz,
    raw             jsonb NOT NULL DEFAULT '{}'::jsonb,  -- mağaza doğrulama yanıtı (denetim)
    created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX purchases_user_idx ON purchases (user_id);

-- =============================================================================
-- 7. AİLE TAKİBİ (paylaşım bağlantısı)
-- =============================================================================

-- id = sha256(token) küçük hex; token sunucuda saklanmaz. RTDB tracking_public birleşti:
-- pub_* sütunları bağlantıyı açan ziyaretçiye gösterilen (gerekirse yaklaşık) son konum.
CREATE TABLE tracking_links (
    hash            text PRIMARY KEY CHECK (hash ~ '^[0-9a-f]{64}$'),
    owner_uid       kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    kind            text NOT NULL CHECK (kind IN ('bireysel', 'acente')),
    agency_id       kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    label           text NOT NULL CHECK (char_length(label) BETWEEN 1 AND 30),
    approx          boolean NOT NULL DEFAULT false,
    hidden_until    timestamptz,
    revoked         boolean NOT NULL DEFAULT false,
    created_at      timestamptz NOT NULL DEFAULT now(),
    expires_at      timestamptz NOT NULL,
    pub_name        text CHECK (char_length(pub_name) <= 40),
    pub_lat         enlem,
    pub_lng         boylam,
    pub_accuracy    double precision CHECK (pub_accuracy >= 0),
    pub_updated_at  timestamptz,
    CHECK (expires_at <= created_at + interval '30 days'),
    CHECK ((kind = 'acente') = (agency_id IS NOT NULL)),
    CHECK (NOT approx OR pub_accuracy IS NULL OR pub_accuracy >= 1500),
    CHECK ((pub_lat IS NULL) = (pub_lng IS NULL))
);
CREATE INDEX tracking_links_owner_idx ON tracking_links (owner_uid);

CREATE TABLE tracking_link_views (
    hash         text NOT NULL REFERENCES tracking_links(hash) ON DELETE CASCADE,
    visitor_key  text NOT NULL CHECK (char_length(visitor_key) BETWEEN 8 AND 64),
    device       text,
    count        integer NOT NULL DEFAULT 1 CHECK (count >= 1),
    first_at     timestamptz NOT NULL DEFAULT now(),
    last_at      timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (hash, visitor_key)
);

-- =============================================================================
-- 8. KONUM (RTDB locations / personal_locations)
-- =============================================================================

-- Kullanıcı başına SON konum (sık güncellenir: UPSERT; fillfactor HOT güncelleme için düşük).
CREATE TABLE user_locations (
    user_id      kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    agency_id    kimlik REFERENCES agencies(id) ON DELETE CASCADE,  -- NULL = kişisel (bireysel)
    user_name    text CHECK (char_length(user_name) <= 100),
    latitude     enlem NOT NULL,
    longitude    boylam NOT NULL,
    accuracy     double precision CHECK (accuracy >= 0),
    recorded_at  timestamptz NOT NULL,      -- cihaz zamanı (RTDB timestamp)
    received_at  timestamptz NOT NULL DEFAULT now(),
    CHECK (recorded_at <= received_at + interval '5 minutes')
) WITH (fillfactor = 70);
CREATE INDEX user_locations_agency_idx ON user_locations (agency_id, received_at DESC);

-- İsteğe bağlı geçmiş (harita izi, SOS sonrası inceleme). Saklama: 7 gün (bin/cleanup.php).
CREATE TABLE location_history (
    id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id      kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    agency_id    kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    latitude     enlem NOT NULL,
    longitude    boylam NOT NULL,
    accuracy     double precision,
    recorded_at  timestamptz NOT NULL
);
CREATE INDEX location_history_user_time_idx ON location_history (user_id, recorded_at DESC);
CREATE INDEX location_history_time_brin     ON location_history USING brin (recorded_at);

-- =============================================================================
-- 9. SOS
-- =============================================================================

CREATE TABLE sos_alerts (
    id                kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,  -- mesh: 'sos_' || mesh_id
    uid               kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    agency_id         kimlik NOT NULL REFERENCES agencies(id) ON DELETE CASCADE,
    user_name         text CHECK (char_length(user_name) <= 100),
    user_tel          text CHECK (char_length(user_tel) <= 30),
    trip_id           kimlik REFERENCES trips(id) ON DELETE SET NULL,
    trip_name         text CHECK (char_length(trip_name) <= 150),
    hotel_name        text CHECK (char_length(hotel_name) <= 150),
    status            text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'resolved')),
    sos_type          text CHECK (sos_type IN ('lost', 'health', 'separated', 'unsafe', 'other')),
    battery           smallint CHECK (battery BETWEEN 0 AND 100),
    mesh_id           text UNIQUE CHECK (mesh_id ~ '^[0-9a-f]{16}$'),
    latitude          enlem,
    longitude         boylam,
    accuracy          double precision CHECK (accuracy >= 0),
    location_at       timestamptz,
    relayed_by        kimlik REFERENCES users(id) ON DELETE SET NULL,
    relayed_by_name   text CHECK (char_length(relayed_by_name) <= 100),
    acked_by          kimlik REFERENCES users(id) ON DELETE SET NULL,
    acked_by_name     text CHECK (char_length(acked_by_name) <= 100),
    acked_at          timestamptz,
    resolved_by       kimlik REFERENCES users(id) ON DELETE SET NULL,
    resolved_by_name  text CHECK (char_length(resolved_by_name) <= 100),
    resolved_at       timestamptz,
    resolution        text CHECK (resolution IN ('found', 'cancelled', 'resolved')),
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),
    CHECK ((latitude IS NULL) = (longitude IS NULL)),
    CHECK (mesh_id IS NULL OR id = 'sos_' || mesh_id),
    CHECK ((status = 'resolved') = (resolved_at IS NOT NULL AND resolution IS NOT NULL))
);
CREATE INDEX sos_agency_status_idx ON sos_alerts (agency_id, status, created_at DESC);
CREATE INDEX sos_trip_idx          ON sos_alerts (trip_id, created_at DESC);
CREATE INDEX sos_uid_idx           ON sos_alerts (uid, created_at DESC);
-- Kişi başına en fazla bir aktif uyarı.
CREATE UNIQUE INDEX sos_one_active_per_user ON sos_alerts (uid) WHERE status = 'active';

-- Acentenin SOS anahtarı (base64 32 bayt). İlk açan kazanır; değişmez.
CREATE TABLE agency_secrets (
    agency_id   kimlik PRIMARY KEY REFERENCES agencies(id) ON DELETE CASCADE,
    sos_key     text NOT NULL CHECK (char_length(sos_key) = 44),
    created_by  kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);

-- Çevrimdışı SOS aktarma kutusu (RTDB sos_relay/{tag}/{pid}). p = şifreli paket (opak).
CREATE TABLE sos_relay (
    tag     text NOT NULL CHECK (tag ~ '^[0-9a-f]{16}$'),
    pid     text NOT NULL CHECK (pid ~ '^[0-9a-f]{24}$'),
    p       text NOT NULL CHECK (char_length(p) BETWEEN 60 AND 400),
    at      timestamptz NOT NULL DEFAULT now(),
    by_uid  kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    PRIMARY KEY (tag, pid)
);
CREATE INDEX sos_relay_at_idx ON sos_relay (tag, at);

-- SOS açık anahtarları (RTDB sos_pubs/{uid}).
CREATE TABLE sos_pubs (
    user_id     kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    pub         text NOT NULL CHECK (pub ~ '^[A-Za-z0-9_-]{43}$'),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- =============================================================================
-- 10. TOPLU HATİM
-- =============================================================================

CREATE TABLE hatim_groups (
    id            kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name          text NOT NULL CHECK (char_length(name) BETWEEN 3 AND 60),
    niyet         text NOT NULL DEFAULT '' CHECK (char_length(niyet) <= 300),
    type          text,
    unit          text NOT NULL CHECK (unit IN ('cuz', 'sayfa')),
    total         smallint NOT NULL CHECK (total BETWEEN 1 AND 604),
    round         integer NOT NULL DEFAULT 1 CHECK (round >= 1),
    done_count    integer NOT NULL DEFAULT 0 CHECK (done_count >= 0),
    status        text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed')),
    is_public     boolean NOT NULL DEFAULT false,
    agency_id     kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    owner_uid     kimlik REFERENCES users(id) ON DELETE SET NULL,
    owner_name    text,
    deadline      timestamptz,
    member_count  integer NOT NULL DEFAULT 0 CHECK (member_count >= 0),
    -- Son olay (akış satırı): {type, uid, name, unit, round, at}. Sunucu yazar.
    last_event    jsonb,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now(),
    completed_at  timestamptz,
    CHECK (done_count <= total),
    CHECK (unit <> 'cuz' OR total = 30)
);
CREATE INDEX hatim_groups_public_idx ON hatim_groups (is_public, updated_at DESC);
CREATE INDEX hatim_groups_agency_idx ON hatim_groups (agency_id, updated_at DESC);
CREATE INDEX hatim_groups_owner_idx  ON hatim_groups (owner_uid, created_at DESC);  -- oluşturma hız sınırı

-- Üyeler (Firestore members[] + holds{uid:n} normalleştirildi).
CREATE TABLE hatim_members (
    group_id   kimlik NOT NULL REFERENCES hatim_groups(id) ON DELETE CASCADE,
    user_id    kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    holds      smallint NOT NULL DEFAULT 0 CHECK (holds >= 0 AND holds <= 20),  -- elindeki alınmış parça
    kicked     boolean NOT NULL DEFAULT false,
    joined_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (group_id, user_id)
);
CREATE INDEX hatim_members_user_idx ON hatim_members (user_id);

-- Parçalar: (grup, tur, n) tekil => bir parça iki kişiye verilemez, bitmiş parça bir kez sayılır.
CREATE TABLE hatim_parts (
    group_id  kimlik NOT NULL REFERENCES hatim_groups(id) ON DELETE CASCADE,
    round     integer NOT NULL CHECK (round >= 1),
    n         smallint NOT NULL CHECK (n BETWEEN 1 AND 604),
    uid       kimlik REFERENCES users(id) ON DELETE SET NULL,
    name      text,
    status    text NOT NULL CHECK (status IN ('taken', 'done')),
    taken_at  timestamptz NOT NULL DEFAULT now(),
    done_at   timestamptz,
    PRIMARY KEY (group_id, round, n),
    CHECK ((status = 'done') = (done_at IS NOT NULL)),
    CHECK (done_at IS NULL OR done_at >= taken_at + interval '60 seconds')
);
CREATE INDEX hatim_parts_uid_idx ON hatim_parts (uid) WHERE status = 'taken';

-- =============================================================================
-- 11. ARKADAŞLIK VE MESAJLAŞMA
-- =============================================================================

-- Arkadaş kodu (8 karakter; kullanıcı başına bir etkin kod).
CREATE TABLE arkadas_kodlari (
    kod          text PRIMARY KEY CHECK (kod ~ '^[A-HJKMNP-Z2-9]{8}$'),
    uid          kimlik NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    ad           text NOT NULL CHECK (char_length(ad) BETWEEN 1 AND 80),
    olusturuldu  timestamptz NOT NULL DEFAULT now()
);

-- Arkadaşlık: id = 'fr_' || uye_a || '_' || uye_b, uye_a < uye_b (sıralı çift).
-- Flutter: lib/features/mesajlar/data/arkadas_backend.dart (Firestore modeli arkadasliklar/fr_<a>_<b>).
-- ad_a/ad_b: istek anındaki ad (Firestore 'adlar' haritası; kural, istekteki adın koddaki adla
-- aynı olmasını ister). Güncel ad users.user_name ile JOIN edilerek gösterilebilir.
CREATE TABLE arkadasliklar (
    id           kimlik PRIMARY KEY,
    uye_a        kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    uye_b        kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    ad_a         text NOT NULL CHECK (char_length(ad_a) BETWEEN 1 AND 80),
    ad_b         text NOT NULL CHECK (char_length(ad_b) BETWEEN 1 AND 80),
    isteyen      kimlik NOT NULL,
    kod          text NOT NULL,
    durum        text NOT NULL DEFAULT 'bekliyor' CHECK (durum IN ('bekliyor', 'kabul')),
    olusturuldu  timestamptz NOT NULL DEFAULT now(),
    guncellendi  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (uye_a, uye_b),
    CHECK (uye_a < uye_b),
    CHECK (isteyen IN (uye_a, uye_b)),
    CHECK (id = 'fr_' || uye_a || '_' || uye_b)
);
CREATE INDEX arkadasliklar_b_idx ON arkadasliklar (uye_b);

-- Sohbetler: grup (id 'ag_<acente>'), dm (id 'dm_<a>_<b>', aynı acente), arkadas (id 'ar_<a>_<b>').
CREATE TABLE sohbetler (
    id                  kimlik PRIMARY KEY,
    tur                 text NOT NULL CHECK (tur IN ('grup', 'dm', 'arkadas')),
    agency_id           kimlik REFERENCES agencies(id) ON DELETE CASCADE,
    son_mesaj_metin     text NOT NULL DEFAULT '' CHECK (char_length(son_mesaj_metin) <= 300),
    son_mesaj_gonderen  kimlik,
    son_mesaj_seq       bigint,
    guncellendi         timestamptz NOT NULL DEFAULT now(),
    olusturuldu         timestamptz NOT NULL DEFAULT now(),
    CHECK ((tur = 'arkadas') = (agency_id IS NULL)),
    CHECK (tur <> 'grup' OR id = 'ag_' || agency_id)
);
CREATE INDEX sohbetler_agency_idx ON sohbetler (agency_id, guncellendi DESC);

-- Üyeler + okundu. dm/arkadas: tam 2 satır (API yazar). grup: üyelik acenteden gelir;
-- satır yalnız okundu bilgisi için ilk okumada oluşturulur.
CREATE TABLE sohbet_uyeleri (
    sohbet_id   kimlik NOT NULL REFERENCES sohbetler(id) ON DELETE CASCADE,
    user_id     kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    ad          text CHECK (char_length(ad) <= 80),
    okundu_at   timestamptz,
    okundu_seq  bigint,
    sessiz      boolean NOT NULL DEFAULT false,
    katildi_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (sohbet_id, user_id)
);
CREATE INDEX sohbet_uyeleri_user_idx ON sohbet_uyeleri (user_id);

CREATE TABLE mesajlar (
    seq          bigint GENERATED ALWAYS AS IDENTITY,  -- sıralama ve "since" imleci
    id           kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    sohbet_id    kimlik NOT NULL REFERENCES sohbetler(id) ON DELETE CASCADE,
    gonderen     kimlik REFERENCES users(id) ON DELETE SET NULL,
    gonderen_ad  text NOT NULL CHECK (char_length(gonderen_ad) <= 80),
    tur          text NOT NULL CHECK (tur IN ('yazi', 'konum')),
    metin        text NOT NULL CHECK (char_length(metin) BETWEEN 1 AND 2000),
    lat          enlem,
    lng          boylam,
    zaman        timestamptz NOT NULL DEFAULT now(),
    silindi_at   timestamptz,
    UNIQUE (seq),
    CHECK (tur <> 'konum' OR (lat IS NOT NULL AND lng IS NOT NULL))
);
-- seq zamanla aynı sırada artar; (sohbet_id, zaman DESC) yerine imleç için seq kullanılır.
CREATE INDEX mesajlar_sohbet_seq_idx ON mesajlar (sohbet_id, seq DESC);

-- --- Uçtan uca şifreli Arkadaş Takibi (RTDB friend_*). Sunucu içeriği GÖREMEZ; yalnız posta kutusu.
CREATE TABLE friend_invites (
    owner_uid   kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    invite_id   text NOT NULL CHECK (invite_id ~ '^[A-Za-z0-9_-]{8,32}$'),
    secret      text NOT NULL CHECK (char_length(secret) BETWEEN 16 AND 64),
    used_by     kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at  timestamptz NOT NULL DEFAULT now(),
    expires_at  timestamptz NOT NULL,
    PRIMARY KEY (owner_uid, invite_id),
    CHECK (expires_at <= created_at + interval '1 day')
);

CREATE TABLE friend_codes (
    code        text PRIMARY KEY CHECK (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
    owner_uid   kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    invite_id   text NOT NULL,
    name        text NOT NULL CHECK (char_length(name) <= 60),
    pub         text NOT NULL CHECK (char_length(pub) BETWEEN 1 AND 64),
    secret      text NOT NULL CHECK (char_length(secret) BETWEEN 16 AND 64),
    expires_at  timestamptz NOT NULL,
    FOREIGN KEY (owner_uid, invite_id) REFERENCES friend_invites (owner_uid, invite_id) ON DELETE CASCADE
);

CREATE TABLE friend_requests (
    owner_uid      kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    requester_uid  kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    invite_id      text NOT NULL,
    name           text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 60),
    pub            text NOT NULL CHECK (char_length(pub) BETWEEN 40 AND 64),
    created_at     timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_uid, requester_uid),
    CHECK (owner_uid <> requester_uid)
);

-- Yönlü bağ: owner -> friend (owner, friend'e konum gönderebilir).
CREATE TABLE friend_links (
    owner_uid   kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    friend_uid  kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_uid, friend_uid),
    CHECK (owner_uid <> friend_uid)
);
CREATE INDEX friend_links_friend_idx ON friend_links (friend_uid);

-- Gönderenin alıcıya şifreli oturum anahtarı paketi.
CREATE TABLE friend_keys (
    recipient_uid  kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    sender_uid     kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    p              text NOT NULL CHECK (char_length(p) BETWEEN 1 AND 700),
    updated_at     timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (recipient_uid, sender_uid)
);

-- Kişinin son şifreli konum paketi (arkadaşları okur).
CREATE TABLE friend_fixes (
    user_id  kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    p        text NOT NULL CHECK (char_length(p) BETWEEN 1 AND 400),
    t        timestamptz NOT NULL DEFAULT now()
);

-- Şifreli mesaj kutusu (alıcı okuyunca siler).
CREATE TABLE friend_msgs (
    recipient_uid  kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    msg_id         text NOT NULL CHECK (msg_id ~ '^[A-Za-z0-9_-]{8,40}$'),
    from_uid       kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    p              text NOT NULL CHECK (char_length(p) BETWEEN 1 AND 1400),
    u              boolean,
    t              timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (recipient_uid, msg_id)
);
CREATE INDEX friend_msgs_t_idx ON friend_msgs (recipient_uid, t);

-- =============================================================================
-- 12. PUSH BİLDİRİM VE GERÇEK ZAMAN
-- =============================================================================

-- Cihaz jetonları (users.fcm_token yerine; kişi başına birden çok cihaz).
CREATE TABLE push_devices (
    id            kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id       kimlik REFERENCES users(id) ON DELETE CASCADE,   -- girişsiz cihaz NULL olabilir
    platform      text NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
    -- fcm: FCM HTTP v1 (yalnız taşıyıcı); apns: doğrudan APNs; unifiedpush: ntfy uç noktası.
    provider      text NOT NULL CHECK (provider IN ('fcm', 'apns', 'unifiedpush')),
    token         text NOT NULL CHECK (char_length(token) BETWEEN 8 AND 4096),  -- jeton ya da UP endpoint
    app_version   text,
    locale        text CHECK (char_length(locale) <= 10),
    created_at    timestamptz NOT NULL DEFAULT now(),
    last_seen_at  timestamptz NOT NULL DEFAULT now(),
    disabled_at   timestamptz,               -- sağlayıcı "geçersiz jeton" dediğinde
    fail_count    integer NOT NULL DEFAULT 0,
    UNIQUE (provider, token)
);
CREATE INDEX push_devices_user_idx ON push_devices (user_id) WHERE disabled_at IS NULL;

-- Konu abonelikleri: agency_<id>, trip_<id> ... Sunucu, kullanıcının acente/sefer
-- atamasından TÜRETİR (NotificationTopicService.topicsFor ile aynı kural); tablo
-- gönderimde hızlı hedefleme ve isteğe bağlı ek konular için.
CREATE TABLE push_topic_subscriptions (
    device_id   kimlik NOT NULL REFERENCES push_devices(id) ON DELETE CASCADE,
    topic       text NOT NULL CHECK (topic ~ '^[A-Za-z0-9_.~%-]{1,900}$'),
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (device_id, topic)
);
CREATE INDEX push_topic_idx ON push_topic_subscriptions (topic);

-- Gönderim kuyruğu: API kaydı yazar, cron (bin/push_gonder.php, her dakika) gönderir.
CREATE TABLE push_outbox (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    target_kind   text NOT NULL CHECK (target_kind IN ('topic', 'condition', 'user', 'device')),
    target        text NOT NULL,             -- konu adı, koşul ifadesi, uid ya da cihaz id
    title         text NOT NULL CHECK (char_length(title) <= 200),
    body          text NOT NULL CHECK (char_length(body) <= 4000),
    data          jsonb NOT NULL DEFAULT '{}'::jsonb,  -- {tur, ref_id, ...} uygulamanın yönlendirmesi
    priority      text NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal', 'high')),
    status        text NOT NULL DEFAULT 'bekliyor' CHECK (status IN ('bekliyor', 'gonderiliyor', 'gonderildi', 'hata')),
    attempts      smallint NOT NULL DEFAULT 0,
    last_error    text,
    created_by    kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at    timestamptz NOT NULL DEFAULT now(),
    not_before    timestamptz NOT NULL DEFAULT now(),
    sent_at       timestamptz
);
CREATE INDEX push_outbox_pending_idx ON push_outbox (not_before) WHERE status IN ('bekliyor', 'hata');

-- Gerçek zaman olay günlüğü: her değişiklik bir satır; istemci "since=<seq>" ile uzun
-- yoklama (long-poll) / SSE yapar; ayrıca NOTIFY ile isteğe bağlı WebSocket köprüsüne iletilir.
-- kanal örnekleri: 'agency:<id>', 'trip:<id>', 'user:<uid>', 'sohbet:<id>', 'hatim:<id>', 'sos:<agency>'.
CREATE TABLE rt_events (
    seq         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    kanal       text NOT NULL CHECK (char_length(kanal) <= 200),
    tur         text NOT NULL CHECK (char_length(tur) <= 60),   -- ör. 'notification.created'
    ref_id      text,
    payload     jsonb NOT NULL DEFAULT '{}'::jsonb,              -- küçük özet; tam veri REST'ten
    created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX rt_events_kanal_seq_idx ON rt_events (kanal, seq);
CREATE INDEX rt_events_time_brin     ON rt_events USING brin (created_at);

CREATE OR REPLACE FUNCTION rt_events_notify() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    -- 8000 bayt NOTIFY sınırı: yük gönderilmez, yalnız kanal ve seq.
    PERFORM pg_notify('rt', json_build_object('k', NEW.kanal, 's', NEW.seq, 't', NEW.tur)::text);
    RETURN NEW;
END;
$$;
CREATE TRIGGER rt_events_notify_trg AFTER INSERT ON rt_events
    FOR EACH ROW EXECUTE FUNCTION rt_events_notify();

-- =============================================================================
-- 13. İÇERİK: EZAN VAKİTLERİ, GENEL İÇERİK, CAMİ, SİTE, REHBER MEKANLARI
-- =============================================================================

-- mekke_prayer_times / medine_prayer_times birleşti.
CREATE TABLE prayer_times (
    city    text NOT NULL CHECK (city IN ('mekke', 'medine')),
    day     date NOT NULL,
    gun     text,                            -- haftanın günü (Türkçe)
    hicri   text,
    imsak   text NOT NULL CHECK (imsak  ~ '^[0-2][0-9]:[0-5][0-9]$'),
    gunes   text NOT NULL CHECK (gunes  ~ '^[0-2][0-9]:[0-5][0-9]$'),
    ogle    text NOT NULL CHECK (ogle   ~ '^[0-2][0-9]:[0-5][0-9]$'),
    ikindi  text NOT NULL CHECK (ikindi ~ '^[0-2][0-9]:[0-5][0-9]$'),
    aksam   text NOT NULL CHECK (aksam  ~ '^[0-2][0-9]:[0-5][0-9]$'),
    yatsi   text NOT NULL CHECK (yatsi  ~ '^[0-2][0-9]:[0-5][0-9]$'),
    PRIMARY KEY (city, day)
);

-- content/{doc} (cuma, canli, ...): belge yapısı türden türe değişir => JSONB.
CREATE TABLE content_docs (
    path        text PRIMARY KEY CHECK (path ~ '^[a-z0-9_/-]{1,200}$'),
    data        jsonb NOT NULL,
    updated_by  kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE cami_bilgileri (
    cami_id            text PRIMARY KEY CHECK (char_length(cami_id) <= 40),
    cami_adi           text CHECK (char_length(cami_adi) <= 200),
    lat                enlem NOT NULL,
    lng                boylam NOT NULL,
    vakif_adi          text CHECK (char_length(vakif_adi) <= 120),
    vakif_telefon      text CHECK (char_length(vakif_telefon) <= 20),
    vakif_iban         text CHECK (char_length(vakif_iban) <= 34),
    vakif_web          text CHECK (char_length(vakif_web) <= 200),
    otopark_bilgi      text CHECK (char_length(otopark_bilgi) <= 300),
    kuran_kursu_bilgi  text CHECK (char_length(kuran_kursu_bilgi) <= 300),
    genclik_bilgi      text CHECK (char_length(genclik_bilgi) <= 300),
    kutuphane_bilgi    text CHECK (char_length(kutuphane_bilgi) <= 300),
    aciklama           text CHECK (char_length(aciklama) <= 1000),
    ozellikler         jsonb NOT NULL DEFAULT '{}'::jsonb,  -- en çok 10 bayrak (API denetler)
    updated_by         kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at         timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE cami_bilgi_onerileri (
    id                 kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    cami_id            text NOT NULL CHECK (char_length(cami_id) <= 40),
    cami_adi           text CHECK (char_length(cami_adi) <= 200),
    lat                enlem NOT NULL,
    lng                boylam NOT NULL,
    vakif_adi          text CHECK (char_length(vakif_adi) <= 120),
    vakif_telefon      text CHECK (char_length(vakif_telefon) <= 20),
    vakif_iban         text CHECK (char_length(vakif_iban) <= 34),
    vakif_web          text CHECK (char_length(vakif_web) <= 200),
    otopark_bilgi      text CHECK (char_length(otopark_bilgi) <= 300),
    kuran_kursu_bilgi  text CHECK (char_length(kuran_kursu_bilgi) <= 300),
    genclik_bilgi      text CHECK (char_length(genclik_bilgi) <= 300),
    kutuphane_bilgi    text CHECK (char_length(kutuphane_bilgi) <= 300),
    aciklama           text CHECK (char_length(aciklama) <= 1000),
    ozellikler         jsonb NOT NULL DEFAULT '{}'::jsonb,
    uid                kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at         timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cami_oneri_cami_idx ON cami_bilgi_onerileri (cami_id, created_at DESC);

-- Web sitesi metinleri (sayfa başına çok dilli harita).
CREATE TABLE site_icerik (
    sayfa          text PRIMARY KEY CHECK (sayfa ~ '^[a-z0-9_-]{1,80}$'),
    tr             jsonb,
    en             jsonb,
    ar             jsonb,
    notu           text CHECK (char_length(notu) <= 1000),
    istendi_at     timestamptz,
    istendi_by_ad  text,
    updated_by     kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_by_ad  text,
    updated_at     timestamptz NOT NULL DEFAULT now()
);

-- Gezilecek yerler (rehber_mekanlar): 'veri' içerik şeması çok dilli ve değişken => JSONB.
CREATE TABLE rehber_mekanlar (
    id             text PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9_]{1,58}[a-z0-9]$'),
    veri           jsonb NOT NULL DEFAULT '{}'::jsonb,
    durum          text NOT NULL DEFAULT 'aktif' CHECK (durum IN ('aktif', 'gizli')),
    yeni           boolean NOT NULL DEFAULT false,
    sira           integer CHECK (sira BETWEEN 1 AND 9999),
    gorsel_id      text,
    gorsel_kaldir  boolean NOT NULL DEFAULT false,
    gorsel_yazar   text CHECK (char_length(gorsel_yazar) <= 120),
    updated_by     kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_by_ad  text,
    updated_at     timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE rehber_gorseller (
    id             text PRIMARY KEY CHECK (id ~ '^[A-Za-z0-9_-]{6,64}$'),
    mekan_id       text NOT NULL REFERENCES rehber_mekanlar(id) ON DELETE CASCADE,
    file_id        kimlik NOT NULL REFERENCES files(id) ON DELETE RESTRICT,
    en             integer NOT NULL CHECK (en > 0),
    boy            integer NOT NULL CHECK (boy > 0),
    updated_by     kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_by_ad  text,
    updated_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX rehber_gorseller_mekan_idx ON rehber_gorseller (mekan_id);

CREATE TABLE rehber_ai_istekleri (
    id           kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    ad           text NOT NULL CHECK (char_length(ad) BETWEEN 2 AND 120),
    ipucu        text NOT NULL DEFAULT '' CHECK (char_length(ipucu) <= 500),
    durum        text NOT NULL DEFAULT 'bekliyor',
    hata         text NOT NULL DEFAULT '',
    isteyen_uid  kimlik REFERENCES users(id) ON DELETE SET NULL,
    isteyen_ad   text,
    created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE rehber_notlari (
    id             kimlik PRIMARY KEY,
    notu           text NOT NULL CHECK (char_length(notu) <= 4000),
    updated_by     kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_by_ad  text,
    updated_at     timestamptz NOT NULL DEFAULT now()
);

-- =============================================================================
-- 14. WEB BAŞVURULARI, E-POSTA KUYRUĞU
-- =============================================================================

CREATE TABLE leads (
    id            kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    tur           text NOT NULL,             -- 'destek', 'acente', 'rehber', 'silme', ...
    durum         text NOT NULL DEFAULT 'yeni' CHECK (durum IN ('yeni', 'inceleniyor', 'iletisimde',
                                                              'olumlu', 'olumsuz', 'kapandi')),
    ad            text NOT NULL CHECK (char_length(ad) BETWEEN 2 AND 120),
    eposta        text NOT NULL CHECK (char_length(eposta) <= 254),
    telefon       text NOT NULL DEFAULT '' CHECK (char_length(telefon) <= 40),
    firma         text NOT NULL DEFAULT '',
    sehir         text NOT NULL DEFAULT '',
    mesaj         text NOT NULL CHECK (char_length(mesaj) BETWEEN 2 AND 4000),
    alanlar       jsonb NOT NULL DEFAULT '{}'::jsonb,  -- formdan gelen ham alanlar (türe göre değişir)
    dil           text NOT NULL DEFAULT 'tr' CHECK (dil IN ('tr', 'en', 'ar')),
    belge_file_id kimlik REFERENCES files(id) ON DELETE SET NULL,
    okundu        boolean NOT NULL DEFAULT false,
    atanan_uid    kimlik REFERENCES users(id) ON DELETE SET NULL,
    atanan_ad     text NOT NULL DEFAULT '',
    son_islem     text NOT NULL DEFAULT '' CHECK (char_length(son_islem) <= 200),
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX leads_durum_idx ON leads (durum, created_at DESC);

CREATE TABLE lead_olaylar (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    lead_id    kimlik NOT NULL REFERENCES leads(id) ON DELETE CASCADE,
    tip        text NOT NULL CHECK (tip IN ('not', 'durum', 'eposta')),
    metin      text NOT NULL CHECK (char_length(metin) BETWEEN 1 AND 4000),
    yazan_uid  kimlik REFERENCES users(id) ON DELETE SET NULL,
    yazan_ad   text NOT NULL CHECK (char_length(yazan_ad) <= 120),
    zaman      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX lead_olaylar_lead_idx ON lead_olaylar (lead_id, zaman);

CREATE TABLE email_outbox (
    id             kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    kime           text NOT NULL CHECK (kime ~ '^[^@ ]+@[^@ ]+[.][^@ ]+$' AND char_length(kime) <= 254),
    kime_ad        text NOT NULL DEFAULT '' CHECK (char_length(kime_ad) <= 120),
    konu           text NOT NULL CHECK (char_length(konu) BETWEEN 1 AND 200),
    govde          text NOT NULL CHECK (char_length(govde) BETWEEN 1 AND 20000),
    lead_id        kimlik REFERENCES leads(id) ON DELETE SET NULL,
    durum          text NOT NULL DEFAULT 'bekliyor' CHECK (durum IN ('bekliyor', 'gonderiliyor', 'gonderildi', 'hata')),
    hata           text NOT NULL DEFAULT '' CHECK (char_length(hata) <= 500),
    olusturan_uid  kimlik REFERENCES users(id) ON DELETE SET NULL,
    olusturan_ad   text NOT NULL DEFAULT '',
    gonderen_uid   kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at     timestamptz NOT NULL DEFAULT now(),
    gonderildi_at  timestamptz
);
CREATE INDEX email_outbox_durum_idx ON email_outbox (durum, created_at);

-- =============================================================================
-- 15. PLATFORM: AYARLAR, DENETİM, ŞİKÂYET, MUHASEBE, SİSTEM
-- =============================================================================

-- 'app' (bakım, en düşük sürüm, destek; herkes okur), 'finance', 'payments', 'eposta' ...
CREATE TABLE platform_settings (
    id          text PRIMARY KEY CHECK (id ~ '^[a-z_]{1,40}$'),
    data        jsonb NOT NULL DEFAULT '{}'::jsonb,
    updated_by  kimlik REFERENCES users(id) ON DELETE SET NULL,
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Denetim kaydı: yalnız ekleme (UPDATE/DELETE tetikleyiciyle engellenir; finish() hariç).
CREATE TABLE audit_logs (
    id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_uid    kimlik,                     -- FK yok: silinen kullanıcının izi kalsın
    actor_name   text,
    actor_role   text,
    action       text NOT NULL CHECK (char_length(action) BETWEEN 1 AND 80),
    target_type  text,
    target_id    text,
    target_name  text,
    status       text NOT NULL DEFAULT 'ok' CHECK (status IN ('started', 'ok', 'failed')),
    details      jsonb NOT NULL DEFAULT '{}'::jsonb,  -- gizli bilgi (PIN/şifre) ASLA konmaz
    ip_hash      text,
    created_at   timestamptz NOT NULL DEFAULT now(),
    finished_at  timestamptz
);
CREATE INDEX audit_logs_action_created_idx ON audit_logs (action, created_at DESC);
CREATE INDEX audit_logs_actor_idx          ON audit_logs (actor_uid, created_at DESC);
CREATE INDEX audit_logs_target_idx         ON audit_logs (target_type, target_id);

CREATE OR REPLACE FUNCTION audit_logs_guard() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'audit_logs silinemez';
    END IF;
    -- Yalnız 'started' kaydın sonucu (status, finished_at, details) işlenebilir.
    IF OLD.status <> 'started'
       OR NEW.actor_uid IS DISTINCT FROM OLD.actor_uid
       OR NEW.action <> OLD.action
       OR NEW.target_id IS DISTINCT FROM OLD.target_id
       OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'audit_logs değiştirilemez';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER audit_logs_guard_trg BEFORE UPDATE OR DELETE ON audit_logs
    FOR EACH ROW EXECUTE FUNCTION audit_logs_guard();

-- Kullanıcı içeriği şikâyetleri (şimdilik Toplu Hatim grupları).
CREATE TABLE reports (
    id                kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    type              text NOT NULL CHECK (type IN ('hatim_group')),
    target_id         text NOT NULL CHECK (char_length(target_id) BETWEEN 1 AND 128),
    target_name       text CHECK (char_length(target_name) <= 120),
    target_owner_uid  kimlik,
    reason            text NOT NULL CHECK (reason IN ('uygunsuz', 'taciz', 'yaniltici', 'diger')),
    note              text CHECK (char_length(note) <= 300),
    reporter_uid      kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX reports_created_idx ON reports (created_at DESC);

-- Acenteden alınan platform ücreti (acente başına bir kayıt). Tutarlar kuruş (bigint).
CREATE TABLE acente_ucretleri (
    agency_id       kimlik PRIMARY KEY REFERENCES agencies(id) ON DELETE CASCADE,
    donem           text NOT NULL CHECK (donem IN ('aylik', 'yillik', 'yok')),
    tutar           bigint NOT NULL CHECK (tutar BETWEEN 0 AND 100000000000),
    kisi_basi       bigint CHECK (kisi_basi BETWEEN 0 AND 100000000000),
    baslangic       date,
    notu            text CHECK (char_length(notu) <= 240),
    duzenleyen_uid  kimlik REFERENCES users(id) ON DELETE SET NULL,
    zaman           timestamptz NOT NULL DEFAULT now(),
    CHECK ((donem = 'yok') = (tutar = 0))
);

CREATE TABLE muhasebe_hareketleri (
    id              kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,  -- dönem borcu: acente_<id>_<YYYY[-MM]>
    tur             text NOT NULL CHECK (tur IN ('gelir', 'gider', 'borc', 'acente_borcu', 'acente_tahsilati')),
    kategori        text NOT NULL CHECK (kategori IN ('diger', 'vergi', 'calisan')),
    acente_id       kimlik REFERENCES agencies(id) ON DELETE RESTRICT,
    aciklama        text NOT NULL CHECK (char_length(aciklama) BETWEEN 1 AND 240),
    tutar           bigint NOT NULL CHECK (tutar > 0 AND tutar <= 100000000000),
    tarih           date NOT NULL,
    odenen          bigint NOT NULL DEFAULT 0 CHECK (odenen >= 0),
    ekleyen_uid     kimlik REFERENCES users(id) ON DELETE SET NULL,
    ekleyen_ad      text,
    olusturuldu     timestamptz NOT NULL DEFAULT now(),
    guncelleyen_uid kimlik REFERENCES users(id) ON DELETE SET NULL,
    guncelleyen_ad  text,
    guncellendi     timestamptz,
    CHECK (odenen <= tutar),
    CHECK ((tur IN ('acente_borcu', 'acente_tahsilati')) = (acente_id IS NOT NULL)),
    CHECK (acente_id IS NULL OR kategori = 'diger')
);
CREATE INDEX muhasebe_tarih_idx  ON muhasebe_hareketleri (tarih DESC);
CREATE INDEX muhasebe_acente_idx ON muhasebe_hareketleri (acente_id, tarih DESC) WHERE acente_id IS NOT NULL;

-- Personel rol değişikliği geçmişi (control_center/staff).
CREATE TABLE staff_changes (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id     kimlik NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    from_type   text,
    to_type     text NOT NULL,
    changed_by  kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);

-- Servis durumu (system/auth_migration vb.).
CREATE TABLE system_kv (
    key         text PRIMARY KEY CHECK (key ~ '^[a-z0-9_.-]{1,80}$'),
    value       jsonb NOT NULL,
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Şema sürümü (sonraki dosyalar 002_*.sql ... kendi satırını ekler).
CREATE TABLE schema_migrations (
    version     text PRIMARY KEY,
    applied_at  timestamptz NOT NULL DEFAULT now()
);

-- =============================================================================
-- updated_at tetikleyicileri
-- =============================================================================
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'agencies', 'shops', 'users', 'auth_secrets', 'auth_user_state', 'trips', 'hotels', 'rooms',
        'events', 'currencies', 'acente_girisleri', 'telsiz_broadcasts', 'coupons', 'settlements',
        'paketler', 'entitlements', 'sos_alerts', 'sos_pubs', 'hatim_groups', 'content_docs',
        'cami_bilgileri', 'site_icerik', 'rehber_mekanlar', 'rehber_gorseller', 'rehber_notlari',
        'leads', 'platform_settings', 'system_kv', 'friend_keys'
    ] LOOP
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at()',
                       t || '_updated_at_trg', t);
    END LOOP;
END;
$$;

INSERT INTO schema_migrations (version) VALUES ('001_sema');

COMMIT;
