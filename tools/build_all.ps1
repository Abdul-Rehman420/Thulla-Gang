# Thulla Master — Complete Automated Build Script
# 1. Runs Flutter tests
# 2. Builds offline Flutter Web client
# 3. Packages web client into assets/web_client/web_bundle.zip
# 4. Builds Android Debug & Release APKs into Builds/Android/

$ErrorActionPreference = "Stop"
$env:CI = "true"
$Flutter = "C:\Flutter\bin\flutter.bat"

Write-Host "=== 1. Fetching Dependencies ===" -ForegroundColor Cyan
& $Flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "=== 2. Running Automated Tests ===" -ForegroundColor Cyan
& $Flutter test
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "=== 3. Building Offline Flutter Web Client ===" -ForegroundColor Cyan
& $Flutter build web --release --base-href / --pwa-strategy=none --no-wasm-dry-run
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "=== 4. Packaging Web Bundle into Native Assets ===" -ForegroundColor Cyan
python tools/bundle_web_client.py
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

New-Item -ItemType Directory -Force -Path "Builds\Android" | Out-Null

Write-Host "=== 5. Building Android Debug APK ===" -ForegroundColor Cyan
& $Flutter build apk --debug
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Copy-Item "build\app\outputs\flutter-apk\app-debug.apk" "Builds\Android\ThullaMaster-debug.apk" -Force

Write-Host "=== 6. Building Android Release APK ===" -ForegroundColor Cyan
& $Flutter build apk --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Copy-Item "build\app\outputs\flutter-apk\app-release.apk" "Builds\Android\ThullaMaster-release.apk" -Force

Write-Host "=== ALL BUILDS COMPLETE ===" -ForegroundColor Green
Get-ChildItem Builds\Android | Select-Object Name, Length
