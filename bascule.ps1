# Adapte le projet a un poste (C:\Developpement est partage entre deux PC).
# Usage : "Bascule vers Maison.bat" / "Bascule vers Bureau.bat", ou :
#         .\bascule.ps1 -Vers Maison|Bureau [-Force]
#         .\bascule.ps1                (poste courant ; appele par compile.ps1, ne fait rien
#                                       si le projet est deja regle pour lui)
#         .\bascule.ps1 -CleReference  (impose la cle de debug de ce poste comme cle commune ;
#                                       inutile d'ordinaire : celle du Bureau est prise seule)
#
# Lance sur le poste vise : bascule complete. Lance sur l'autre poste (avant de partir) :
# chemins prepares pour le poste vise, flutter pub get refait a sa premiere compilation.
#
# Ce qui depend du poste :
# 1. android\local.properties : sdk.dir (SDK Android dans le profil de l'utilisateur)
# 2. .dart_tool\package_config.json : chemins du cache Pub
# 3. build\ et android\.gradle : caches de compilation de l'autre poste (supprimes)
# 4. Cle de debug Android (%USERPROFILE%\.android\debug.keystore) : la meme sur les deux
#    postes, copie de reference dans C:\Developpement\.android. Sinon : SHA-1 differente
#    (connexion Google refusee) et appli du telephone a desinstaller (signature differente).
param([ValidateSet('', 'Maison', 'Bureau')][string]$Vers = '',
      [switch]$Force, [switch]$CleReference)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$root = Split-Path $PSScriptRoot   # C:\Developpement

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }

# Postes connus : compte Windows de chacun
$postes = [ordered]@{ Maison = 'BJA'; Bureau = 'bjacobberger' }

$ici = $postes.Keys | Where-Object { $postes[$_] -eq $env:USERNAME } | Select-Object -First 1
if (-not $ici) { $ici = "$env:COMPUTERNAME\$env:USERNAME" }   # poste inconnu
if (-not $Vers) { $Vers = $ici }
$local = $Vers -eq $ici

$marker = Join-Path $PSScriptRoot '.dart_tool\machine.txt'
$previous = if (Test-Path $marker) { (Get-Content $marker -Raw).Trim() } else { '' }

# Dossiers du poste vise
if ($local) {
    $localAppData = $env:LOCALAPPDATA
    $sdkCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $localAppData 'Android\Sdk'))
    $pubCache = if ($env:PUB_CACHE) { $env:PUB_CACHE } else { Join-Path $localAppData 'Pub\Cache' }
} else {
    $localAppData = "C:\Users\$($postes[$Vers])\AppData\Local"
    $sdkCandidates = @()
    $pubCache = Join-Path $localAppData 'Pub\Cache'
}
$sdk = $sdkCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $local) { $sdk = Join-Path $localAppData 'Android\Sdk' }

# --- Flutter dans le PATH (session courante) ----------------------------------
$flutterBin = Join-Path $root 'Flutter\bin'
if (("$env:Path" -split ';') -notcontains $flutterBin) { $env:Path += ";$flutterBin" }

# --- 1. SDK Android -----------------------------------------------------------
$props = Join-Path $PSScriptRoot 'android\local.properties'
if ($sdk) {
    $current = if (Test-Path $props) { @(Get-Content $props) } else { @() }
    $wanted = @("flutter.sdk=$((Join-Path $root 'Flutter') -replace '\\', '\\')",
                "sdk.dir=$($sdk -replace '\\', '\\')")
    # Flutter recrit lui-meme ce fichier (ordre, fins de ligne) : seules ces deux lignes comptent
    $missing = $wanted | Where-Object { $current -notcontains $_ }
    if ($missing) {
        $lines = $wanted + @($current | Where-Object { $_ -notmatch '^(sdk\.dir|flutter\.sdk)=' })
        $text = ($lines -join "`n") + "`n"
        [IO.File]::WriteAllText($props, $text)
        Write-Host "SDK Android : $sdk"
    }
} else {
    Write-Warning "SDK Android introuvable (ANDROID_HOME ou $env:LOCALAPPDATA\Android\Sdk)."
}

