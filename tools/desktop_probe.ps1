$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class MilkyProbe {
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, [Out] int[] area);
 [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(long xy);
 [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeoutW(IntPtr h, uint msg, IntPtr w, IntPtr l, uint flags, uint ms, out IntPtr reply);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);
 [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(int x1,int y1,int x2,int y2);
 [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr h);
 [DllImport("user32.dll")] public static extern int GetWindowRgn(IntPtr hwnd,IntPtr rgn);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
 [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hwnd, int idx);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
}
'@
$folder = Join-Path $env:APPDATA 'Godot\app_userdata\Milkyfrog\test_profile'
$exe=Join-Path $PSScriptRoot '..\dist\Milkyfrog.exe'
$log=Join-Path $PSScriptRoot '..\desktop-check.log'
$ready = Join-Path $folder 'desk.ready'
$p=Start-Process -FilePath $exe -ArgumentList @('--log-file',('"' + $log + '"'),'--quit-after','600','--','--test-profile') -PassThru -WindowStyle Hidden
try {
 $wnd=0
 for ($i=0; $i -lt 65 -and !$p.HasExited; $i++){
  if(Test-Path -LiteralPath $ready){
   $wnd=[IntPtr]([Int64](Get-Content -LiteralPath $ready -Raw))
   [uint32]$ownerid=0
   [void][MilkyProbe]::GetWindowThreadProcessId($wnd,[ref]$ownerid)
   if($ownerid -eq $p.Id) { break }
  }
  Start-Sleep -Milliseconds 150
 }
 if(!$wnd -or $p.Id -ne $ownerid) { throw 'No tray associated with this process' }
 Start-Sleep -Milliseconds 1000
 Write-Host "Tray connected. Visible:" ([MilkyProbe]::IsWindowVisible($wnd))
 Write-Host "Window flags:" ([MilkyProbe]::GetWindowLong($wnd,-20).ToString('X'))
 $reg = [MilkyProbe]::CreateRectRgn(0,0,0,0)
 $ctx=[MilkyProbe]::SetThreadDpiAwarenessContext([IntPtr](-4))
 try {
   if ([MilkyProbe]::GetWindowRgn($wnd,$reg) -ne 0) { throw 'The game window is clipped' }
   # The current mouse position determines the flag for the entire frame.
   # Confirm the real window selected by Windows from this separate process.
   $box = [int[]]::new(4)
   if (![MilkyProbe]::GetWindowRect($wnd,$box)) { throw 'Missing game window' }
   $x=($box[0]+$box[2]) -shr 1
   $y=($box[1]+$box[3]) -shr 1
   $pos=[IntPtr](($x -band 65535) -bor (($y -band 65535) -shl 16))
   $point=([long]$y -shl 32) -bor ([long]$x -band 4294967295L)
   $matched=$false
   for ($i=0; $i -lt 12 -and !$matched; $i++) {
     Start-Sleep -Milliseconds 70
     $reply=[IntPtr]::Zero
     if (![MilkyProbe]::SendMessageTimeoutW($wnd,0x84,[IntPtr]::Zero,$pos,2,200,[ref]$reply)) { continue }
     $native=([MilkyProbe]::GetWindowLong($wnd,-20) -band 0x80020) -eq 0x80020
     $through=$reply.ToInt64() -eq -1
     $matched=($native -eq $through) -and (!$through -or [MilkyProbe]::WindowFromPoint($point) -ne $wnd)
   }
   if (!$matched) { throw 'Godot and cross-process hit testing disagree' }
   Write-Host 'No clipping region. Native pointer passthrough:' $through
 } finally {
   [void][MilkyProbe]::SetThreadDpiAwarenessContext($ctx)
   [void][MilkyProbe]::DeleteObject($reg)
 }
 Set-Content -LiteralPath (Join-Path $folder 'hide.req') -Value '1' -NoNewline
 Start-Sleep -Milliseconds 850
 Write-Host "Hidden via tray request:" (![MilkyProbe]::IsWindowVisible($wnd))
 Set-Content -LiteralPath (Join-Path $folder 'show.req') -Value '1' -NoNewline
 Start-Sleep -Milliseconds 1100
 Write-Host "Direct recovery:" ([MilkyProbe]::IsWindowVisible($wnd))
 Set-Content -LiteralPath (Join-Path $folder 'hide.req') -Value '1' -NoNewline
 Start-Sleep -Milliseconds 810
 $p2=Start-Process -FilePath $exe -ArgumentList @('--quit-after','70','--','--test-profile') -PassThru -WindowStyle Hidden
 [void]$p2.WaitForExit(4800)
 Start-Sleep -Milliseconds 1700
 Get-ChildItem -LiteralPath $folder | Format-Table Name,Length
 Write-Host "Second instance exit:" $p2.HasExited "Original restored:" ([MilkyProbe]::IsWindowVisible($wnd))
 Set-Content -LiteralPath (Join-Path $folder 'desk.cmd') -Value 'quit' -NoNewline
 [void]$p.WaitForExit(6000)
 Start-Sleep -Milliseconds 600
 Write-Host "Clean quit:" $p.HasExited "Tray removed:" (!(Test-Path -LiteralPath $ready))
 $save = Get-Content -LiteralPath (Join-Path $folder 'milkyfrog.json') -Raw | ConvertFrom-Json
 Write-Host "Progress saved:" $save.progress "Species:" $save.counts.Length
} finally {
 if(Test-Path -LiteralPath $log){ Get-Content -LiteralPath $log -Tail 16 }
}
