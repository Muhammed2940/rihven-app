-- 003: /v1/rt/poll imleci hiç 0 olmasın. since=0 "yalnız güncel imleç" anlamına geldiğinden,
-- boş tabloda imleç 0 dönerse istemci bir sonraki yoklamada aradaki olayları kaçırırdı.
-- İmleç tablo yerine diziden okunur (eski olaylar silinse de geri gitmez); dizi burada bir kez ilerletilir.
BEGIN;
SELECT nextval(pg_get_serial_sequence('rt_events', 'seq'));
INSERT INTO schema_migrations (version) VALUES ('003_rt_imlec') ON CONFLICT DO NOTHING;
COMMIT;
