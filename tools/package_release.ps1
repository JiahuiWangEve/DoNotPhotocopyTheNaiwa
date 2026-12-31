# Requires PowerShell 7 on Windows. Only the signing computer needs this tool.
param([switch]$InitKey, [switch]$ShowKey)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$keyName = "Milkyfrog.Release.1"
if (-not [Security.Cryptography.CngKey]::Exists($keyName)) {
    if (-not $InitKey) { throw "Release signing key missing. Use -InitKey only for a new distribution." }
    $config = [Security.Cryptography.CngKeyCreationParameters]::new()
    $config.KeyUsage = [Security.Cryptography.CngKeyUsages]::Signing
    $config.ExportPolicy = [Security.Cryptography.CngExportPolicies]::AllowExport
    $config.Parameters.Add([Security.Cryptography.CngProperty]::new("Length",[BitConverter]::GetBytes([int]3072),0))
    $key = [Security.Cryptography.CngKey]::Create([Security.Cryptography.CngAlgorithm]::Rsa,$keyName,$config)
} else {
    $key = [Security.Cryptography.CngKey]::Open($keyName)
}
$rsa = [Security.Cryptography.RSACng]::new($key)
try {
    $publicKey = $rsa.ExportSubjectPublicKeyInfoPem().Replace([string][char]13,"")
    if ($ShowKey -or $InitKey) { Write-Output $publicKey; return }
    if (-not (Get-Content -Raw "$root/game/scripts/package_key.gd").Replace([string][char]13,"").Contains($publicKey)) {
        throw "The release key differs from the public key in the game."
    }
    $project = Get-Content -Raw -LiteralPath "$root/game/project.godot"
    $v = [Regex]::Match($project,'(?m)^config/version="([0-9]+\.[0-9]+\.[0-9]+)"').Groups[1].Value
    $dist = Join-Path $root "dist"
    if (-not $v -or (Get-Item "$dist/Milkyfrog.exe").VersionInfo.ProductVersion -ne "$v.0") {throw "Build the current version first."}
    $files = @("Milkyfrog.exe","MilkyDesk.exe","README.txt","玩法说明.txt","Godot-LICENSES.txt")
    $folder = Join-Path $root "release"
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    $out = Join-Path $folder "Milkyfrog-$v-Windows-x64.zip"
    $lf = [string][char]10
    $message = "Milkyfrog v$v"
    foreach ($file in $files) {
        $h = (Get-FileHash -LiteralPath "$dist/$file" -Algorithm SHA256).Hash.ToLowerInvariant()
        $message += $lf + $h
    }
    $sig = $rsa.SignData([Text.Encoding]::UTF8.GetBytes($message),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $trailer = [Text.Encoding]::UTF8.GetBytes($lf + "Milkyfrog-Signature v$v " + [Convert]::ToBase64String($sig))
    $stream = [IO.File]::Open($out,[IO.FileMode]::Create,[IO.FileAccess]::Write)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$false,[Text.Encoding]::UTF8)
        try {
            foreach ($file in $files) {
                $e = $zip.CreateEntry($file,[IO.Compression.CompressionLevel]::Optimal)
                $e.LastWriteTime = [DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
                $to = $e.Open()
                $from = [IO.File]::OpenRead("$dist/$file")
                try {
                    $from.CopyTo($to)
                    if ($file -eq "README.txt") { $to.Write($trailer,0,$trailer.Length) }
                } finally { $from.Dispose(); $to.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    Copy-Item -LiteralPath $out -Destination "$folder/Milkyfrog-Windows-x64.zip" -Force
    Write-Output ("Milkyfrog-ZIP " + (Get-Item $out).Length + " " + (Get-FileHash $out).Hash.ToLowerInvariant())
} finally { $rsa.Dispose(); $key.Dispose() }
