-- Acente logosu (giriş sayfası olmayan acente için de) ve rehber yapay zekâ kuyruğu durum alanları.
ALTER TABLE agencies ADD COLUMN logo_file_id kimlik REFERENCES files(id) ON DELETE SET NULL;
ALTER TABLE rehber_ai_istekleri ADD COLUMN guncellendi timestamptz;
ALTER TABLE rehber_ai_istekleri ADD COLUMN mekan_id text CHECK (char_length(mekan_id) <= 128);
ALTER TABLE rehber_ai_istekleri ADD COLUMN gorsel boolean;
