# Augmente le numero de version, puis compile et lance l'application.
# Usage : .\compile.ps1            (telephone branche en USB ou seul appareil Android)
#         .\compile.ps1 windows
param([string]$Device = 'AWRT025507000804')
Set-Location $PSScriptRoot
& "$PSScriptRoot\bascule.ps1"   # adapte le projet si l'on a change de PC
if (-not (Test-Path config.json)) {
    Copy-Item config.example.json config.json
    Write-Host 'config.json cree : renseigner les identifiants Google (docs\GOOGLE.md).' -ForegroundColor Yellow
}
dart tool/bump_version.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
# Code de la base (non versionne) : genere s'il manque ou si la base a change.
$generated = 'lib\data\database.g.dart'
if (-not (Test-Path $generated) -or
    (Get-Item lib\data\database.dart).LastWriteTime -gt (Get-Item $generated).LastWriteTime) {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    dart run build_runner build
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
# flutter run lance l'alias LauncherOrange (premier du manifeste) : s'il a
# ete desactive par le choix d'une autre couleur, il est reactive ; l'appli
# remet l'icone choisie des qu'elle passe en arriere-plan.
if ($Device -ne 'windows') {
    $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
    if (Test-Path $adb) {
        & $adb -s $Device shell pm enable com.benoit.taskable/.LauncherOrange 2>&1 | Out-Null
    }
}
flutter run -d $Device --dart-define-from-file=config.json
exit $LASTEXITCODE
