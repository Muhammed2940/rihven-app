-- =============================================================================
-- 040 (P4): Toplu Hatim, mesajlaşma, arkadaşlık ve E2E posta kutusu ekleri.
-- Plan: docs/POSTGRES_GECIS.md §8 P4. Modüller: src/Modules/{Hatim,Sohbet,Arkadas,FriendE2E}.
--   * hatim_members.left_at: ayrılan üye satırı silinmez (Firestore 'holds' ayrılınca da kalır;
--     geri dönerse kotası aynıdır). Üye = satır var VE left_at IS NULL.
--   * mesajlar.istemci_id: tekrar gönderim güvenli (aynı istemci kimliği aynı mesajı döner).
--   * friend_requests.secret: RTDB'de istekle birlikte tutulan davet sırrı (alıcı doğrular).
--   * arkadasliklar sıralaması: kimlikler (fr_<a>_<b>) istemcide kod birimi sırasıyla (Dart/JS)
--     üretilir. Veritabanı yerel ayarı (en_US vb.) '_' ve büyük/küçük harfi farklı sıralayabilir;
--     CHECK bayt sırasına ("C") sabitlenir.
-- =============================================================================

BEGIN;

ALTER TABLE hatim_members ADD COLUMN left_at timestamptz;
CREATE INDEX hatim_members_active_idx ON hatim_members (user_id) WHERE left_at IS NULL;

ALTER TABLE mesajlar ADD COLUMN istemci_id text CHECK (istemci_id ~ '^[A-Za-z0-9_-]{8,64}$');
CREATE UNIQUE INDEX mesajlar_istemci_uniq ON mesajlar (sohbet_id, gonderen, istemci_id) WHERE istemci_id IS NOT NULL;

ALTER TABLE friend_requests ADD COLUMN secret text CHECK (char_length(secret) BETWEEN 16 AND 64);
CREATE INDEX friend_requests_requester_idx ON friend_requests (requester_uid);
CREATE INDEX friend_keys_sender_idx        ON friend_keys (sender_uid);
CREATE INDEX friend_msgs_from_idx          ON friend_msgs (from_uid);
CREATE INDEX friend_codes_owner_idx        ON friend_codes (owner_uid);

DO $$
DECLARE
    c text;
BEGIN
    FOR c IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'arkadasliklar'::regclass AND contype = 'c'
          AND pg_get_constraintdef(oid) LIKE '%uye_a < uye_b%'
    LOOP
        EXECUTE format('ALTER TABLE arkadasliklar DROP CONSTRAINT %I', c);
    END LOOP;
END;
$$;
ALTER TABLE arkadasliklar ADD CONSTRAINT arkadasliklar_sira CHECK ((uye_a COLLATE "C") < (uye_b COLLATE "C"));

INSERT INTO schema_migrations (version) VALUES ('040_p4_hatim_mesaj') ON CONFLICT DO NOTHING;

COMMIT;
