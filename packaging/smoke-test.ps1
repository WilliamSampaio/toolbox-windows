# Testa a pasta dist\toolbox gerada pelo build.ps1: sobe os dois apps com o
# Python embutido, comprime um PDF de verdade e confere o YT Downloader.
$ErrorActionPreference = 'Stop'

$App = Join-Path (Split-Path $PSScriptRoot -Parent) 'dist\toolbox'
$Py = Join-Path $App 'python\python.exe'
$env:PATH = (Join-Path $App 'ghostscript\bin') + ';' + $env:PATH
$Work = Join-Path ([IO.Path]::GetTempPath()) "toolbox-smoke-$PID"
New-Item -ItemType Directory -Force $Work | Out-Null

function Wait-Url([string]$Url) {
    for ($i = 0; $i -lt 60; $i++) {
        try { return Invoke-WebRequest $Url -UseBasicParsing -TimeoutSec 3 } catch { Start-Sleep 1 }
    }
    throw "nao respondeu: $Url"
}

Write-Host '>> imports e ffmpeg'
& $Py -c @'
import subprocess, fastapi, uvicorn, yt_dlp, ytmusicapi, imageio_ffmpeg
exe = imageio_ffmpeg.get_ffmpeg_exe()
subprocess.run([exe, '-version'], check=True, capture_output=True)
print('ok', yt_dlp.version.__version__, exe)
'@
if ($LASTEXITCODE -ne 0) { throw 'imports/ffmpeg falharam' }

Write-Host '>> ghostscript'
$pdf = Join-Path $Work 'teste.pdf'
& gswin64c -q -dNOPAUSE -dBATCH -sDEVICE=pdfwrite "-sOutputFile=$pdf" `
    -c '/Helvetica findfont 24 scalefont setfont 72 720 moveto (teste) show showpage'
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $pdf)) { throw 'ghostscript falhou' }

$procs = @(
    Start-Process $Py -PassThru -NoNewWindow -ArgumentList @(
        "`"$App\apps\pdf\server.py`"", '--port', '18000')
    Start-Process $Py -PassThru -NoNewWindow -ArgumentList @(
        '-m', 'uvicorn', 'main:app', '--app-dir', "`"$App\apps\yt-downloader\backend`"",
        '--port', '18001')
)
try {
    Write-Host '>> PDF Compressor'
    $health = (Wait-Url 'http://127.0.0.1:18000/api/health').Content | ConvertFrom-Json
    if (-not $health.ghostscript) { throw 'PDF Compressor nao achou o Ghostscript' }
    $r = Invoke-WebRequest 'http://127.0.0.1:18000/api/compress?quality=screen' -Method Post `
        -InFile $pdf -ContentType 'application/pdf' -UseBasicParsing
    $result = "$($r.Headers['X-Result'])"
    if ($r.StatusCode -ne 200 -or $result -notin 'compressed', 'original') {
        throw "compressao falhou: $($r.StatusCode)"
    }
    $index = Wait-Url 'http://127.0.0.1:18000/'
    if ($index.StatusCode -ne 200) { throw 'PDF Compressor: pagina inicial falhou' }

    Write-Host '>> YT Downloader'
    $yt = Wait-Url 'http://127.0.0.1:18001/'
    if ($yt.StatusCode -ne 200) { throw 'YT Downloader: pagina inicial falhou' }
    Write-Host '>> smoke test ok'
}
finally {
    $procs | Where-Object { -not $_.HasExited } | Stop-Process -Force
    Remove-Item -Recurse -Force $Work -ErrorAction SilentlyContinue
}
