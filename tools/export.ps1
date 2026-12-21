# Builds builds/PirateGame.zip, ready to send to friends.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$godot = Join-Path $PSScriptRoot 'bin\godot\Godot_v4.8-stable_win64_console.exe'
$builds = Join-Path $root 'builds'
$folder = Join-Path $builds 'PirateGame'
if (Test-Path $folder) { Remove-Item -Recurse -Force $folder }
New-Item -ItemType Directory -Force $folder | Out-Null

& $godot --headless --path (Join-Path $root 'game') --import | Out-Null
$log = & $godot --headless --path (Join-Path $root 'game') --export-release 'Windows' (Join-Path $folder 'PirateGame.exe')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $folder 'PirateGame.exe'))) {
    $log | Write-Host
    throw 'Export failed.'
}
$zip = Join-Path $builds 'PirateGame.zip'
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $folder -DestinationPath $zip
Get-ChildItem $folder | ForEach-Object { '{0,12:N0}  {1}' -f $_.Length, $_.Name } | Write-Host
Write-Host $zip
