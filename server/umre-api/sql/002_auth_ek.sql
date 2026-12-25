-- =============================================================================
-- 002: Kimlik (P0b) ekleri. Plan: docs/POSTGRES_GECIS.md §3.3.
--   * Yenileme jetonu ailesi, ilk girişin yöntemini (amr) ve zamanını (auth_time) taşır:
--     refresh ile verilen erişim jetonu aynı amr/auth_time'ı korur (yönetim uçlarının oturum yaşı).
--   * PostgreSQL hız sınırı (RateLimiter'ın PG karşılığı): kayan pencere günlüğü.
--     UNLOGGED: çökmede içerik kaybolabilir (yalnız sayaç), yazma maliyeti düşük.
-- bin/migrate.php ile uygulanır; dosya tek işlemdir.
-- =============================================================================

BEGIN;

ALTER TABLE auth_refresh_tokens
    ADD COLUMN amr       text NOT NULL DEFAULT 'pin' CHECK (amr IN ('pin', 'password', 'google', 'apple')),
    ADD COLUMN auth_time timestamptz NOT NULL DEFAULT now();

CREATE UNLOGGED TABLE rate_limit_hits (
    key  text NOT NULL CHECK (key ~ '^[0-9a-f]{64}$'),   -- sha256(anahtar); düz kimlik/IP yok
    at   timestamptz NOT NULL
);
CREATE INDEX rate_limit_hits_key_at_idx ON rate_limit_hits (key, at);
CREATE INDEX rate_limit_hits_at_brin    ON rate_limit_hits USING brin (at);

INSERT INTO schema_migrations (version) VALUES ('002_auth_ek') ON CONFLICT DO NOTHING;

COMMIT;
