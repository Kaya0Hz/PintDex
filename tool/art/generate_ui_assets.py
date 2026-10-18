"""Generate the spray-paint UI kit in assets/ui/.

Run from the repo root:
    python3 tool/art/generate_ui_assets.py

Output is deterministic for a given Pillow version (fixed seeds).
"""

from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))

import spray  # noqa: E402
from spray import TONES, Pen  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'ui'

ICON_SIZE = 240
SUPERSAMPLE = 2
# Icon drawing area inside the canvas; the bottom margin leaves room for drips.
ICON_INSET = (26, 14, 26, 42)
ICON_STROKE = 10.0


def _icon_camera(p: Pen) -> None:
    p.rrect(6, 28, 94, 88, 13)
    p.line((32, 28), (39, 14), (61, 14), (68, 28))
    p.circle(50, 58, 15)
    p.disc(80, 41, 4.5)


def _icon_gallery(p: Pen) -> None:
    p.rrect(8, 12, 92, 88, 11)
    p.line((18, 76), (38, 52), (54, 68), (66, 56), (82, 76), width=8)
    p.disc(66, 32, 7.5)


def _icon_save(p: Pen) -> None:
    p.line((12, 12), (72, 12), (88, 28), (88, 88), (12, 88), (12, 12))
    p.line((30, 14), (30, 32), (62, 32), (62, 14), width=8)
    p.line((30, 86), (30, 60), (70, 60), (70, 86), width=8)


def _icon_calendar(p: Pen) -> None:
    p.rrect(8, 18, 92, 90, 11)
    p.line((10, 40), (90, 40), width=8)
    p.line((30, 6), (30, 26))
    p.line((70, 6), (70, 26))
    for x, y in [(32, 58), (50, 58), (68, 58), (32, 75), (50, 75)]:
        p.disc(x, y, 5.5)


def _tray(p: Pen) -> None:
    p.line((10, 62), (10, 88), (90, 88), (90, 62))


def _icon_download(p: Pen) -> None:
    p.line((50, 6), (50, 62))
    p.line((26, 40), (50, 64), (74, 40))
    _tray(p)


def _icon_upload(p: Pen) -> None:
    p.line((50, 66), (50, 10))
    p.line((26, 32), (50, 8), (74, 32))
    _tray(p)


def _icon_tune(p: Pen) -> None:
    for y, knob in [(18, 66), (50, 30), (82, 62)]:
        p.line((8, y), (92, y), width=7)
        p.disc(knob, y, 10.5)


def _icon_close(p: Pen) -> None:
    p.line((16, 16), (84, 84), width=13)
    p.line((84, 16), (16, 84), width=13)


def _icon_add(p: Pen) -> None:
    p.line((50, 8), (50, 92), width=13)
    p.line((8, 50), (92, 50), width=13)


def _icon_edit(p: Pen) -> None:
    p.line((12, 88), (18, 64), (64, 18), (82, 36), (36, 82), (12, 88))
    p.line((54, 28), (72, 46), width=8)
    p.fill_poly((12, 88), (16, 74), (26, 84))


def _icon_drink(p: Pen) -> None:
    p.rrect(12, 30, 66, 92, 9)
    p.arc(68, 60, 15, -80, 80)
    p.arc(24, 28, 10, 180, 360, width=8)
    p.arc(42, 22, 12, 180, 360, width=8)
    p.arc(60, 28, 10, 180, 360, width=8)
    p.line((30, 46), (30, 78), width=6)
    p.line((48, 46), (48, 78), width=6)


def _icon_trophy(p: Pen) -> None:
    p.line((22, 10), (78, 10))
    p.line((24, 10), (26, 36))
    p.line((76, 10), (74, 36))
    p.arc(50, 36, 24, 0, 180)
    p.arc(20, 28, 12, 90, 270, width=8)
    p.arc(80, 28, 12, -90, 90, width=8)
    p.line((50, 60), (50, 76))
    p.rrect(28, 76, 72, 92, 5)


def _icon_clock(p: Pen) -> None:
    p.circle(50, 50, 40)
    p.line((50, 50), (50, 24), width=9)
    p.line((50, 50), (70, 62), width=9)
    p.disc(50, 50, 6)


