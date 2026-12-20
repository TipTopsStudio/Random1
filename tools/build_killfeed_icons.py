"""White icons of every weapon, piece of equipment and killstreak for the kill feed: assets/hud/killfeed/<key>.png."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/hud/killfeed"
OUT.mkdir(exist_ok=True)


def save(key, img, width, height):
    """Trimmed, fitted into width x height and turned nearly white, with its shading kept."""
    img = img.crop(img.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    scale = min(width / img.width, height / img.height)
    img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)
    a = np.asarray(img).astype(float)
    light, alpha = a[..., :3].max(axis=2), a[..., 3]
    low, high = np.percentile(light[alpha > 128], [4, 92])
    shade = 0.58 + 0.42 * np.clip((light - low) / max(high - low, 20), 0, 1) if high - low > 5 else np.ones_like(light)
    white = np.array([246, 248, 250]) * shade[..., None]
    out = np.dstack([white, np.clip(alpha * 1.25, 0, 255)]).astype("uint8")
    Image.fromarray(out, "RGBA").save(OUT / f"{key}.png")


for file in (ROOT / "sunset/portraits").glob("*.png"):
    save(file.stem, Image.open(file).convert("RGBA"), 168, 52)
for folder in ["equip", "streaks"]:
    for file in (ROOT / "assets/hud" / folder).glob("*.png"):
        save(file.stem, Image.open(file).convert("RGBA"), 60, 52)
save("gl", Image.open(ROOT / "assets/hud/attachments/bo1_gl.png").convert("RGBA"), 110, 46)


def draw(key, paint, size=(400, 240)):
    img = Image.new("RGBA", size)
    paint(ImageDraw.Draw(img))
    save(key, img, 120, 48)


W, G = (255, 255, 255, 255), (150, 150, 150, 255)


def knife(d):
    d.polygon([(150, 92), (330, 92), (385, 128), (340, 140), (150, 140)], fill=W)
    d.line([(160, 120), (345, 120)], fill=G, width=5)
    d.rectangle([134, 74, 150, 158], fill=W)
    d.rounded_rectangle([20, 96, 134, 136], 14, fill=G)


def fall(d):
    d.ellipse([170, 10, 222, 62], fill=W)
    d.line([(196, 66), (196, 130)], fill=W, width=34)
    d.line([(196, 80), (130, 40)], fill=W, width=18)
    d.line([(196, 80), (262, 40)], fill=W, width=18)
    d.line([(190, 130), (150, 190)], fill=W, width=20)
    d.line([(202, 130), (246, 184)], fill=W, width=20)
    d.rectangle([90, 216, 306, 230], fill=G)


def car(d):
    d.polygon([(40, 150), (70, 105), (120, 100), (160, 58), (260, 58), (305, 102), (360, 112), (368, 150)], fill=W)
    d.polygon([(142, 98), (170, 70), (204, 70), (204, 98)], fill=G)
    d.polygon([(216, 98), (216, 70), (252, 70), (280, 98)], fill=G)
    for x in (112, 300):
        d.ellipse([x - 30, 122, x + 30, 182], fill=(0, 0, 0, 0))
        d.ellipse([x - 22, 130, x + 22, 174], fill=W)


def head(d):
    d.ellipse([110, 30, 290, 190], fill=W)
    d.rounded_rectangle([150, 160, 250, 228], 12, fill=W)
    for x in (162, 238):
        d.ellipse([x - 25, 92, x + 25, 146], fill=(0, 0, 0, 0))
    d.polygon([(200, 146), (186, 172), (214, 172)], fill=(0, 0, 0, 0))
    for x in (176, 200, 224):
        d.line([(x, 196), (x, 228)], fill=(0, 0, 0, 0), width=6)


for item in (knife, "melee"), (fall, "fall"), (car, "car"), (head, "headshot"):
    draw(item[1], item[0])
print(len(list(OUT.glob("*.png"))), "icons")
