# The original recording is not bundled. Supply it with -Source.
# FFmpeg is resolved via PATH unless -FFmpeg points to a specific executable.
param(
    [Parameter(Mandatory, Position=0)]
    [ValidateNotNullOrEmpty()][string]$Source,
    [ValidateNotNullOrEmpty()][string]$FFmpeg = 'ffmpeg',
    [ValidateNotNullOrEmpty()][string]$Destination = (Join-Path $PSScriptRoot '../game/assets/laugh')
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) { throw "Missing original video: $Source" }
$Source = (Resolve-Path -LiteralPath $Source).ProviderPath
$ff = (Get-Command -Name $FFmpeg -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$dest = (New-Item -ItemType Directory -Force -Path $Destination).FullName
& $ff -nostdin -hide_banner -loglevel error -y -i $source -an -filter_threads 4 -vf "trim=start_frame=30:end_frame=462,setpts=PTS-STARTPTS,scale=360:492:flags=lanczos:in_color_matrix=bt709,format=rgba,colorkey=0xFCFCFC:0.037:0.029,scale=160:218:flags=lanczos,format=gbrap,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='min(alpha(X,Y),if(gte(Y,178),clip(max(155-g(X,Y),r(X,Y)-b(X,Y)-39)*10,0,255),255))',format=rgba,pad=164:222:2:2:color=black@0,tile=12x12:nb_frames=144:color=black@0" -vsync 0 -frames:v 3 -start_number 0 (Join-Path $dest 'laugh%d.png')
if($LASTEXITCODE -ne 0){throw 'Video conversion failed.'}
& $ff -nostdin -hide_banner -loglevel error -y -i $source -ss 1.0 -t 14.4 -vn -ac 1 -ar 24000 -af "afade=t=in:st=0:d=0.03,afade=t=out:st=14.0:d=0.35" -c:a pcm_s16le (Join-Path $dest 'laugh.wav')
if ($LASTEXITCODE -ne 0) { throw 'Audio conversion failed.' }
Get-ChildItem -LiteralPath $dest | Format-Table -Property Name,Length
