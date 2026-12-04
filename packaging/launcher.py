"""Inicia o PDF Compressor e o YT Downloader no Windows, sem WSL nem Docker.

Usa o Python embutido do pacote. Fechar esta janela (ou Ctrl+C) encerra os dois.
"""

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

APPS = [
    ('PDF Compressor', PDF_PORT, [
        PYTHON, os.path.join(ROOT, 'apps', 'pdf', 'server.py'),
        '--host', HOST, '--port', str(PDF_PORT),
    ]),
    ('YT Downloader', YT_PORT, [
        PYTHON, '-m', 'uvicorn', 'main:app',
        '--app-dir', os.path.join(ROOT, 'apps', 'yt-downloader', 'backend'),
        '--host', HOST, '--port', str(YT_PORT),
    ]),
]


def port_busy(port):
    with socket.socket() as s:
        s.settimeout(0.5)
        return s.connect_ex(('127.0.0.1', port)) == 0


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
    env = dict(os.environ)
    # Ghostscript embutido, achado pelo server.py via shutil.which('gswin64c').
    env['PATH'] = os.path.join(ROOT, 'ghostscript', 'bin') + os.pathsep + env.get('PATH', '')
    env['PYTHONUNBUFFERED'] = '1'

    procs = []
    for name, port, cmd in APPS:
        if port_busy(port):
            print('ERRO: a porta %d (%s) ja esta em uso. Feche o outro programa '
                  'ou defina outra porta (PDF_PORT / YT_PORT).' % (port, name))
            continue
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
