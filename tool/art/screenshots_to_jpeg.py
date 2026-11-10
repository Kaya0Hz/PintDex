"""Save the rendered store screenshots as JPEGs for the README and F-Droid.

test/visual/store_screenshots_test.dart renders 1080x2400 PNGs of 3-5 MB
each (the grunge textures compress badly as PNG); as JPEGs they are a
fraction of that and look the same. The JPEGs carry no metadata at all.

Run from the repo root, with the folder the test wrote to:
    python3 tool/art/screenshots_to_jpeg.py /tmp/pintdex-shots
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'fastlane' / 'metadata' / 'android' / 'en-US' / 'images' / 'phoneScreenshots'
QUALITY = 88


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit('usage: python3 tool/art/screenshots_to_jpeg.py <folder with the rendered PNGs>')
    pngs = sorted(Path(sys.argv[1]).glob('*.png'))
    if not pngs:
        raise SystemExit(f'no PNGs in {sys.argv[1]}')
    OUT.mkdir(parents=True, exist_ok=True)
    for png in pngs:
        with Image.open(png) as image:
            rgb = image.convert('RGB')
        target = OUT / f'{png.stem}.jpg'
        # A fresh save with no exif or icc keeps the file free of metadata.
        rgb.save(target, 'JPEG', quality=QUALITY, optimize=True, progressive=True)
        print(f'  {png.stat().st_size // 1024:>5} KB -> {target.stat().st_size // 1024:>4} KB  {target.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
