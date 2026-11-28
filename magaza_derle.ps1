# Umre Rehberim – Google Play için imzalı App Bundle (AAB).
# Kullanım (proje klasöründe):  .\magaza_derle.ps1
#
# - android/key.properties (yükleme anahtarı) ZORUNLU; yoksa durur (hata ayıklama anahtarıyla
#   imzalı paket Play'e yüklenemez).
# - magaza.env.json kullanılır (gitignore'da). LiveKit GİZLİ anahtarı (LIVEKIT_DEV_API_*) bu
#   dosyada olamaz: mağaza paketini açan herkes okuyabilir. Telsiz token'ı TELSIZ_TOKEN_ENDPOINT
#   (server/telsiz-token-worker) üzerinden alınır. Örnek: magaza.env.example.json
# - iOS paketi bu bilgisayarda üretilemez (Mac gerekir): codemagic.yaml → ios-appstore.
Set-Location $PSScriptRoot

if (-not (Test-Path "android/key.properties")) {
    Write-Error "android/key.properties yok. Yükleme anahtarı: C:\dev\umrerehberim-gizli\ (docs/MAGAZA_YAYIN.md)"
    exit 1
}
if (-not (Test-Path "magaza.env.json")) {
    Write-Error "magaza.env.json yok. magaza.env.example.json dosyasını kopyalayıp doldurun."
    exit 1
}
$envText = Get-Content "magaza.env.json" -Raw
if ($envText -match "LIVEKIT_DEV_API") {
    Write-Error "magaza.env.json LIVEKIT_DEV_API_* içeriyor. Gizli anahtar mağaza paketine giremez."
    exit 1
}
if ($envText -notmatch "TELSIZ_TOKEN_ENDPOINT") {
    Write-Warning "TELSIZ_TOKEN_ENDPOINT yok: mağaza sürümünde internetli telsiz 'yapılandırılmadı' der."
}

$pubBuild = (Select-String -Path "pubspec.yaml" -Pattern '^version:\s*\S+\+(\d+)').Matches.Groups[1].Value
$constBuild = (Select-String -Path "lib/features/control_center/settings/platform_settings_service.dart" -Pattern 'kAppBuildNumber\s*=\s*(\d+)').Matches.Groups[1].Value
if ($pubBuild -ne $constBuild) {
    Write-Error "pubspec.yaml build ($pubBuild) ile kAppBuildNumber ($constBuild) farkli. .\tool\surum_artir.ps1 kullanin."
    exit 1
}

flutter build appbundle --release --dart-define-from-file=magaza.env.json --dart-define=MAGAZA=true
if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "AAB: $PSScriptRoot\build\app\outputs\bundle\release\app-release.aab (derleme $pubBuild)" -ForegroundColor Green
}
