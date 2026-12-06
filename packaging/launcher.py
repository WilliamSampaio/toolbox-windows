"""Inicia o PDF Compressor e o YT Downloader no Windows, sem WSL nem Docker.

Usa o Python embutido do pacote. Fechar esta janela (ou Ctrl+C) encerra os dois.
"""

import ctypes
import os
import socket
import subprocess
import sys
import time
import webbrowser

ROOT = os.path.dirname(os.path.abspath(__file__))
PYTHON = os.path.join(ROOT, 'python', 'python.exe')
HOST = os.environ.get('APPS_HOST', '127.0.0.1')
PDF_PORT = int(os.environ.get('PDF_PORT', '8000'))
YT_PORT = int(os.environ.get('YT_PORT', '8001'))


def port_busy(port):
    with socket.socket() as s:
        s.settimeout(0.5)
        return s.connect_ex(('127.0.0.1', port)) == 0


def port_free(port):
    if port_busy(port):
        return False
    # Ninguem responde, mas o Windows pode ter reservado a porta (Hyper-V/WSL).
    with socket.socket() as s:
        try:
            s.bind((HOST, port))
        except OSError:
            return False
    return True


def pick_port(name, wanted, taken=()):
    """Devolve a porta pedida ou, se estiver ocupada, a proxima livre."""
    for port in range(wanted, min(wanted + 100, 65536)):
        if port not in taken and port_free(port):
            if port != wanted:
                print('AVISO: a porta %d esta ocupada por outro programa; '
                      '%s vai usar a %d.' % (wanted, name, port), flush=True)
            return port
    return wanted


def setup_console():
    """Desliga o QuickEdit e troca o icone do Python na janela do console.

    Com o QuickEdit ligado, um clique na janela inicia uma selecao de texto e o
    Windows trava quem escreve nela: os servidores param ao gravar o log e as
    requisicoes ficam penduradas ate alguem apertar Esc.
    """
    from ctypes import wintypes
    kernel32 = ctypes.WinDLL('kernel32')
    user32 = ctypes.WinDLL('user32')
    kernel32.GetStdHandle.restype = wintypes.HANDLE
    kernel32.GetConsoleMode.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
    kernel32.SetConsoleMode.argtypes = [wintypes.HANDLE, wintypes.DWORD]
    kernel32.GetConsoleWindow.restype = wintypes.HWND
    user32.LoadImageW.restype = wintypes.HANDLE
    user32.LoadImageW.argtypes = [wintypes.HINSTANCE, wintypes.LPCWSTR, wintypes.UINT,
                                  ctypes.c_int, ctypes.c_int, wintypes.UINT]
    user32.SendMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]

    stdin = kernel32.GetStdHandle(wintypes.DWORD(-10))  # STD_INPUT_HANDLE
    mode = wintypes.DWORD()
    if kernel32.GetConsoleMode(stdin, ctypes.byref(mode)):
        # Sem ENABLE_QUICK_EDIT_MODE (0x40); ENABLE_EXTENDED_FLAGS (0x80) aplica a troca.
        kernel32.SetConsoleMode(stdin, (mode.value & ~0x40) | 0x80)

    kernel32.SetConsoleTitleW('Toolbox (PDF + YT)')
    window = kernel32.GetConsoleWindow()
    if window:
        for kind, size in ((0, 16), (1, 32)):  # ICON_SMALL, ICON_BIG
            # IMAGE_ICON = 1, LR_LOADFROMFILE = 0x10, WM_SETICON = 0x80
            icon = user32.LoadImageW(None, os.path.join(ROOT, 'toolbox.ico'), 1, size, size, 0x10)
            if icon:
                user32.SendMessageW(window, 0x80, kind, icon)


def build_apps():
    pdf_port = pick_port('PDF Compressor', PDF_PORT, taken=(YT_PORT,))
    yt_port = pick_port('YT Downloader', YT_PORT, taken=(pdf_port,))
    return [
        ('PDF Compressor', pdf_port, [
            PYTHON, os.path.join(ROOT, 'apps', 'pdf', 'server.py'),
            '--host', HOST, '--port', str(pdf_port),
        ]),
        ('YT Downloader', yt_port, [
            PYTHON, '-m', 'uvicorn', 'main:app',
            '--app-dir', os.path.join(ROOT, 'apps', 'yt-downloader', 'backend'),
            '--host', HOST, '--port', str(yt_port),
        ]),
    ]


def wait_port(port, proc, timeout=60):
    end = time.time() + timeout
    while time.time() < end:
        if proc.poll() is not None:
            return False
        if port_busy(port):
            return True
        time.sleep(0.3)
    return False


def main():
    setup_console()
    env = dict(os.environ)
    # Ghostscript embutido, achado pelo server.py via shutil.which('gswin64c').
    env['PATH'] = os.path.join(ROOT, 'ghostscript', 'bin') + os.pathsep + env.get('PATH', '')
    env['PYTHONUNBUFFERED'] = '1'

    procs = []
    for name, port, cmd in build_apps():
        print('Iniciando %s na porta %d...' % (name, port), flush=True)
        procs.append((name, port, subprocess.Popen(cmd, cwd=ROOT, env=env)))

    browser_host = '127.0.0.1' if HOST in ('0.0.0.0', '') else HOST
    for name, port, proc in procs:
        if wait_port(port, proc):
            url = 'http://%s:%d/' % (browser_host, port)
            print('%s pronto: %s' % (name, url), flush=True)
            webbrowser.open(url)
        else:
            print('ERRO: %s nao iniciou. Veja as mensagens acima.' % name, flush=True)

    if not any(p.poll() is None for _, _, p in procs):
        input('\nNada esta rodando. Pressione Enter para sair.')
        return

    print('\nPronto. Deixe esta janela aberta; feche-a (ou Ctrl+C) para encerrar.\n',
          flush=True)
    try:
        while any(p.poll() is None for _, _, p in procs):
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    finally:
        for _, _, p in procs:
            if p.poll() is None:
                p.terminate()


if __name__ == '__main__':
    sys.exit(main())
