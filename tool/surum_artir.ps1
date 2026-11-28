# Sürümü artırır: pubspec.yaml (version: X.Y.Z+N) ve kAppBuildNumber birlikte.
# Her mağaza yüklemesinde derleme numarası (N) artmalı; iki mağaza aynı numarayı kullanır.
# Kullanım:
#   .\tool\surum_artir.ps1            → yalnız derleme numarası +1 (1.0.0+1 → 1.0.0+2)
#   .\tool\surum_artir.ps1 1.1.0      → sürüm adı 1.1.0, derleme numarası +1
param([string]$Ad)
Set-Location (Join-Path $PSScriptRoot '..')
$pub = Get-Content pubspec.yaml -Raw
$m = [regex]::Match($pub, '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$')
if (-not $m.Success) { Write-Error "pubspec.yaml version satiri okunamadi"; exit 1 }
$name = if ($Ad) { $Ad } else { $m.Groups[1].Value }
$build = [int]$m.Groups[2].Value + 1
$pub = $pub.Substring(0, $m.Index) + "version: $name+$build" + $pub.Substring($m.Index + $m.Length)
[IO.File]::WriteAllText((Resolve-Path pubspec.yaml), $pub)

$cfg = 'lib/features/control_center/settings/platform_settings_service.dart'
$c = Get-Content $cfg -Raw
$c = [regex]::Replace($c, 'kAppBuildNumber\s*=\s*\d+', "kAppBuildNumber = $build")
[IO.File]::WriteAllText((Resolve-Path $cfg), $c)
Write-Host "Surum: $name+$build" -ForegroundColor Green
