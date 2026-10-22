"""Bake the purple glow behind each flavor icon into assets/flavor-profiles/glow/.

The card used to blur every flavor icon live (ImageFiltered), which shimmered
on Android while scrolling and flipping. These images reproduce that glow once:
the icon's silhouette tinted #C77DFF, Gaussian-blurred and at 60% opacity.

Each glow keeps its icon's aspect ratio and adds GLOW_PAD of that size on every
side, so the card can draw it with the same BoxFit.contain box as the icon and
scale it by (1 + 2 * GLOW_PAD). Keep GLOW_PAD in sync with
_flavorGlowPad in lib/widgets/beer_label_card.dart.

Run from the repo root:
    python3 tool/art/generate_flavor_glows.py

Output is deterministic for a given Pillow version.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'assets' / 'flavor-profiles'
OUT = SRC / 'glow'

# Icons are decoded at this width on the card (cacheWidth: 250).
ICON_WIDTH = 250
# On the 420-wide card an icon is drawn about this many units tall, and the
# old live blur used sigma 4.5 in those units.
ICON_DRAWN_HEIGHT = 72.0
BLUR_SIGMA = 4.5
GLOW_COLOR = (0xC7, 0x7D, 0xFF)
GLOW_OPACITY = 0.6
# Padding on each side as a fraction of the icon's width/height. 3 sigma of
# blur must fit inside it for every icon (checked below).
GLOW_PAD = 0.3


def bake(src: Path) -> tuple[Image.Image, float]:
    icon = Image.open(src).convert('RGBA')
    height = round(icon.height * ICON_WIDTH / icon.width)
    icon = icon.resize((ICON_WIDTH, height), Image.LANCZOS)
    sigma = BLUR_SIGMA * height / ICON_DRAWN_HEIGHT

    pad_x = round(GLOW_PAD * ICON_WIDTH)
    pad_y = round(GLOW_PAD * height)
    needed = math.ceil(3 * sigma)
    if min(pad_x, pad_y) < needed:
        raise SystemExit(f'{src.name}: padding {min(pad_x, pad_y)}px < 3 sigma ({needed}px); raise GLOW_PAD')

    alpha = Image.new('L', (ICON_WIDTH + 2 * pad_x, height + 2 * pad_y), 0)
    alpha.paste(icon.getchannel('A'), (pad_x, pad_y))
    alpha = alpha.filter(ImageFilter.GaussianBlur(sigma))
    alpha = alpha.point(lambda v: round(v * GLOW_OPACITY))

    glow = Image.new('RGBA', alpha.size, GLOW_COLOR + (0,))
    glow.putalpha(alpha)
    return glow, sigma


def main() -> None:
    OUT.mkdir(exist_ok=True)
    icons = sorted(SRC.glob('*.png'))
    for src in icons:
        glow, sigma = bake(src)
        glow.save(OUT / src.name, optimize=True)
        print(f'{src.name}: {glow.width}x{glow.height}, sigma {sigma:.1f}px')
    print(f'{len(icons)} glows written to {OUT.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
