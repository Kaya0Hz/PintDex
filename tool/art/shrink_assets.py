"""Shrink the app's artwork to the largest size it is drawn at.

The art was exported at 1000-2200 px, far larger than it is ever drawn, so
every image cost extra decode time and memory while scrolling, and the
artwork made up most of the ~120 MB APK. Each file listed below is scaled
down (never up) to MAX_WIDTH, keeping its aspect ratio and transparency.

Widths come from where the image is drawn:
- card art: 3 px per unit of the 420-unit card (a picked-up card is about
  360 dp wide on a ~3.5 px/dp phone), and never below the cacheWidth the code
  decodes it at, so nothing on screen loses detail;
- other UI art: about 3.5 px per dp of its largest on-screen size.

The full-size originals live outside the repo (the PintDex Vault); this
script only changes the copies in assets/. Re-run it after adding new art:
    python3 tool/art/shrink_assets.py

Output is deterministic for a given Pillow version.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

FLAVORS = sorted(p.name for p in (ROOT / 'assets' / 'flavor-profiles').glob('*.png'))

MAX_WIDTH: dict[str, int] = {
    # Card front (lib/widgets/beer_label_card.dart).
    'assets/cards/sour/style-banner.png': 1305,  # banner, 435 units
    'assets/cards/shared/rectangle-photoframev2.png': 540,  # photo frame, 180 units
    'assets/cards/shared/default-photo-v1.png': 450,  # photo, 140 units
    'assets/ticket-stub-beer-v1.png': 486,  # drink ticket, 162 units
    'assets/beer-rating-stub-v1.png': 486,  # rating ticket, 162 units
    'assets/hops-icon-v2.png': 256,  # hop badge, 74 units
    'assets/lines-purple-green-v2.png': 615,  # DRINK/EDIT lines, 205 units
    'assets/3-lines-v1.png': 200,  # speed lines, decoded at 200
    'assets/favorites-yes-v1.png': 160,  # heart, 38 units
    'assets/favorites-not-v1.png': 160,
    # Card back.
    'assets/back-card/purple-banner-wood-v1.png': 1080,  # header, 360 units
    'assets/back-card/title-banner-green1.png': 500,  # panel titles, decoded at 500
    'assets/back-card/paper-background1.png': 600,  # purchase panel, 190 units
    'assets/back-card/paper-background-lined1.png': 600,  # notes panel, 195 units
    'assets/back-card/last-drank-background.png': 1110,  # history, 370 units
    'assets/back-card/beer-mug-purple-filled.png': 100,  # score mugs, decoded at 100
    'assets/back-card/beer-mug-grey-empty.png': 100,
    'assets/back-card/green-clock.png': 100,
    # Flavor icons: decoded at 250 (card and editor), up to 104 units on the card.
    **{f'assets/flavor-profiles/{name}': 320 for name in FLAVORS},
    # Home, bottom bar, stats and settings.
    'assets/top-title-background-v1.png': 1400,  # header, full width
    'assets/bottom-section-background-v1.png': 1400,  # bottom bar, full width
    'assets/pint-dex-title-logo-v1.png': 520,  # logo, decoded at 500
    'assets/add-beer-button-v2.png': 300,  # decoded at 300
    'assets/count-background-1-v1.png': 400,  # counter tiles, about 110 dp
    'assets/count-background-2-v1.png': 400,
    'assets/count-background-3-v1.png': 400,
    # Not the lightning rules: tiny files, and drawn so thin and wide that
    # shrinking them made the rule blurry.
    'assets/green-heart.png': 256,  # icons, up to about 40 dp
    'assets/star-purple.png': 256,
    'assets/tracked-green.png': 256,
    'assets/beer-icon.png': 256,  # up to 64 dp
    'assets/main-page-icon-v2.png': 160,  # bottom bar, decoded at 120
    'assets/purple-heart-icon-v1.png': 160,
    'assets/search-beer-icon-v2.png': 160,
    'assets/stats-button-icon-v1.png': 160,
}


def shrink(path: Path, max_width: int) -> tuple[int, int] | None:
    """Scales [path] down to [max_width] in place. Returns the old and new
    widths, or None when it is already small enough."""
    with Image.open(path) as image:
        image.load()
        width, height = image.size
        if width <= max_width:
            return None
        new_size = (max_width, round(height * max_width / width))
        if image.mode == 'RGBA':
            # Resample with premultiplied alpha, so transparent pixels' colours
            # do not bleed dark fringes into the edges.
            resized = image.convert('RGBa').resize(new_size, Image.LANCZOS).convert('RGBA')
        else:
            resized = image.resize(new_size, Image.LANCZOS)
    resized.save(path, optimize=True)
    return width, max_width


def main() -> None:
    for name, max_width in MAX_WIDTH.items():
        path = ROOT / name
        if not path.exists():
            raise SystemExit(f'{name} is listed but missing')
        before = path.stat().st_size
        result = shrink(path, max_width)
        if result is None:
            print(f'  kept   {name}')
        else:
            print(f'  {result[0]:>4} -> {result[1]:>4} px  {before // 1024:>5} -> {path.stat().st_size // 1024:>5} KB  {name}')


if __name__ == '__main__':
    main()
