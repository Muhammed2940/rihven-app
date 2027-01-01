-- Geçiş boşlukları: genel bildirim, bireysel konaklama, mesh sohbet açık anahtarı, istemci hata kaydı.
-- Yalnız yeni tablolar (ekleyici göç).

-- Firestore genel_bildirimler
CREATE TABLE genel_bildirimler (
    id          kimlik PRIMARY KEY DEFAULT gen_random_uuid()::text,
    title       text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 80),
    message     text NOT NULL CHECK (char_length(message) BETWEEN 1 AND 600),
    tur         text NOT NULL DEFAULT 'duyuru' CHECK (tur IN ('duyuru', 'guncelleme', 'degisiklik', 'bakim')),
    created_by  kimlik REFERENCES users(id) ON DELETE SET NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX genel_bildirimler_time_idx ON genel_bildirimler (created_at DESC, id DESC);

-- Firestore users/{uid}/konaklama/bilgi
CREATE TABLE konaklama (
    user_id     kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    veri        jsonb NOT NULL CHECK (jsonb_typeof(veri) = 'object'),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- RTDB chat_pubs/{uid}
CREATE TABLE chat_pubs (
    user_id     kimlik PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    pub         text NOT NULL CHECK (pub ~ '^[A-Za-z0-9_-]{43}$'),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Crashlytics yerine (30 gün saklanır; Maintenance siler)
CREATE TABLE client_errors (
    id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id      kimlik REFERENCES users(id) ON DELETE SET NULL,
    at           timestamptz NOT NULL,
    fatal        boolean NOT NULL DEFAULT false,
    reason       text CHECK (char_length(reason) <= 100),
    error        text NOT NULL CHECK (char_length(error) <= 1000),
    stack        text CHECK (char_length(stack) <= 8000),
    app_version  text CHECK (char_length(app_version) <= 40),
    platform     text CHECK (char_length(platform) <= 20),
    os           text CHECK (char_length(os) <= 80),
    device_id    text CHECK (char_length(device_id) <= 128),
    created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX client_errors_time_idx ON client_errors (created_at);
