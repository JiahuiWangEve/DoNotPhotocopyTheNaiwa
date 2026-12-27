#requires -Version 7.0
# PupVideoMask.cs needs the modern C# compiler and Math.Clamp from PowerShell 7.
param(
    [ValidateNotNullOrEmpty()][string]$FFmpeg = 'ffmpeg',
    [switch]$Preview,
    [ValidateNotNullOrEmpty()][string]$Source = (Join-Path $PSScriptRoot '../art-source/pup.gif'),
    [ValidateNotNullOrEmpty()][string]$Destination = (Join-Path $PSScriptRoot '../game/assets/laugh'),
    [ValidateNotNullOrEmpty()][string]$WorkDirectory = (Join-Path $PSScriptRoot '../pup_sequence')
)
# Preserve each of the original 28 variably-timed frames. Playback timing
# lives in the game. The atlas uses 7 columns, with two guard pixels per edge.
$ErrorActionPreference='Stop'
if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) { throw "Missing original GIF: $Source" }
$Source = (Resolve-Path -LiteralPath $Source).ProviderPath
$FFmpeg = (Get-Command -Name $FFmpeg -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$dest = (New-Item -ItemType Directory -Force -Path $Destination).FullName
$sheet = Join-Path $dest 'pup.png'
$outDir = (New-Item -ItemType Directory -Force -Path $WorkDirectory).FullName
$raw = Join-Path $outDir 'source.rgba'
$rgba = Join-Path $outDir 'atlas.rgba'
& $FFmpeg -nostdin -y -hide_banner -loglevel error -i $source -vsync 0 -f rawvideo -pix_fmt rgba $raw
if ($LASTEXITCODE -ne 0) { throw 'GIF decoding failed.' }
if (-not ('PupVideoMask' -as [type])) {
    Add-Type -LiteralPath (Join-Path $PSScriptRoot 'PupVideoMask.cs')
}
[PupVideoMask]::Build($raw,$rgba)
& $FFmpeg -nostdin -y -hide_banner -loglevel error -f rawvideo -pix_fmt rgba -s 1428x792 -i $rgba -frames:v 1 -update 1 $sheet
if ($LASTEXITCODE -ne 0) { throw 'Could not encode pup sheet.' }
if ($Preview) {
    & $FFmpeg -nostdin -y -hide_banner -loglevel error -f lavfi -i 'color=c=0x24303d:s=1428x792' -i $sheet -filter_complex '[0:v][1:v]overlay=format=rgb' -frames:v 1 -update 1 (Join-Path $outDir 'dark.png')
    if ($LASTEXITCODE -ne 0) { throw 'Dark preview failed.' }
    & $FFmpeg -nostdin -y -hide_banner -loglevel error -f lavfi -i 'color=c=0xf4ead8:s=1428x792' -i $sheet -filter_complex '[0:v][1:v]overlay=format=rgb' -frames:v 1 -update 1 (Join-Path $outDir 'light.png')
    if ($LASTEXITCODE -ne 0) { throw 'Light preview failed.' }
}
