# Preparation d'un poste apres un clone du depot (a lancer une fois par poste).
# Usage : powershell -ExecutionPolicy Bypass -File .\setup.ps1
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Assert-Success($what) {
    if ($LASTEXITCODE -ne 0) { throw "$what a echoue (code $LASTEXITCODE)." }
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    $env:Path += ";$(Join-Path (Split-Path $PSScriptRoot) 'Flutter\bin')"
}
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter introuvable (PATH ou dossier Flutter a cote du projet).'
}
& "$PSScriptRoot\bascule.ps1"
flutter pub get
Assert-Success 'flutter pub get'
dart run build_runner build
Assert-Success 'build_runner'
if (-not (Test-Path config.json)) {
    Copy-Item config.example.json config.json
    Write-Host 'config.json cree : renseigner les identifiants Google (docs\GOOGLE.md).' -ForegroundColor Yellow
}
Write-Host 'Poste pret : .\compile.ps1 windows  ou  .\compile.ps1 <appareil>' -ForegroundColor Green