# --- 4. Cle de debug Android commune (poste courant, a chaque lancement) ------
$sharedKey = Join-Path $root '.android\debug.keystore'
$localKey = Join-Path $env:USERPROFILE '.android\debug.keystore'
# La cle du Bureau (SHA-1 declaree dans Google Cloud) est la reference : copiee
# automatiquement a la premiere bascule faite sur le Bureau.
$posteReference = 'Bureau'
if ($ici -eq $posteReference -and -not (Test-Path $sharedKey)) { $CleReference = $true }
if ($CleReference -and (Test-Path $localKey)) {
    New-Item -ItemType Directory -Force (Split-Path $sharedKey) | Out-Null
    Copy-Item $localKey $sharedKey -Force
    Write-Host "Cle de debug de ce poste copiee comme reference : $sharedKey"
} elseif (Test-Path $sharedKey) {
    # Verifiee sur les deux postes, quel que soit le batch lance (-Vers) : la cle concerne
    # le profil du poste ou l'on est.
    if (-not (Test-Path $localKey) -or
        (Get-FileHash $sharedKey).Hash -ne (Get-FileHash $localKey).Hash) {
        New-Item -ItemType Directory -Force (Split-Path $localKey) | Out-Null
        if (Test-Path $localKey) { Copy-Item $localKey "$localKey.bak" -Force }
        Copy-Item $sharedKey $localKey -Force
        Write-Host "Cle de debug commune installee sur $ici (ancienne gardee en debug.keystore.bak)."
    } else {
        Write-Host "Cle de debug : commune ($ici)."
    }
} elseif (-not (Test-Path $sharedKey)) {
    Write-Host ("Pas encore de cle de debug commune : elle sera prise sur le $posteReference " +
        "a sa prochaine bascule. D'ici la, le telephone refusera d'installer par-dessus " +
        "une appli compilee sur l'autre poste.") -ForegroundColor Yellow
}

# --- 2 et 3. Paquets et caches de compilation ---------------------------------
$config = Join-Path $PSScriptRoot '.dart_tool\package_config.json'
$expected = 'file:///' + ($pubCache -replace '\\', '/') + '/'
$configText = if (Test-Path $config) { Get-Content $config -Raw } else { $null }
$staleConfig = -not $configText -or
    ($configText -match 'hosted/pub\.dev' -and
     $configText.IndexOf($expected, [StringComparison]::OrdinalIgnoreCase) -lt 0)

if (-not $Force -and $previous -eq $Vers -and -not $staleConfig) {
    Write-Host "Projet deja regle pour $Vers."
    exit 0
}

Write-Step "Bascule vers $Vers$(if ($previous) { " (avant : $previous)" })"
foreach ($dir in 'build', 'android\.gradle', 'android\app\.cxx') {
    $path = Join-Path $PSScriptRoot $dir
    if (Test-Path $path) {
        Write-Host "Suppression de $dir"
        Remove-Item -Recurse -Force $path
    }
}
New-Item -ItemType Directory -Force (Split-Path $marker) | Out-Null

if ($local) {
    Write-Step 'Recuperation des paquets (flutter pub get)'
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get a echoue (code $LASTEXITCODE)." }
    Set-Content -Path $marker -Value $Vers -Encoding ascii
} else {
    # Chemins du cache Pub reecrits pour l'autre poste ; marque "(prepare)" : sa premiere
    # compilation refera flutter pub get (paquets absents de son cache).
    if ($configText) {
        $configText = [regex]::Replace($configText,
            'file:///[A-Za-z]:/[^"]*?/Pub/Cache(?=[/"])', $expected.TrimEnd('/').Replace('$', '$$'),
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        [IO.File]::WriteAllText($config, $configText)
    }
    Set-Content -Path $marker -Value "$Vers (prepare)" -Encoding ascii
}
Write-Host "`nProjet pret pour $Vers$(if (-not $local) { ' (flutter pub get a la premiere compilation)' })." -ForegroundColor Green
