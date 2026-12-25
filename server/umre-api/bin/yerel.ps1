# umre-api yerel geliştirme ortamı (Windows, yönetici yetkisi gerekmez, PATH değişmez).
# Araçlar: C:\dev\araclar\php (PHP 8.3 NTS x64), C:\dev\araclar\pgsql (PostgreSQL 16 binaries),
# veri klasörü C:\dev\araclar\pgdata (port 5433, yalnız localhost, trust). Başka yer için: $env:UMRE_ARACLAR
#
# Kullanım (server/umre-api klasöründen ya da herhangi bir yerden):
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 kur       # config.php + JWT anahtarı + DB'ler + göç + demo veri
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 baslat    # PostgreSQL'i başlat
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 durdur    # PostgreSQL'i durdur
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 api       # http://127.0.0.1:8080 (php -S, Ctrl+C ile kapanır)
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 test      # tüm testler (PG testleri umre_test üzerinde)
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 testdb    # umre_test veritabanını sıfırdan oluştur
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 seed      # demo veriyi yeniden yükle (--reset)
#   powershell -ExecutionPolicy Bypass -File bin\yerel.ps1 durum
# Not: php -S yalnız HTTP verir; uçlar HTTPS ister. Yerel denemede Request::isSecure için
# X-Forwarded-Proto kullanılmaz; bunun yerine 'api' komutu UMRE_YEREL_HTTP=1 ile bin/yerel_router.php ile loopback isteğini HTTPS sayar.

param([Parameter(Position = 0)][string]$Komut = 'durum')

$ErrorActionPreference = 'Stop'
$Araclar = if ($env:UMRE_ARACLAR) { $env:UMRE_ARACLAR } else { 'C:\dev\araclar' }
$Php = Join-Path $Araclar 'php\php.exe'
$PgBin = Join-Path $Araclar 'pgsql\bin'
$PgData = Join-Path $Araclar 'pgdata'
$Port = 5433
$App = Split-Path -Parent $PSScriptRoot
$Private = Join-Path $App 'private'
$Dsn = "pgsql:host=127.0.0.1;port=$Port;dbname=umre_dev"
$TestDsn = "pgsql:host=127.0.0.1;port=$Port;dbname=umre_test;user=postgres"

function Test-Pg {
    & (Join-Path $PgBin 'pg_isready.exe') -h 127.0.0.1 -p $Port -q
    return ($LASTEXITCODE -eq 0)
}

function Invoke-Psql([string]$Db, [string]$Sql) {
    & (Join-Path $PgBin 'psql.exe') -h 127.0.0.1 -p $Port -U postgres -d $Db -v ON_ERROR_STOP=1 -q -At -c $Sql
    if ($LASTEXITCODE -ne 0) { throw "psql hata verdi: $Sql" }
}

function Start-Pg {
    if (Test-Pg) { Write-Output "PostgreSQL zaten çalışıyor (port $Port)."; return }
    if (-not (Test-Path (Join-Path $PgData 'PG_VERSION'))) {
        Write-Output "Veri klasörü yok, initdb: $PgData"
        & (Join-Path $PgBin 'initdb.exe') -U postgres -A trust -E UTF8 --locale=C -D $PgData | Out-Null
        $conf = Join-Path $PgData 'postgresql.conf'
        (Get-Content $conf) -replace "^#listen_addresses = 'localhost'", "listen_addresses = 'localhost'" `
            -replace '^#port = 5432', "port = $Port" -replace '^lc_messages = .*', "lc_messages = 'C'" | Set-Content $conf -Encoding ascii
    }
    $log = Join-Path $PgData 'sunucu.log'
    # Ayrı gizli pencere: postgres süreci bu konsolun çıktısını tutmasın.
    $p = Start-Process -FilePath (Join-Path $PgBin 'pg_ctl.exe') -ArgumentList @('-D', "`"$PgData`"", '-l', "`"$log`"", '-w', 'start') -WindowStyle Hidden -PassThru
    $p.WaitForExit()
    for ($i = 0; $i -lt 30 -and -not (Test-Pg); $i++) { Start-Sleep -Milliseconds 500 }
    if (-not (Test-Pg)) { throw "PostgreSQL başlamadı; günlük: $log" }
    Write-Output "PostgreSQL çalışıyor: 127.0.0.1:$Port"
}

