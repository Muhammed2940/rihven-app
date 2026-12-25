-- P2 (duyuru ve içerik) göçü. Plan: docs/POSTGRES_GECIS.md §8 P2.

-- Ezan vakti düzeltmesi kısmi olabilir: Firestore'daki gibi boş bırakılan vakit cihazdaki
-- hesaplanan değerle dolar (PrayerTimeRepository.applyOverride). NULL = "hesaplananı kullan".
ALTER TABLE prayer_times
    ALTER COLUMN imsak  DROP NOT NULL,
    ALTER COLUMN gunes  DROP NOT NULL,
    ALTER COLUMN ogle   DROP NOT NULL,
    ALTER COLUMN ikindi DROP NOT NULL,
    ALTER COLUMN aksam  DROP NOT NULL,
    ALTER COLUMN yatsi  DROP NOT NULL;

-- Kişiye yönelik duyurular (misafir yalnız kendine gelenleri görür).
CREATE INDEX notifications_target_idx ON notifications (target_user_id, created_at DESC)
    WHERE target_user_id IS NOT NULL;

-- Dosya sahibine göre listeleme / temizlik.
CREATE INDEX files_owner_idx ON files (owner_uid, created_at DESC);
