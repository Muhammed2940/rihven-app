-- =============================================================================
-- 030: P3 esnaf, kupon, puan, finans ekleri (docs/POSTGRES_GECIS.md §8 P3).
--   * shops.logo_base64: Firestore'daki küçük logo (≤150 KB base64) aynen taşınır. files tablosuna
--     geçiş P2 Files modülü hazır olunca yapılır; o zamana kadar bu sütun okunur.
--   * coupon_redemptions: Flutter CouponRedemption alanları (shop_id, discount) + misafir indeksi.
--   * point_adjustments: bir hareket yalnız BİR kez geri alınır (reverts_id tekil): paralel
--     geri alma yarışını veritabanı keser.
--   * shop_tokens süresi sorgusu ve esnaf/misafir listeleri için indeksler.
--   * settlements.status beyaz listesi (bekliyor | odendi; şema varsayılanı acik da geçerli).
-- =============================================================================

BEGIN;

ALTER TABLE shops ADD COLUMN logo_base64 text CHECK (char_length(logo_base64) <= 160000);

ALTER TABLE coupon_redemptions
    ADD COLUMN shop_id  kimlik REFERENCES shops(id) ON DELETE SET NULL,
    ADD COLUMN discount numeric(12,2) NOT NULL DEFAULT 0 CHECK (discount >= 0);
CREATE INDEX coupon_redemptions_guest_idx ON coupon_redemptions (guest_uid);

CREATE UNIQUE INDEX point_adjustments_reverts_uniq ON point_adjustments (reverts_id) WHERE reverts_id IS NOT NULL;
CREATE INDEX point_adjustments_created_idx ON point_adjustments (created_at DESC);

CREATE INDEX shop_reviews_guest_idx ON shop_reviews (guest_uid);
CREATE INDEX shop_tx_created_idx    ON shop_transactions (created_at DESC);

ALTER TABLE settlements ADD CONSTRAINT settlements_status_chk CHECK (status IN ('acik', 'bekliyor', 'odendi'));

CREATE INDEX agency_messages_created_idx ON agency_messages (created_at DESC);
CREATE INDEX reports_target_idx          ON reports (target_id);

INSERT INTO schema_migrations (version) VALUES ('030_esnaf') ON CONFLICT DO NOTHING;

COMMIT;