function Stop-Pg {
    if (-not (Test-Pg)) { Write-Output 'PostgreSQL zaten durmuş.'; return }
    & (Join-Path $PgBin 'pg_ctl.exe') -D $PgData -m fast stop | Out-Null
    Write-Output 'PostgreSQL durduruldu.'
}

function New-Db([string]$Name) {
    $var = Invoke-Psql 'postgres' "SELECT 1 FROM pg_database WHERE datname = '$Name'"
    if ($var -ne '1') { Invoke-Psql 'postgres' "CREATE DATABASE $Name"; Write-Output "Veritabanı oluşturuldu: $Name" }
}

function Reset-TestDb {
    Start-Pg
    Invoke-Psql 'postgres' 'DROP DATABASE IF EXISTS umre_test WITH (FORCE)'
    Invoke-Psql 'postgres' 'CREATE DATABASE umre_test'
    Write-Output 'umre_test sıfırlandı (şemayı testler kurar).'
}

function Write-Config {
    $cfgFile = Join-Path $Private 'config.php'
    if (Test-Path $cfgFile) { Write-Output "config.php var, dokunulmadı: $cfgFile"; return }
    $bytes = New-Object byte[] 48
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $pepper = [Convert]::ToBase64String($bytes)
    if (-not (Test-Path (Join-Path $Private 'jwt\kyerel.pem'))) {
        & $Php (Join-Path $App 'bin\jwt_keygen.php') 'kyerel' | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'JWT anahtarı üretilemedi' }
    }
    $body = @"
<?php
// YEREL geliştirme yapılandırması (bin/yerel.ps1 üretti). Git'e GİRMEZ. Canlıda KULLANMAYIN.
return [
    'pepper' => '$pepper',
    'auth_mode' => 'pg',
    'db_dsn' => '$Dsn',
    'db_user' => 'postgres',
    'db_pass' => null,
    'jwt_keys' => ['kyerel' => 'jwt/kyerel.pem'],
    'jwt_active_kid' => 'kyerel',
    'root_uid' => 'demo_root',
    'google_client_ids' => [],
    'bcrypt_cost' => 10,
];
"@
    [System.IO.File]::WriteAllText($cfgFile, $body, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "Yazıldı: $cfgFile"
}

switch ($Komut) {
    'kur' {
        Start-Pg
        New-Db 'umre_dev'
        New-Db 'umre_test'
        Write-Config
        & $Php (Join-Path $App 'bin\migrate.php')
        if ($LASTEXITCODE -ne 0) { throw 'migrate başarısız' }
        & $Php (Join-Path $App 'bin\seed.php')
    }
    'baslat' { Start-Pg }
    'durdur' { Stop-Pg }
    'api' {
        Start-Pg
        $env:UMRE_YEREL_HTTP = '1'
        Write-Output 'API: http://127.0.0.1:8080/v1/health  (Ctrl+C ile kapatın)'
        & $Php -S 127.0.0.1:8080 -t (Join-Path $App 'public') (Join-Path $App 'bin\yerel_router.php')
    }
    'testdb' { Reset-TestDb }
    'test' {
        Start-Pg
        New-Db 'umre_test'
        $env:UMRE_TEST_DSN = $TestDsn
        & $Php (Join-Path $App 'tests\run.php')
        exit $LASTEXITCODE
    }
    'seed' { & $Php (Join-Path $App 'bin\seed.php') '--reset' }
    'durum' {
        Write-Output "PHP:        $Php"
        if (Test-Path $Php) { & $Php -v | Select-Object -First 1; & $Php -m | Select-String -Pattern 'pdo_pgsql|sodium|openssl' }
        Write-Output "PostgreSQL: $PgBin (veri: $PgData, port $Port)"
        if (Test-Pg) { Write-Output 'PG durumu: çalışıyor' } else { Write-Output 'PG durumu: durmuş' }
        $cfgFile = Join-Path $Private 'config.php'
        if (Test-Path $cfgFile) { Write-Output "config.php: var" } else { Write-Output 'config.php: yok (kur komutunu çalıştırın)' }
    }
    default { Write-Output "Bilinmeyen komut: $Komut (kur | baslat | durdur | api | test | testdb | seed | durum)"; exit 2 }
}
