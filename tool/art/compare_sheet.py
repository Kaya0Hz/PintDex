"""Build a side-by-side sheet of existing spray icons and the generated UI kit.

    python3 tool/art/compare_sheet.py OUT.png
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CELL = 150
BG = (128, 128, 128, 255)

EXISTING = [
    'assets/main-page-icon-v2.png',
    'assets/purple-heart-icon-v1.png',
    'assets/search-beer-icon-v2.png',
    'assets/stats-button-icon-v1.png',
    'assets/green-heart.png',
    'assets/star-purple.png',
    'assets/tracked-green.png',
    'assets/lightning-green.png',
]


def tile(path: Path, size: tuple[int, int] = (CELL, CELL)) -> Image.Image:
    img = Image.open(path).convert('RGBA')
    img.thumbnail((size[0] - 10, size[1] - 10), Image.Resampling.LANCZOS)
    cell = Image.new('RGBA', size, BG)
    cell.alpha_composite(img, ((size[0] - img.width) // 2, (size[1] - img.height) // 2))
    return cell


def row(paths: list[Path], size: tuple[int, int] = (CELL, CELL)) -> Image.Image:
    out = Image.new('RGBA', (size[0] * len(paths), size[1]), BG)
    for i, path in enumerate(paths):
        out.alpha_composite(tile(path, size), (i * size[0], 0))
    return out


def main(out_path: str) -> None:
    ui = ROOT / 'assets' / 'ui'
    rows = [row([ROOT / p for p in EXISTING])]
    for tone in ('green', 'purple'):
        icons = sorted(ui.glob(f'icon-*-{tone}.png'))
        rows.append(row(icons[:8]))
        rows.append(row(icons[8:]))
    rows.append(row([ROOT / 'assets/count-background-1-v1.png', ROOT / 'assets/count-background-2-v1.png',
                     ui / 'panel-frame-green.png', ui / 'panel-frame-purple.png', ui / 'panel-fill.png'], (240, 240)))
    rows.append(row([ROOT / 'assets/back-card/title-banner-green1.png', ui / 'banner-green.png', ui / 'banner-purple.png'], (400, 120)))
    rows.append(row([ROOT / 'assets/lines-purple-green-v3.png', ui / 'divider.png'], (600, 60)))
    width = max(r.width for r in rows)
    sheet = Image.new('RGBA', (width, sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        sheet.alpha_composite(r, (0, y))
        y += r.height
    sheet.convert('RGB').save(out_path)


if __name__ == '__main__':
    main(sys.argv[1])
