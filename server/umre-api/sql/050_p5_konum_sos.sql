-- =============================================================================
-- 050 (P5): Konum, SOS, Aile Takibi, Telsiz ekleri.
-- Plan: docs/POSTGRES_GECIS.md §8 P5. Modüller: src/Modules/{Location,Sos,Tracking,Telsiz}.
--   * location_history: (user_id, recorded_at) TEKİL. Arka plan servisi ağ hatasında aynı toplu
--     gönderimi yineleyebilir; ON CONFLICT DO NOTHING ile çift nokta oluşmaz. Eski tekil olmayan
--     indeksin yerine geçer (aynı sütunlar).
--   * telsiz_broadcasts: belge kimliği alanlarla tutarlı (firestore.rules: id == agency_id + '_' + trip_id,
--     'all' = sefer yok). Oda adı 'telsiz_' + id.
--   * sos_relay: sahip (by_uid) silmesi için indeks.
-- =============================================================================

BEGIN;

DROP INDEX IF EXISTS location_history_user_time_idx;
CREATE UNIQUE INDEX location_history_user_time_uniq ON location_history (user_id, recorded_at DESC);

ALTER TABLE telsiz_broadcasts
    ADD CONSTRAINT telsiz_broadcasts_id_tutarli CHECK (id = agency_id || '_' || COALESCE(trip_id, 'all')),
    ADD CONSTRAINT telsiz_broadcasts_room_tutarli CHECK (room IS NULL OR room = 'telsiz_' || id),
    ADD CONSTRAINT telsiz_broadcasts_ad_uzunluk CHECK (char_length(guide_name) <= 80 AND char_length(speaker_name) <= 80);

CREATE INDEX sos_relay_by_idx ON sos_relay (by_uid);

INSERT INTO schema_migrations (version) VALUES ('050_p5_konum_sos') ON CONFLICT DO NOTHING;

COMMIT;
