param([string]$Engine = $env:GODOT_EXE,[switch]$ShowDesktop)
$ErrorActionPreference='Stop'
if ([string]::IsNullOrWhiteSpace($Engine)) {
    $localEngine = Join-Path $PSScriptRoot 'engine\Godot_v4.6.3-stable_win64_console.exe'
    if (Test-Path -LiteralPath $localEngine -PathType Leaf) {
        $Engine = $localEngine
    } else {
        $godot = Get-Command -Name 'Godot_v4.6.3-stable_win64_console.exe','godot4.exe','godot.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $godot) { throw 'Pass the Godot 4.6.3 executable with -Engine or set GODOT_EXE.' }
        $Engine = $godot.Source
    }
}
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
if (-not (Test-Path -LiteralPath (Join-Path $root 'dist\MilkyDesk.exe') -PathType Leaf)) {
    throw 'Build or restore dist\MilkyDesk.exe before testing the desktop layer.'
}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class LayerProbe {
 [DllImport("user32.dll")] public static extern IntPtr GetShellWindow();
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr w, uint op);
 [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr w);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr w);
 [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr w, int cmd);
 [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr w, int id);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent,IntPtr prev,string name,string title);
 public static IntPtr Host(){
    IntPtr p=GetShellWindow(), h=IntPtr.Zero;
    if(FindWindowEx(p,h,"SHELLDLL_DefView",null)!=IntPtr.Zero)return p;
    while((h=FindWindowEx(IntPtr.Zero,h,"WorkerW",null))!=IntPtr.Zero){
        if(FindWindowEx(h,IntPtr.Zero,"SHELLDLL_DefView",null)!=IntPtr.Zero)return h;
    }
    return p;
 }
 public static int Position(IntPtr w){
    IntPtr obj=GetWindow(w,0);
    for(int i=0;obj!=IntPtr.Zero && i<4096;i++,obj=GetWindow(obj,2)) if(w==obj)return i;
    return -1;
 }
}
'@
$folder=Join-Path $root ('verify14\layer-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $folder -Force
$log=Join-Path $folder 'probe.log'
$previousVerify = $env:MILKYFROG_VERIFY
try {
    $env:MILKYFROG_VERIFY=$folder
    $p=Start-Process -FilePath $Engine -ArgumentList @('--path', ('"'+$root+'\game"'),'--log-file',('"'+$log+'"'),'--quit-after','1350','--script','res://tests/layer_test.gd') -PassThru -WindowStyle Hidden
} finally {
    $env:MILKYFROG_VERIFY=$previousVerify
}
function Test-GameLayer([string]$Step,[bool]$Behind=$true) {
    $hostWindow=[LayerProbe]::Host()
    $deskPos=[LayerProbe]::Position($hostWindow)
    $gamePos=[LayerProbe]::Position($wnd)
    $visible=[LayerProbe]::IsWindowVisible($wnd)
    $top=([LayerProbe]::GetWindowLong($wnd,-20) -band 8) -ne 0
    $iconic=[LayerProbe]::IsIconic($wnd)
    Write-Host "$Step visible=$visible minimized=$iconic topmost=$top position=$gamePos desktop=$deskPos"
    if(!$visible -or $iconic -or $top -eq $Behind -or $gamePos -lt 0 -or ($Behind -and $gamePos -ne $deskPos-1)){throw "Layer mismatch at $Step"}
}
try {
    $ready=Join-Path $folder 'desk.ready'
    for($i=0;$i -lt 90 -and !(Test-Path -LiteralPath $ready) -and !$p.HasExited;$i++){Start-Sleep -Milliseconds 160}
    if(!(Test-Path -LiteralPath $ready)){throw 'Missing tray window'}
    $wnd=[IntPtr]([Int64](Get-Content -LiteralPath $ready -Raw))
    Start-Sleep -Milliseconds 1150
    Test-GameLayer 'Desktop'
    [void][LayerProbe]::ShowWindowAsync($wnd,6)
    Start-Sleep -Milliseconds 1150
    Test-GameLayer 'Restore our minimized window'
    if($ShowDesktop -and [LayerProbe]::GetForegroundWindow() -notin @([LayerProbe]::Host(),[LayerProbe]::GetShellWindow())){
        $shell=New-Object -ComObject Shell.Application
        $shell.ToggleDesktop()
        try {
            Start-Sleep -Milliseconds 1450
            Test-GameLayer 'Show Desktop'
        } finally {
            $shell.ToggleDesktop()
        }
        Start-Sleep -Milliseconds 1200
        Test-GameLayer 'Restore open apps'
    }
    Set-Content -LiteralPath "$folder\hide.req" -NoNewline -Value '1'
    Start-Sleep -Milliseconds 750
    if([LayerProbe]::IsWindowVisible($wnd)){throw 'Unexpectedly unhid a manual tray hide'}
    Set-Content -LiteralPath "$folder\show.req" -NoNewline -Value '1'
    Start-Sleep -Milliseconds 1400
    Test-GameLayer 'Tray opens controls' $false
    Set-Content -LiteralPath "$folder\collapse.test" -NoNewline -Value '1'
    Start-Sleep -Milliseconds 1100
    Test-GameLayer 'Fold returns to desktop'
    Set-Content -LiteralPath "$folder\behind.test" -NoNewline -Value '1'
    Start-Sleep -Milliseconds 1100
    Test-GameLayer 'Turn off desktop mode' $false
} finally {
    if(!$p.HasExited){
        Set-Content -LiteralPath "$folder\desk.cmd" -NoNewline -Value 'quit'
        [void]$p.WaitForExit(5500)
    }
    if(Test-Path -LiteralPath $log){Get-Content -LiteralPath $log -Tail 12}
    Write-Host 'Exit code' $p.ExitCode
}
