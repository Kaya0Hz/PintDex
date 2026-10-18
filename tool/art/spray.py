"""Spray-paint rendering helpers for PintDex UI art.

Pure Pillow (no numpy). Every random choice goes through a seeded
random.Random so the output is reproducible byte-for-byte on one Pillow
version.
"""

from __future__ import annotations

import math
import random
from dataclasses import dataclass

from PIL import Image, ImageChops, ImageDraw, ImageFilter

# Sampled from assets/main-page-icon-v2.png, tracked-green.png,
# purple-heart-icon-v1.png and stats-button-icon-v1.png.
GREEN = (188, 244, 14)
GREEN_HI = (226, 252, 92)
GREEN_LO = (118, 180, 0)
PURPLE = (152, 58, 236)
PURPLE_HI = (192, 112, 250)
PURPLE_LO = (100, 22, 200)


@dataclass(frozen=True)
class Tone:
    name: str
    base: tuple[int, int, int]
    hi: tuple[int, int, int]
    lo: tuple[int, int, int]
    # Purple icons read as a tube with a light centre line; green ones catch light on the rim.
    tube: bool = False


TONES = {
    'green': Tone('green', GREEN, GREEN_HI, GREEN_LO),
    'purple': Tone('purple', PURPLE, PURPLE_HI, PURPLE_LO, tube=True),
}


def noise(rng: random.Random, size: tuple[int, int]) -> Image.Image:
    """Uniform per-pixel noise, 0..255."""
    w, h = size
    return Image.frombytes('L', size, rng.randbytes(w * h))


