# Monta a pasta portatil dist\toolbox com Python embutido, dependencias,
# Ghostscript e os dois apps (submodulos em apps\). Roda no Windows (x64).
#
#   .\packaging\build.ps1 [-Version 1.2.3.4] [-Python python]
#
# -Python precisa ser um Python 3.12 (mesma versao do Python embutido): e ele
# que roda o pip para instalar as dependencias no pacote.
param(
    [string]$Version = '0.0.0.0',
    [string]$Python = 'python'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # Invoke-WebRequest fica lento com a barra

$Root = Split-Path $PSScriptRoot -Parent
$Dist = Join-Path $Root 'dist'
$Out = Join-Path $Dist 'toolbox'
$Cache = Join-Path $Dist '.cache'
$PdfApp = Join-Path $Root 'apps\pdf-compressor-web'
$YtApp = Join-Path $Root 'apps\yt-downloader'

$PyVer = '3.12.10'
$PyUrl = "https://www.python.org/ftp/python/$PyVer/python-$PyVer-embed-amd64.zip"
$PySha = '4ACBED6DD1C744B0376E3B1CF57CE906F9DC9E95E68824584C8099A63025A3C3'

$GsTag = 'gs10080'
$GsUrl = "https://github.com/ArtifexSoftware/ghostpdl-downloads/releases/download/$GsTag/${GsTag}w64.exe"
$GsSha = '52A91B8BF09298788D7A57B9206127026C23EACD75405F0A131E26DC381DCE50'

function Get-Pinned([string]$Url, [string]$Sha, [string]$Dest) {
    if (-not (Test-Path $Dest) -or (Get-FileHash $Dest -Algorithm SHA256).Hash -ne $Sha) {
        Write-Host ">> baixando $Url"
        Invoke-WebRequest $Url -OutFile $Dest
    }
    $got = (Get-FileHash $Dest -Algorithm SHA256).Hash
    if ($got -ne $Sha) { throw "checksum invalido para ${Dest}: $got" }
}

function Invoke-Checked([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe falhou (codigo $LASTEXITCODE)" }
}

foreach ($app in $PdfApp, $YtApp) {
    if (-not (Test-Path (Join-Path $app '*'))) {
        throw "Submodulo vazio: $app. Rode: git submodule update --init"
    }
}

$pyMinor = & $Python -c 'import sys; print(*sys.version_info[:2], sep=chr(46))'
if ($pyMinor -ne '3.12') { throw "-Python precisa ser 3.12 (encontrado: $pyMinor)" }

$SevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source
if (-not $SevenZip) { $SevenZip = Join-Path $env:ProgramFiles '7-Zip\7z.exe' }
if (-not (Test-Path $SevenZip)) { throw '7-Zip nao encontrado (necessario para extrair o Ghostscript).' }

New-Item -ItemType Directory -Force $Cache | Out-Null
if (Test-Path $Out) { Remove-Item -Recurse -Force $Out }
New-Item -ItemType Directory -Force $Out | Out-Null

# 1. Python embutido
$pyZip = Join-Path $Cache 'python-embed.zip'
Get-Pinned $PyUrl $PySha $pyZip
Expand-Archive $pyZip (Join-Path $Out 'python')
# O ._pth define o sys.path do Python embutido; inclui o site-packages do pacote.
Set-Content (Join-Path $Out 'python\python312._pth') `
    "python312.zip`r`n.`r`nLib\site-packages`r`nimport site`r`n" -NoNewline -Encoding ascii

# 2. Dependencias do YT Downloader (o app de PDF usa so a biblioteca padrao)
Write-Host '>> instalando dependencias'
$site = Join-Path $Out 'python\Lib\site-packages'
Invoke-Checked $Python @('-m', 'pip', 'install', '--disable-pip-version-check',
    '--only-binary=:all:', '--target', $site,
    '-r', (Join-Path $YtApp 'backend\requirements.txt'))
Remove-Item -Recurse -Force (Join-Path $site 'bin') -ErrorAction SilentlyContinue

# 3. Ghostscript: extrai o instalador NSIS sem executa-lo. No Windows os
#    recursos (fontes, init) ficam embutidos na DLL, entao bin\ basta.
$gsExe = Join-Path $Cache 'gs-w64.exe'
Get-Pinned $GsUrl $GsSha $gsExe
$gsDir = Join-Path $Cache 'gs'
if (Test-Path $gsDir) { Remove-Item -Recurse -Force $gsDir }
Invoke-Checked $SevenZip @('x', '-y', '-bso0', "-o$gsDir", $gsExe)
New-Item -ItemType Directory -Force (Join-Path $Out 'ghostscript') | Out-Null
Copy-Item -Recurse (Join-Path $gsDir 'bin') (Join-Path $Out 'ghostscript\bin')
Get-ChildItem $gsDir -Filter 'LICENSE*' | Copy-Item -Destination (Join-Path $Out 'ghostscript')

# 4. Apps
$pdfOut = Join-Path $Out 'apps\pdf'
$ytOut = Join-Path $Out 'apps\yt-downloader'
New-Item -ItemType Directory -Force $pdfOut, $ytOut | Out-Null
Copy-Item (Join-Path $PdfApp 'server.py') $pdfOut
Copy-Item -Recurse (Join-Path $PdfApp 'web') $pdfOut
Copy-Item -Recurse (Join-Path $YtApp 'backend'), (Join-Path $YtApp 'frontend') $ytOut
Get-ChildItem (Join-Path $Out 'apps') -Recurse -Directory -Filter '__pycache__' |
    Remove-Item -Recurse -Force

# 5. Lancador
Copy-Item (Join-Path $PSScriptRoot 'launcher.py'), (Join-Path $PSScriptRoot 'Iniciar.bat'),
    (Join-Path $PSScriptRoot 'LEIA-ME.txt'), (Join-Path $PSScriptRoot 'toolbox.ico') $Out
Set-Content (Join-Path $Out 'VERSION.txt') $Version -Encoding ascii

# 6. Zip portatil
$zip = Join-Path $Dist "toolbox-windows-portable-$Version.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
Invoke-Checked $SevenZip @('a', '-tzip', '-mx=7', '-bso0', $zip, $Out)
Write-Host ">> pronto: $zip"
