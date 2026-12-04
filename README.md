# toolbox-windows

Instalador para Windows (sem WSL, sem Docker, sem instalar Python) de dois apps web locais:

| App | Repositório | Endereço |
| --- | --- | --- |
| PDF Compressor (comprimir PDF, PDF → JPG) | [pdf-compressor-web](https://github.com/WilliamSampaio/pdf-compressor-web) | http://127.0.0.1:8000 |
| YT Downloader | [yt-downloader](https://github.com/WilliamSampaio/yt-downloader) | http://127.0.0.1:8001 |

## Download

Baixe a versão mais recente em **[Releases](https://github.com/WilliamSampaio/toolbox-windows/releases/latest)**:

- `toolbox-windows-setup-<versão>.exe`: instalador. Instala para o usuário atual (não pede
  administrador), cria atalho no menu Iniciar e, opcionalmente, na área de trabalho.
- `toolbox-windows-portable-<versão>.zip`: versão portátil. Extraia e rode `Iniciar.bat`.

Ao abrir, uma janela de console sobe os dois apps e o navegador abre sozinho.
Feche a janela para encerrar. O Windows SmartScreen pode avisar na primeira execução
(os executáveis não são assinados): **Mais informações → Executar assim mesmo**.

## Como funciona

Os apps são submódulos em [`apps/`](apps/). A action
[`build-windows.yml`](.github/workflows/build-windows.yml) roda num runner Windows:

1. atualiza os submódulos para o último commit da `main` de cada app;
2. [`packaging/build.ps1`](packaging/build.ps1) monta `dist\toolbox` com o Python 3.12
   embutido oficial, as dependências do YT Downloader (o ffmpeg vem do `imageio-ffmpeg`),
   o Ghostscript (extraído do instalador oficial) e os apps; downloads têm SHA-256 fixo;
3. [`packaging/smoke-test.ps1`](packaging/smoke-test.ps1) sobe os dois apps e comprime um PDF de verdade;
4. [`packaging/installer.iss`](packaging/installer.iss) gera o instalador com Inno Setup;
5. publica uma release `v<ano>.<mês>.<dia>.<execução>` com o instalador e o zip.

Roda a cada push na `main`, toda segunda-feira (para pegar o `yt-dlp` mais novo) e
manualmente em **Actions → Build Windows → Run workflow**.

## Build local (Windows)

Requer Python 3.12, 7-Zip e, para o instalador, Inno Setup 6.

```powershell
git clone --recurse-submodules https://github.com/WilliamSampaio/toolbox-windows
cd toolbox-windows
.\packaging\build.ps1
.\packaging\smoke-test.ps1
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" packaging\installer.iss
```

## Licença

Os scripts de empacotamento deste repositório são distribuídos sob a licença MIT.
Veja o arquivo [LICENSE](LICENSE).

O pacote gerado inclui Python (PSF), Ghostscript (AGPL-3.0, Artifex), ffmpeg (via imageio-ffmpeg),
yt-dlp (Unlicense) e as bibliotecas listadas em
`apps/yt-downloader/backend/requirements.txt`.
