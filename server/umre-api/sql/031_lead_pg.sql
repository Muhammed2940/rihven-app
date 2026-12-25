-- =============================================================================
-- 031: P3 başvurular (leads) PostgreSQL'e: LeadService/MailQueue (PgLeadStore) Firestore'daki biçimi yazar.
--   * leads.belge: web formundaki ek dosyanın üst bilgisi {ad, boyut, tur, anahtar} (dosya diskte).
--   * lead_olaylar.tip 'sistem': başvuru alındı / e-posta gönderildi olayları (Firestore'da vardı).
--   * leads.ad / leads.mesaj boş olabilir: 'silme' formunda yalnız e-posta zorunlu (LeadService::FORMS).
-- =============================================================================

BEGIN;

ALTER TABLE leads ADD COLUMN belge jsonb;
ALTER TABLE lead_olaylar DROP CONSTRAINT lead_olaylar_tip_check;
ALTER TABLE lead_olaylar ADD CONSTRAINT lead_olaylar_tip_check CHECK (tip IN ('not', 'durum', 'eposta', 'sistem'));

ALTER TABLE leads DROP CONSTRAINT leads_ad_check;
ALTER TABLE leads ADD CONSTRAINT leads_ad_check CHECK (char_length(ad) <= 120);
ALTER TABLE leads DROP CONSTRAINT leads_mesaj_check;
ALTER TABLE leads ADD CONSTRAINT leads_mesaj_check CHECK (char_length(mesaj) <= 4000);

INSERT INTO schema_migrations (version) VALUES ('031_lead_pg') ON CONFLICT DO NOTHING;

COMMIT;
