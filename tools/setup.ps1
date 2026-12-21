# Downloads everything needed to build the game into tools/bin (ignored by git).
# Safe to rerun: finished parts are skipped.
#   -SkipTemplates   leave out the 1.3 GB export templates (only needed by export.ps1)
#   -SkipSteam       leave out the Steam add-on (it crashes on GitHub's test machines, which have no Steam)
param([switch]$SkipTemplates, [switch]$SkipSteam)
$ErrorActionPreference = 'Stop'

$version = '4.8-stable'
$release = "https://github.com/godotengine/godot/releases/download/$version"
$bin = Join-Path $PSScriptRoot 'bin'
$cache = Join-Path $bin 'downloads'
$godotDir = Join-Path $bin 'godot'
New-Item -ItemType Directory -Force $cache, $godotDir | Out-Null

function Get-Download($url, $name) {
    $target = Join-Path $cache $name
    if (-not (Test-Path $target)) {
        Write-Host "Downloading $name"
        & curl.exe --fail --location --silent --show-error --retry 3 --output "$target.part" $url
        if ($LASTEXITCODE -ne 0) { throw "Download failed: $url" }
        Move-Item "$target.part" $target
    }
    return $target
}

function Test-Sha512($file, $sums) {
    $name = Split-Path $file -Leaf
    $line = Get-Content $sums | Where-Object { $_ -match "\s\*?$([regex]::Escape($name))$" } | Select-Object -First 1
    if (-not $line) { throw "No checksum published for $name" }
    $actual = (Get-FileHash $file -Algorithm SHA512).Hash
    if ($actual -ne ($line -split '\s+')[0]) {
        Remove-Item $file
        throw "Checksum mismatch for $name. The file was removed; run setup again."
    }
}

function Expand-Into($zip, $folder) {
    # tar.exe reads zip files and is far faster than Expand-Archive.
    New-Item -ItemType Directory -Force $folder | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xf $zip -C $folder
    if ($LASTEXITCODE -ne 0) { throw "Could not unpack $zip" }
}

$sums = Get-Download "$release/SHA512-SUMS.txt" 'SHA512-SUMS.txt'

if (-not (Test-Path (Join-Path $godotDir "Godot_v${version}_win64_console.exe"))) {
    $zip = Get-Download "$release/Godot_v${version}_win64.exe.zip" "Godot_v${version}_win64.exe.zip"
    Test-Sha512 $zip $sums
    Expand-Into $zip $godotDir
    # Keeps Godot's own settings and templates in this folder instead of the user profile.
    New-Item -ItemType File -Force (Join-Path $godotDir '._sc_') | Out-Null
}

if (-not $SkipTemplates) {
    $templates = Join-Path $godotDir 'editor_data\export_templates\4.8.stable'
    if (-not (Test-Path (Join-Path $templates 'windows_release_x86_64.exe'))) {
        $tpz = Get-Download "$release/Godot_v${version}_export_templates.tpz" "Godot_v${version}_export_templates.tpz"
        Test-Sha512 $tpz $sums
        New-Item -ItemType Directory -Force $templates | Out-Null
        & "$env:SystemRoot\System32\tar.exe" -xf $tpz -C $templates --strip-components 1 `
            'templates/version.txt' 'templates/windows_release_x86_64.exe' 'templates/windows_release_x86_64_console.exe'
        if ($LASTEXITCODE -ne 0) { throw 'Could not unpack the export templates' }
        Remove-Item $tpz
    }
}
# Lets friends connect through Steam. The game still runs without it.
$steamDir = Join-Path $PSScriptRoot '..\game\addons\godotsteam'
if (-not $SkipSteam -and -not (Test-Path (Join-Path $steamDir 'godotsteam.gdextension'))) {
    $steamHash = 'D4358888959A03F4DF0C71AAFBCDCA8F34B8CB9D4522AA5C8454F0E9E3DEBBF7'
    $zip = Get-Download 'https://codeberg.org/godotsteam/godotsteam/releases/download/v4.24-gde/godotsteam-4.24-gdextension-plugin-4.4.zip' 'godotsteam.zip'
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $steamHash) {
        Remove-Item $zip
        throw 'Checksum mismatch for GodotSteam. The file was removed; run setup again.'
    }
    $unpacked = Join-Path $cache 'godotsteam'
    Expand-Into $zip $unpacked
    New-Item -ItemType Directory -Force $steamDir | Out-Null
    foreach ($part in 'win64', 'godotsteam.gdextension', 'license.md') {
        Copy-Item (Join-Path $unpacked "addons\godotsteam\$part") $steamDir -Recurse -Force
    }
}
Write-Host 'Setup complete.'
