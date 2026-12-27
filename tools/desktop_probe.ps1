$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class MilkyProbe {
 [DllImport("gdi32.dll")] public static extern int GetRgnBox(IntPtr h, [Out] int[] area);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, [Out] int[] area);
 [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(int x1,int y1,int x2,int y2);
 [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr h);
 [DllImport("gdi32.dll")] public static extern bool PtInRegion(IntPtr h, int x, int y);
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
 Write-Host "Region:" ([MilkyProbe]::GetWindowRgn($wnd,$reg)) "Open space passes through:" (![MilkyProbe]::PtInRegion($reg,32,549)) "Menu clickable:" ([MilkyProbe]::PtInRegion($reg,812,49)) "Timer clickable:" ([MilkyProbe]::PtInRegion($reg,791,638))
 $box = [int[]]::new(4)
 [void][MilkyProbe]::GetRgnBox($reg,$box)
 Write-Host "bounds" $box
 [void][MilkyProbe]::GetClientRect($wnd,$box)
 Write-Host "window" $box
 for($y=15;$y -lt $box[3];$y+=37) {
   $row=''
   for($x=7;$x -lt $box[2];$x+=20){
     if([MilkyProbe]::PtInRegion($reg,$x,$y)){$row+='#'}else{$row+='.'}
   }
   Write-Host $y $row
 }
 [void][MilkyProbe]::SetThreadDpiAwarenessContext($ctx)
 [void][MilkyProbe]::DeleteObject($reg)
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
