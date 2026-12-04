# Version publiee, allegee : App Bundle pour le Play Store (chaque telephone
# ne telecharge que la partie de son processeur), code Dart obscurci avec
# symboles a part (build\symbols, a garder pour lire les rapports de plantage),
# code Android reduit par R8 (android\app\build.gradle.kts, proguard-rules.pro).
# Usage : .\release.ps1          (App Bundle)
#         .\release.ps1 -Apk     (App Bundle + APK par processeur, pour mesurer
#                                 ou installer a la main)
# Les compilations de test restent faites par compile.ps1.
param([switch]$Apk)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
& "$PSScriptRoot\bascule.ps1"   # adapte le projet si l'on a change de PC
dart tool/bump_version.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$options = @(
    '--release',
    '--obfuscate',
    '--split-debug-info=build/symbols',
    '--dart-define-from-file=config.json'
)
flutter build appbundle @options
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Apk) {
    flutter build apk --split-per-abi @options
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "`nTailles :" -ForegroundColor Cyan
$files = @(Get-ChildItem build\app\outputs\bundle\release\*.aab -ErrorAction SilentlyContinue) +
         @(Get-ChildItem build\app\outputs\flutter-apk\*-release.apk -ErrorAction SilentlyContinue)
foreach ($f in $files) {
    '{0,8:N1} Mo  {1}' -f ($f.Length / 1MB), $f.Name
}
