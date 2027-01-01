#requires -Version 7.2
param([Parameter(Mandatory)][string]$Godot,
    [ValidateSet('Logic','Window','Windows','Performance','All')][string]$Group='Logic',
    [string[]]$Only=@(),[int]$Timeout=180)
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot -Parent
$engine=(Get-Command $Godot -CommandType Application).Source
$logs=Join-Path $repo ('preview/tests-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+$PID)
New-Item -Type Directory -Path $logs|Out-Null
$window='patch_test','menu_test','window_test','news_test','release_dialog_test','study_test','history_test','portrait_test','playground_test','ui_test','dock_test','focus_test','shadows_test','runners_test','edge_test','encounter_album_test'
$windows='memory_probe','roam_native_test','layer_test'
$performance='flock_test','crowd_bench'
$fail=@()
$ran=0
$previousVerify=$env:MILKYFROG_VERIFY
try {
foreach($test in Get-ChildItem (Join-Path $repo 'game/tests/*.gd') | Sort-Object Name){
    $n=$test.BaseName
    if($n -notmatch '_test$' -and $n -notin $performance -and $n -notin $windows){continue}
    $type=if($n -in $windows){'Windows'}elseif($n -in $performance){'Performance'}elseif($n -in $window){'Window'}else{'Logic'}
    if($Only.Count){if($n -notin $Only){continue}}
    elseif($Group -eq 'All'){if($type -in 'Performance','Windows'){continue}}
    elseif($type -ne $Group){continue}
    $flags=if($type -in 'Window','Windows'){''}else{'--headless'}
    $userFlags='--verify'
    $env:MILKYFROG_VERIFY=(New-Item -Type Directory -Path (Join-Path $logs $n)).FullName
    if($n -in 'layer_test','roam_native_test'){
        $key=if($n -eq 'layer_test'){'layer-check'}else{'roam-check'}
        $env:MILKYFROG_VERIFY=(New-Item -Type Directory -Path (Join-Path $logs $key)).FullName
        $userFlags=if($n -eq 'roam_native_test'){'--test-roaming'}else{'--test-layer'}
    }
    $out=Join-Path $logs "$n.log"
    $ran++
    $p=Start-Process $engine -WorkingDirectory $repo -WindowStyle Hidden -ArgumentList "$flags --path game --script res://tests/$n.gd -- $userFlags" -RedirectStandardOutput $out -RedirectStandardError "$out.err" -PassThru
    $timedOut=!$p.WaitForExit($Timeout*1000)
    if($timedOut){$p.Kill();$p.WaitForExit()}
    $issue=Select-String -Path $out,"$out.err" -Pattern 'SCRIPT ERROR|^ERROR:|FAIL(ED)?[ :]|failures[: ]+[1-9]|[1-9]\d* failures(?:$|[.,])' | Select-Object -First 1
    if($timedOut -or $p.ExitCode -ne 0 -or $issue){
        $fail+=$n
        Write-Host "$n failed timeout=$timedOut exit=$($p.ExitCode) $issue"
    }else{Write-Host "$n OK"}
}
} finally {
    $env:MILKYFROG_VERIFY=$previousVerify
}
Write-Host "$ran tests, logs $logs"
if(!$ran -or $fail.Count){throw "Check selection or failures $fail"}
