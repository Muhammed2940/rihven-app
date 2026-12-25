# Umre Rehberim – release APK derleme.
# Telsiz (LiveKit) ayarlarını telsiz.env.json'dan okur. Bu dosya olmadan derlenen
# APK'da Telsiz ekranı "Telsiz yapılandırılmadı" der.
# Kullanım (proje klasöründe):  .\derle.ps1
# Kendi sunucumuzla (PHP API + PostgreSQL):   .\derle.ps1 -Sunucu
#   sunucu.env.json gerekir (örnek: sunucu.env.example.json; BACKEND=api, API_BASE). Git'e girmez.
#   Sunucu yokken varsayılan derleme Firebase ile çalışır; ikisi aynı kaynak koddan çıkar.
# Yeni giriş servisi (Kullanıcı ID + PIN): telsiz.env.json içine "AUTH_API": "https://alanadi/umre-api"
# satırı eklenirse aynı --dart-define-from-file ile derlemeye girer. Yoksa eski TC girişi kullanılır.
param([switch]$Sunucu)
Set-Location $PSScriptRoot
# pubspec.yaml +BUILD ile kAppBuildNumber eşit olmalı (zorunlu güncelleme kapısı buna bakar).
$pubBuild = (Select-String -Path "pubspec.yaml" -Pattern '^version:\s*\S+\+(\d+)').Matches.Groups[1].Value
$constBuild = (Select-String -Path "lib/features/control_center/settings/platform_settings_service.dart" -Pattern 'kAppBuildNumber\s*=\s*(\d+)').Matches.Groups[1].Value
if ($pubBuild -ne $constBuild) {
    Write-Error "pubspec.yaml build ($pubBuild) ile kAppBuildNumber ($constBuild) farkli. platform_settings_service.dart dosyasini duzeltin."
    exit 1
}
$defs = @()
# Sunucu derlemesinde telsiz.env.json KULLANILMAZ: içindeki LiveKit geliştirici sırrı APK'ya gömülmesin
# (jeton sunucudan gelir; LIVEKIT_URL sunucu.env.json'da).
if ($Sunucu) {
    if (-not (Test-Path "sunucu.env.json")) {
        Write-Error "sunucu.env.json yok. sunucu.env.example.json dosyasini kopyalayip API_BASE'i doldurun."
        exit 1
    }
    $s = Get-Content "sunucu.env.json" -Raw | ConvertFrom-Json
    if ($s.BACKEND -ne 'api' -or -not ($s.API_BASE -like 'https://*')) {
        Write-Error "sunucu.env.json: BACKEND 'api' ve API_BASE https:// ile baslamali."
        exit 1
    }
    $defs += "--dart-define-from-file=sunucu.env.json"
}
elseif (Test-Path "telsiz.env.json") { $defs = @("--dart-define-from-file=telsiz.env.json") }
if ($defs.Count -gt 0) {
    flutter build apk --release @defs
} else {
    Write-Warning "telsiz.env.json bulunamadı: Telsiz yapılandırılmamış olarak derleniyor."
    flutter build apk --release
}
if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "APK: $PSScriptRoot\build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
}
