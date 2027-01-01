#requires -Version 7.2
# Read counters for an already-running game. No profiles, network or changes to the process.
param(
    [Parameter(Mandatory)][int]$GameId,
    [int]$HelperId=0,
    [ValidateRange(0,600)][int]$Warmup=30,
    [ValidateRange(1,3600)][int]$Seconds=120,
    [ValidateRange(1,20)][int]$Repeats=3,
    [string]$Scenario='',
    [string]$OutputFile
)
$ErrorActionPreference='Stop'
$game=Get-Process -Id $GameId
if($game.ProcessName -ne 'Milkyfrog'){throw 'Choose the PID of Milkyfrog.exe'}
$processes=@($game)
if($HelperId){
    $helper=Get-Process -Id $HelperId
    if($helper.ProcessName -ne 'MilkyDesk' -or (Split-Path $helper.Path) -ne (Split-Path $game.Path)){
        throw 'Choose MilkyDesk.exe from the same game folder'
    }
    $processes+=$helper
}
$cores=[Environment]::ProcessorCount
function Get-CounterSnapshot {
    foreach($proc in $processes){
        $proc.Refresh()
        if($proc.HasExited){throw 'Process exited before sampling finished'}
        [pscustomobject]@{Time=$proc.TotalProcessorTime.TotalSeconds;PrivateMiB=$proc.PrivateMemorySize64/1MB}
    }
}
$rows=foreach($run in 1..$Repeats){
    Start-Sleep -Seconds $Warmup
    $base=@(Get-CounterSnapshot)
    $peak=@($base.PrivateMiB)
    $watch=[Diagnostics.Stopwatch]::StartNew()
    for($i=0;$i -lt $Seconds;$i++){
        Start-Sleep -Seconds 1
        $now=@(Get-CounterSnapshot)
        for($j=0;$j -lt $now.Count;$j++){$peak[$j]=[Math]::Max($peak[$j],$now[$j].PrivateMiB)}
    }
    $elapsed=$watch.Elapsed.TotalSeconds
    for($j=0;$j -lt $now.Count;$j++){
        $cpu=($now[$j].Time-$base[$j].Time)*100/($elapsed*$cores)
        [pscustomobject]@{Scenario=$Scenario;Run=$run;Version=$game.FileVersionInfo.ProductVersion
            Process=$processes[$j].ProcessName;Cores=$cores;Seconds=[math]::Round($elapsed,2)
            CpuPercent=[math]::Round($cpu,3);PeakPrivateMiB=[math]::Round($peak[$j],1)}
    }
}
if($OutputFile){$rows | Export-Csv -NoTypeInformation -LiteralPath $OutputFile -NoClobber}
$rows