ICONS = {
    'camera': _icon_camera,
    'gallery': _icon_gallery,
    'save': _icon_save,
    'calendar': _icon_calendar,
    'download': _icon_download,
    'upload': _icon_upload,
    'tune': _icon_tune,
    'close': _icon_close,
    'add': _icon_add,
    'edit': _icon_edit,
    'drink': _icon_drink,
    'trophy': _icon_trophy,
    'clock': _icon_clock,
}


def _downsample(mask: Image.Image, size: tuple[int, int]) -> Image.Image:
    return mask.resize(size, Image.Resampling.LANCZOS)


def make_icon(name: str, tone_name: str) -> Image.Image:
    seed = f'icon:{name}:{tone_name}'
    rng = random.Random(seed)
    big = ICON_SIZE * SUPERSAMPLE
    mask = spray.blank((big, big))
    inset = tuple(v * SUPERSAMPLE for v in ICON_INSET)
    ICONS[name](Pen(mask, ICON_STROKE, inset))
    mask = _downsample(mask, (ICON_SIZE, ICON_SIZE))
    stroke_px = ICON_STROKE * (ICON_SIZE - ICON_INSET[0] - ICON_INSET[2]) / 100
    mask = spray.add_drips(mask, rng, count=2, width=stroke_px * 0.62, max_len=ICON_INSET[3] - 4)
    return spray.paint(mask, TONES[tone_name], rng, speckle=13, glow=0.16)


# Panels -------------------------------------------------------------------

PANEL_SIZE = 480
PANEL_SLICE = 120  # 9-slice inset in image pixels; keep in sync with GrungeAssets.panelSlice.
PANEL_RECT = (24, 22, 456, 440)
PANEL_STROKE = 26


def _two_tone(mask: Image.Image, main: str, accent: str, rng: random.Random) -> Image.Image:
    """Paint [mask] in [main] with [accent] bleeding in from two corners."""
    a = spray.paint(mask, TONES[main], random.Random(rng.random()), speckle=17, glow=0.3)
    b = spray.paint(mask, TONES[accent], random.Random(rng.random()), speckle=17, glow=0.3)
    w, h = mask.size
    blend = spray.blank((w, h))
    d = ImageDraw.Draw(blend)
    d.ellipse([w * 0.80, -h * 0.20, w * 1.20, h * 0.18], fill=255)
    d.ellipse([-w * 0.20, h * 0.84, w * 0.18, h * 1.20], fill=255)
    # Patchy hand-off like the home counter frames, not a smooth gradient.
    blend = blend.filter(ImageFilter.GaussianBlur(w / 30))
    blend = ImageChops.add(blend, spray.remap(spray.clouds(rng, (w, h), cells=16), 0, 120), scale=1.0, offset=-60)
    blend = spray.threshold(blend, 110).filter(ImageFilter.GaussianBlur(w / 80))
    return Image.composite(b, a, blend)


def make_panel_frame(main: str, accent: str) -> Image.Image:
    rng = random.Random(f'panel:{main}')
    big = PANEL_SIZE * SUPERSAMPLE
    mask = spray.blank((big, big))
    d = ImageDraw.Draw(mask)
    x0, y0, x1, y1 = (v * SUPERSAMPLE for v in PANEL_RECT)
    d.rounded_rectangle([x0, y0, x1, y1], radius=34 * SUPERSAMPLE, outline=255, width=PANEL_STROKE * SUPERSAMPLE)
    mask = _downsample(mask, (PANEL_SIZE, PANEL_SIZE))
    # Drips only inside the corner slices so 9-slice stretching never widens them.
    left = rng.randint(44, 70)
    right = rng.randint(PANEL_SIZE - 100, PANEL_SIZE - 64)
    mask = spray.add_drips(mask, rng, count=2, width=PANEL_STROKE * 0.75, max_len=PANEL_SIZE - PANEL_RECT[3] - 4,
                           columns=[left, right])
    return _two_tone(mask, main, accent, rng)


