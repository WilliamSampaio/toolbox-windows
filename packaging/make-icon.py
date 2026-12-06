"""Gera packaging/toolbox.ico (documento + play). Requer Pillow.

    python packaging/make-icon.py

O .ico fica versionado; rode de novo so para mudar o desenho.
"""

from pathlib import Path

from PIL import Image, ImageDraw

SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]
OUT = Path(__file__).with_name('toolbox.ico')


def draw(size):
    # Desenha ampliado numa grade de 256 unidades e reduz, para suavizar as bordas.
    big = max(1024, size * 8)
    k = big / 256
    small = size <= 24  # nos tamanhos minimos, menos detalhe e selo maior

    def box(*v):
        return [n * k for n in v]

    def pts(*v):
        return [(x * k, y * k) for x, y in v]

    # Fundo: quadrado arredondado com degrade indigo.
    top, bottom = (109, 76, 255), (49, 27, 146)
    strip = Image.new('RGBA', (1, 256))
    for y in range(256):
        t = y / 255
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box(4, 4, 252, 252), 56 * k, fill=255)
    img = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    img.paste(strip.resize((big, big)), (0, 0), mask)
    d = ImageDraw.Draw(img)

    # Documento com o canto dobrado.
    d.polygon(pts((56, 36), (140, 36), (184, 80), (184, 212), (56, 212)), fill='#ffffff')
    d.polygon(pts((140, 36), (184, 80), (140, 80)), fill='#b9a8ff')
    if not small:
        for y, right in ((104, 160), (130, 128), (156, 108)):
            d.rounded_rectangle(box(76, y, right, y + 12), 6 * k, fill='#c9c3e6')

    # Selo com o play.
    cx, cy, r = (164, 164, 76) if small else (172, 172, 60)
    ring = 12
    d.ellipse(box(cx - r - ring, cy - r - ring, cx + r + ring, cy + r + ring), fill='#3a2299')
    d.ellipse(box(cx - r, cy - r, cx + r, cy + r), fill='#ff4d5e')
    s = r * 0.5
    d.polygon(pts((cx - s * 0.75, cy - s), (cx - s * 0.75, cy + s), (cx + s * 1.1, cy)), fill='#ffffff')

    # O anel do selo nao pode vazar do fundo arredondado.
    clipped = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    clipped.paste(img, (0, 0), mask)
    return clipped.resize((size, size), Image.LANCZOS)


if __name__ == '__main__':
    images = [draw(s) for s in SIZES]
    images[-1].save(OUT, sizes=[(s, s) for s in SIZES], append_images=images[:-1])
    print(OUT)