def clouds(rng: random.Random, size: tuple[int, int], cells: int = 14) -> Image.Image:
    """Smooth low-frequency noise for mottled paint."""
    w, h = size
    small = noise(rng, (cells, max(2, round(cells * h / w))))
    return small.resize(size, Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(max(1, w // 60)))


def remap(img: Image.Image, lo: int, hi: int) -> Image.Image:
    """Linearly squeeze an L image into lo..hi."""
    return img.point(lambda v: lo + (hi - lo) * v // 255)


def threshold(img: Image.Image, cut: int) -> Image.Image:
    return img.point(lambda v: 255 if v >= cut else 0)


def rough_edges(mask: Image.Image, rng: random.Random, blur: float, grit: int = 70) -> Image.Image:
    """Turn a clean mask into a sprayed one with gritty, uneven edges."""
    soft = mask.filter(ImageFilter.GaussianBlur(blur))
    grain = remap(noise(rng, mask.size).filter(ImageFilter.GaussianBlur(0.8)), 128 - grit, 128 + grit)
    # soft + grain - 128, so the edge band breaks up while the core stays solid.
    mixed = ImageChops.add(soft, grain, scale=1.0, offset=-128)
    return threshold(mixed, 128).filter(ImageFilter.GaussianBlur(0.7))


def overspray(mask: Image.Image, rng: random.Random, reach: int, density: int = 251) -> Image.Image:
    """Sparse paint speckle that fades out around the stroke."""
    reach = reach | 1
    halo = mask.filter(ImageFilter.MaxFilter(reach)).filter(ImageFilter.GaussianBlur(reach / 2))
    dots = threshold(noise(rng, mask.size), density)
    dots = ImageChops.lighter(dots, dots.filter(ImageFilter.MaxFilter(3)).point(lambda v: v // 3))
    return ImageChops.multiply(halo, dots)


def add_drips(mask: Image.Image, rng: random.Random, count: int, width: float, max_len: float,
              columns: list[int] | None = None, region: tuple[int, int] | None = None) -> Image.Image:
    """Hang paint drips off the lowest painted pixels of [mask].

    [columns] pins drip x positions; otherwise they are picked at random from
    columns whose lowest painted pixel is a downward-facing edge. [region]
    limits random picks to an x range.
    """
    w, h = mask.size
    px = mask.load()
    out = mask.copy()
    draw = ImageDraw.Draw(out)

    def lowest(x: int) -> int | None:
        for y in range(h - 1, -1, -1):
            if px[x, y] > 128:
                return y
        return None

    if columns is None:
        lo, hi = region or (int(width), int(w - width))
        candidates = [x for x in range(lo, hi, max(1, int(width / 2))) if lowest(x) is not None]
        rng.shuffle(candidates)
        columns = []
        for x in candidates:
            if all(abs(x - c) > width * 3 for c in columns):
                columns.append(x)
            if len(columns) == count:
                break

    for x in columns:
        top = lowest(x)
        if top is None:
            continue
        length = rng.uniform(0.3, 1.0) * max_len
        bulb = width * 0.42
        length = min(length, h - top - bulb * 2.2)
        if length <= width:
            continue
        stem = width * rng.uniform(0.35, 0.5)
        bottom = top + length
        # Tapered stem: wide where it leaves the stroke, thin before the bulb.
        draw.polygon(
            [(x - width / 2, top - width), (x + width / 2, top - width), (x + stem / 2, bottom), (x - stem / 2, bottom)],
            fill=255,
        )
        draw.ellipse([x - bulb, bottom - bulb, x + bulb, bottom + bulb], fill=255)
    return out


def paint(mask: Image.Image, tone: Tone, rng: random.Random, *, grit: int = 70, speckle: int = 0,
          glow: float = 0.28, highlight: float = 0.55) -> Image.Image:
    """Colour a sprayed mask: mottled base, bright core, soft glow, speckle."""
    w, h = mask.size
    unit = max(w, h)

    body = rough_edges(mask, rng, blur=unit / 300, grit=grit)

    # Mottled brightness: darker blotches plus spray grain, like the home icons.
    mottle = clouds(rng, (w, h), cells=30)
    blotch = clouds(rng, (w, h), cells=70)
    fine = noise(rng, (w, h))
    shade = ImageChops.multiply(remap(mottle, 165, 255), remap(blotch, 175, 255))
    shade = ImageChops.multiply(shade, remap(fine, 150, 255))
    base = Image.new('RGB', (w, h), tone.lo)
    full = Image.new('RGB', (w, h), tone.base)
    rgb = Image.composite(full, base, shade)

    # Bright paint: hot patches where the mottle peaks, strongest near the
    # stroke edge where the reference icons catch the light.
    reach = max(3, int(unit / 60)) | 1
    inner = mask.filter(ImageFilter.MinFilter(reach))
    rim = ImageChops.subtract(mask, inner).filter(ImageFilter.GaussianBlur(unit / 160))
    hot = threshold(ImageChops.add(mottle, remap(fine, 0, 60), scale=1.0, offset=-30), 150).filter(ImageFilter.GaussianBlur(unit / 200))
    light = ImageChops.lighter(rim.point(lambda v: v * 3 // 4), ImageChops.multiply(hot, mask).point(lambda v: v * 2 // 5))
    if tone.tube:
        core = mask.filter(ImageFilter.MinFilter(reach * 2 + 1)).filter(ImageFilter.GaussianBlur(unit / 110))
        light = ImageChops.lighter(ImageChops.multiply(hot, mask).point(lambda v: v // 3), core)
    light = light.point(lambda v: int(v * highlight))
    rgb = Image.composite(Image.new('RGB', (w, h), tone.hi), rgb, light)

    alpha = body
    if speckle:
        alpha = ImageChops.lighter(alpha, overspray(mask, rng, reach=speckle))
    if glow:
        halo = mask.filter(ImageFilter.GaussianBlur(unit / 70)).point(lambda v: int(v * glow))
        alpha = ImageChops.lighter(alpha, halo)

    out = rgb.convert('RGBA')
    out.putalpha(alpha)
    # Clear colour under fully transparent pixels so PNGs compress well.
    clear = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return Image.composite(out, clear, alpha.point(lambda v: 255 if v else 0))


def blank(size: tuple[int, int]) -> Image.Image:
    return Image.new('L', size, 0)


class Pen:
    """Round-capped stroke drawing on an L mask, in a 0..100 design grid."""

    def __init__(self, mask: Image.Image, stroke: float, inset: tuple[float, float, float, float] = (0, 0, 0, 0)):
        self.mask = mask
        self.draw = ImageDraw.Draw(mask)
        w, h = mask.size
        left, top, right, bottom = inset
        self.ox = left
        self.oy = top
        self.sx = (w - left - right) / 100
        self.sy = (h - top - bottom) / 100
        self.width = stroke * self.sx

    def p(self, x: float, y: float) -> tuple[float, float]:
        return (self.ox + x * self.sx, self.oy + y * self.sy)

    def _dot(self, x: float, y: float, r: float) -> None:
        self.draw.ellipse([x - r, y - r, x + r, y + r], fill=255)

    def line(self, *points: tuple[float, float], width: float | None = None) -> None:
        wd = width * self.sx if width else self.width
        pts = [self.p(*pt) for pt in points]
        self.draw.line(pts, fill=255, width=int(round(wd)), joint='curve')
        for pt in pts:
            self._dot(pt[0], pt[1], wd / 2)

    def arc(self, cx: float, cy: float, r: float, start: float, end: float, width: float | None = None, steps: int = 48) -> None:
        pts = []
        for i in range(steps + 1):
            a = math.radians(start + (end - start) * i / steps)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        self.line(*pts, width=width)

    def circle(self, cx: float, cy: float, r: float, width: float | None = None) -> None:
        self.arc(cx, cy, r, 0, 360, width=width, steps=72)

    def disc(self, cx: float, cy: float, r: float) -> None:
        x, y = self.p(cx, cy)
        self._dot(x, y, r * self.sx)

    def rrect(self, x0: float, y0: float, x1: float, y1: float, r: float, width: float | None = None) -> None:
        wd = width * self.sx if width else self.width
        a, b = self.p(x0, y0), self.p(x1, y1)
        self.draw.rounded_rectangle([a, b], radius=r * self.sx, outline=255, width=int(round(wd)))

    def fill_poly(self, *points: tuple[float, float]) -> None:
        self.draw.polygon([self.p(*pt) for pt in points], fill=255)
