"""Draws assets/hud/hit_arc.png: the red arc around the crosshair that points at whoever hit you."""
from pathlib import Path
import numpy as np
from PIL import Image

W, H, S = 208, 72, 2  # size on screen, and the pixels per point of the file
R, TOP = 170.0, 30.0  # radius to the middle of the arc, and its distance from the top edge
SS = 3
y, x = np.mgrid[0:H * S * SS, 0:W * S * SS] / (S * SS)
dx, dy = x - W / 2, TOP + R - y
radius, angle = np.hypot(dx, dy), np.degrees(np.arctan2(dx, dy))
taper = np.clip(1 - (np.abs(angle) / 29) ** 2.2, 0, 1)
half = 11 * taper
tip = np.where(np.abs(angle) < 5.5, 12 * (1 - np.abs(angle) / 5.5), 0)  # the point in the middle
mid = radius - R
inside = np.minimum(half + tip - mid, mid + half)  # distance to the nearest edge, positive inside
inside = np.where(taper > 0, inside, -99)
fill = np.clip(inside * 2, 0, 1)
edge = np.clip((inside + 3) * 1.2, 0, 1) * (taper > 0)
glow = np.clip(1 + inside / 14, 0, 1) ** 2 * 0.4 * np.clip(taper * 3, 0, 1)
core = np.clip((inside - 2.5) / 5, 0, 1)
red, hot, dark = np.array([240, 18, 12]), np.array([255, 120, 84]), np.array([40, 0, 0])
body = red + (hot - red) * core[..., None]
rgb = np.where(edge[..., None] > 0, dark + (body - dark) * fill[..., None], red)
alpha = np.maximum(np.maximum(fill, edge * 0.8), glow)
out = np.dstack([rgb, alpha * 255]).clip(0, 255).astype("uint8")
Image.fromarray(out, "RGBA").resize((W * S, H * S), Image.LANCZOS).save(Path(__file__).resolve().parents[1] / "assets/hud/hit_arc.png")
