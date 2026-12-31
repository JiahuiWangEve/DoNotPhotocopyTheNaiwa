param(
    [string]$Out = (Join-Path $PSScriptRoot '..\dist\MilkyDesk.exe'),
    [string]$ToolchainBin = $env:MINGW_BIN
)
$ErrorActionPreference = 'Stop'
$previous = $env:PATH
$resources = Join-Path $PSScriptRoot ('.milky-icon-' + [Guid]::NewGuid().ToString('N') + '.o')
try {
    if ($ToolchainBin) { $env:PATH = (Resolve-Path -LiteralPath $ToolchainBin).Path + ';' + $previous }
    $compiler = (Get-Command 'g++.exe' -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $windres = Join-Path (Split-Path -Parent $compiler) 'windres.exe'
    if (!(Test-Path -LiteralPath $windres -PathType Leaf) -or (& $compiler -dumpmachine) -notmatch '^x86_64-.*mingw') {
        throw 'Please install MinGW-w64 x64 with windres and pass its bin folder using -ToolchainBin.'
    }
    $Out = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out)
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Out) | Out-Null
    & $windres -I (Join-Path $PSScriptRoot '..\game\assets') -i (Join-Path $PSScriptRoot 'MilkyDesk.rc') -O coff -o $resources
    if ($LASTEXITCODE -ne 0) { throw "MilkyDesk icon resource build failed ($LASTEXITCODE)" }
    & $compiler -std=c++14 -O2 -Wall -Wextra -s -static -mwindows -municode -finput-charset=UTF-8 -DUNICODE -D_UNICODE -D_WIN32_WINNT=0x0601 (Join-Path $PSScriptRoot 'MilkyDesk.cpp') $resources -o $Out -lwindowscodecs -lole32 -luuid -lshell32 -luser32 -lwtsapi32
    if ($LASTEXITCODE -ne 0) { throw "MilkyDesk build failed ($LASTEXITCODE)" }
} finally {
    $env:PATH = $previous
    if (Test-Path -LiteralPath $resources -PathType Leaf) { Remove-Item -LiteralPath $resources }
}