def make_panel_fill() -> Image.Image:
    """Black cracked board lifted from the home counter frames."""
    src = Image.open(ROOT / 'assets' / 'count-background-1-v1.png').convert('RGB')
    w, h = src.size
    crop = src.crop((int(w * 0.18), int(h * 0.14), int(w * 0.82), int(h * 0.56)))
    side = min(crop.size)
    crop = crop.crop((0, 0, side, side)).resize((360, 360), Image.Resampling.LANCZOS)
    return crop


# Banners and dividers ----------------------------------------------------

BANNER_SIZE = (960, 200)
BANNER_SLICE_X = 220  # horizontal 9-slice inset; keep in sync with GrungeAssets.bannerSliceX.


def _walk(rng: random.Random, n: int, step: float, limit: float) -> list[float]:
    out, v = [], 0.0
    for _ in range(n):
        v = max(-limit, min(limit, v + rng.uniform(-step, step)))
        out.append(v)
    return out


def make_banner(tone_name: str) -> Image.Image:
    rng = random.Random(f'banner:{tone_name}')
    w, h = BANNER_SIZE
    mask = spray.blank((w, h))
    d = ImageDraw.Draw(mask)
    top = _walk(rng, w, 2.4, 12)
    bottom = _walk(rng, w, 2.4, 12)
    for x in range(w):
        # Brush ends: ragged bristle taper over the outer 70px.
        edge = min(x, w - 1 - x)
        if edge < 70 and rng.random() > (edge / 70) ** 0.6:
            continue
        y0 = 34 + top[x] + rng.uniform(-2.5, 2.5)
        y1 = 150 + bottom[x] + rng.uniform(-2.5, 2.5)
        d.line([(x, y0), (x, y1)], fill=255)
    # Bristle streaks: thin gaps running along the stroke.
    for _ in range(16):
        y = rng.uniform(48, 140)
        x0 = rng.uniform(0, w * 0.3)
        x1 = rng.uniform(w * 0.6, w)
        d.line([(x0, y), (x1, y + rng.uniform(-3, 3))], fill=rng.randint(90, 170), width=rng.randint(1, 3))
    mask = mask.filter(ImageFilter.GaussianBlur(0.6))
    mask = spray.add_drips(mask, rng, count=2, width=18, max_len=h - 160 - 6,
                           columns=[rng.randint(90, 180), rng.randint(w - 190, w - 100)])
    return spray.paint(mask, TONES[tone_name], rng, grit=55, speckle=15, glow=0.2, highlight=0.35)


DIVIDER_SIZE = (960, 48)


def make_divider() -> Image.Image:
    rng = random.Random('divider')
    w, h = DIVIDER_SIZE
    mask = spray.blank((w, h))
    d = ImageDraw.Draw(mask)
    wobble = _walk(rng, w, 0.25, 2.5)
    for x in range(w):
        edge = min(x, w - 1 - x)
        half = 7 * min(1.0, edge / 160) ** 0.7
        if half < 0.5:
            continue
        cy = h / 2 + wobble[x]
        d.line([(x, cy - half), (x, cy + half)], fill=255)
    green = spray.paint(mask, TONES['green'], random.Random(1), speckle=11, glow=0.35)
    purple = spray.paint(mask, TONES['purple'], random.Random(2), speckle=11, glow=0.35)
    ramp = Image.linear_gradient('L').rotate(90, expand=True).resize((w, h))
    return Image.composite(green, purple, ramp)


def save(img: Image.Image, name: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    img.save(path, optimize=True)
    print(f'{path.relative_to(ROOT)}  {img.size[0]}x{img.size[1]}  {path.stat().st_size // 1024}KB')


def main() -> None:
    for name in ICONS:
        for tone in TONES:
            save(make_icon(name, tone), f'icon-{name}-{tone}.png')
    save(make_panel_frame('green', 'purple'), 'panel-frame-green.png')
    save(make_panel_frame('purple', 'green'), 'panel-frame-purple.png')
    save(make_panel_fill(), 'panel-fill.png')
    save(make_banner('green'), 'banner-green.png')
    save(make_banner('purple'), 'banner-purple.png')
    save(make_divider(), 'divider.png')


if __name__ == '__main__':
    main()
