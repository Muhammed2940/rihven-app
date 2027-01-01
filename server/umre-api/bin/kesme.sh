#!/usr/bin/env bash
# Kesme günü: Firebase -> sunucudaki PostgreSQL (AlmaLinux VPS). Adım adım anlatım: docs/KESME_PROVASI.md.
# Sunucuda root olarak çalıştırılır:
#   bash bin/kesme.sh prova       döküm al, umre_prova'ya aktar, doğrula (canlıya dokunmaz)
#   bash bin/kesme.sh sifirla     prova + canlı `umre` yedeklenir, SİLİNİP yeniden kurulur ve aktarılır
#   bash bin/kesme.sh uzerine     prova + canlı `umre`ye mevcut verinin üzerine aktarılır (upsert)
# Firebase'den yalnız okur. Firebase'de bakım modunu açmak elle yapılır (belge, adım 1).
set -euo pipefail

MOD="${1:-}"
case "$MOD" in prova|sifirla|uzerine) ;; *) echo "Kullanım: bash bin/kesme.sh prova|sifirla|uzerine"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "root olarak çalıştırın."; exit 2; }

UYG="$(cd "$(dirname "$0")/.." && pwd)"
OZEL="${UMRE_PRIVATE_DIR:-/var/www/umre-api/private}"
DB=umre
DB_SAHIBI=umre
YEDEK=/var/lib/pgsql/yedek
DAMGA="$(date +%Y%m%d-%H%M%S)"
DOKUM="$OZEL/export/kesme-$DAMGA"
cd "$UYG"

calistir() { sudo -u nginx env UMRE_PRIVATE_DIR="$OZEL" php "$@"; }
psql_k() { (cd / && sudo -u postgres "$@"); }
adim() { printf '\n== %s (%s sn)\n' "$1" "$SECONDS"; }
# Aktarım giden kuyruğa iş bırakmamalı: yoksa cron eski e-posta/bildirimi gerçek kişilere gönderir.
# kuyruk_denetimi <veritabanı> dur|uyar
kuyruk_denetimi() {
    local n
    n="$(psql_k psql -d "$1" -v ON_ERROR_STOP=1 -Atc "SELECT
        (SELECT count(*) FROM email_outbox WHERE durum IN ('bekliyor', 'gonderiliyor'))
        || ' ' || (SELECT count(*) FROM push_outbox WHERE status IN ('bekliyor', 'gonderiliyor', 'hata'))")"
    echo "Bekleyen e-posta / push ($1): ${n% *} / ${n#* }"
    [ "$n" = "0 0" ] && return 0
    if [ "$2" = dur ]; then echo "DUR: giden kuyruk boş değil."; exit 1; fi
    echo "UYARI: kuyrukta iş var; yeni sistemde oluşmuş gerçek kayıtlar olabilir, elle bakın."
}

# Prova veritabanının bağlantı dizesi (şifre ekrana yazılmaz; kullanıcı/şifre config'ten okunur).
PROVA_DSN="$(sudo -u nginx php -r '$c = require $argv[1]; echo preg_replace("/dbname=[^;]+/", "dbname=umre_prova", $c["db_dsn"]);' "$OZEL/config.php")"
case "$PROVA_DSN" in *dbname=umre_prova*) ;; *) echo "Prova DSN'i kurulamadı."; exit 1 ;; esac

adim "Ön kontrol"
grep -q FirebaseScrypt src/Auth/PgAccounts.php || {
    echo "DUR: src/Auth/PgAccounts.php firebase_scrypt doğrulamıyor; taşınan şifrelerle girilemez."; exit 1; }
calistir bin/fs_kapsam.php          # eşlenmeyen kaynak varsa çıkış 1

adim "Döküm"
calistir bin/fs_export.php --out="$DOKUM"

adim "Prova (umre_prova)"
psql_k dropdb --if-exists --force umre_prova
psql_k createdb -O "$DB_SAHIBI" -E UTF8 -T template0 umre_prova
calistir bin/migrate.php --dsn="$PROVA_DSN"
calistir bin/pg_import.php --dir="$DOKUM" --dsn="$PROVA_DSN"
calistir bin/pg_verify.php --dir="$DOKUM" --dsn="$PROVA_DSN"
kuyruk_denetimi umre_prova dur

if [ "$MOD" = prova ]; then
    calistir bin/pin_uret.php --dsn="$PROVA_DSN"
    adim "Prova bitti; döküm: $DOKUM"
    exit 0
fi

echo
echo "Sıradaki adım CANLI '$DB' veritabanını değiştirir (mod: $MOD)."
echo "Eski uygulamada bakım modu açık mı? Yukarıdaki prova 'DOĞRULAMA GEÇTİ' dedi mi?"
read -r -p "Devam için KESME yazın: " onay
[ "$onay" = KESME ] || { echo "Vazgeçildi."; exit 1; }

adim "Canlı yedek"
psql_k pg_dump -Fc -f "$YEDEK/kesme-oncesi-$DAMGA.dump" "$DB"
psql_k pg_restore -l "$YEDEK/kesme-oncesi-$DAMGA.dump" >/dev/null
echo "Yedek: $YEDEK/kesme-oncesi-$DAMGA.dump"

if [ "$MOD" = sifirla ]; then
    adim "Canlı veritabanı sıfırlanıyor"
    psql_k dropdb --force "$DB"
    psql_k createdb -O "$DB_SAHIBI" -E UTF8 -T template0 "$DB"
fi

adim "Göç, içe aktarma, doğrulama (canlı)"
calistir bin/migrate.php
calistir bin/pg_import.php --dir="$DOKUM"
calistir bin/pg_verify.php --dir="$DOKUM"
# sifirla: veritabanı yalnız aktarımdan oluşur, kuyruk boş olmak zorunda.
kuyruk_denetimi "$DB" "$([ "$MOD" = sifirla ] && echo dur || echo uyar)"
calistir bin/pin_uret.php           # yalnız listeler; gerekirse: --yaz

adim "Bitti"
echo "Döküm: $DOKUM (kişisel veri ve şifre özeti içerir; duman testinden sonra silin ya da şifreli arşivleyin)."
echo "Sırada: docs/KESME_PROVASI.md, adım 6 ve sonrası (duman testi, eski sürümü zorunlu güncelle)."
