"""Lift the paint (title strip, splashes, frame line) off the drink history panel, so it can be coloured without the panel."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_closing, binary_opening, gaussian_filter

ROOT = Path(__file__).resolve().parents[2] / 'assets/back-card'
im = Image.open(ROOT / 'last-drank-background.png').convert('RGBA')
im = im.resize((700, round(im.height * 700 / im.width)), Image.LANCZOS)
a = np.asarray(im).astype(float) / 255
r, g, b, alpha = (a[..., i] for i in range(4))
# The panel's own tint is brown (red > green > blue). Purple has less green than
# both others, and the green paint has more green than red.
paint = np.maximum(np.minimum(r, b) - g, g - r)
mask = np.clip((paint - .012) / .03, 0, 1)
# Dark scuffs inside solid paint belong to the paint.
solid = binary_opening(binary_closing(mask > .5, iterations=3), iterations=2)
mask = np.maximum(mask, gaussian_filter(solid.astype(float), .8)) * alpha
mask[mask < .02] = 0
out = np.dstack([np.where(mask[..., None] > 0, a[..., :3], 0), mask])
Image.fromarray((out * 255).round().astype('uint8'), 'RGBA').save(ROOT / 'last-drank-paint.png', optimize=True)
