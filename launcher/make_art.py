"""The launcher's icon and background. Run once: python launcher/make_art.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont
here = Path(__file__).parent / "App/Assets"
photo = Image.open(Path(__file__).parents[1] / "sunset/avenue.jpg").convert("RGB")
photo.save(here / "back.jpg", quality=90)
S = 1024
def emblem():
    grad = Image.new("RGB", (1, S))
    for y in range(S):
        t = y / S
        grad.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip((38, 36, 33), (12, 12, 14))))
    im = grad.resize((S, S))
    glow = Image.new("RGB", (S, S)); ImageDraw.Draw(glow).ellipse((150, 560, 874, 1300), fill=(150, 88, 22))
    im = Image.blend(im, Image.composite(glow.filter(ImageFilter.GaussianBlur(150)), im, Image.new("L", (S, S), 150)), 0.6)
    gold = Image.new("RGB", (1, S))
    for y in range(S):
        t = y / S
        gold.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip((255, 226, 158), (232, 146, 44))))
    gold = gold.resize((S, S)); mask = Image.new("L", (S, S)); d = ImageDraw.Draw(mask)
    font = ImageFont.truetype("C:/Windows/Fonts/bahnschrift.ttf", 430); font.set_variation_by_axes([700, 75])
    box = d.textbbox((0, 0), "RMW", font=font); w = box[2] - box[0]
    d.text(((S - w) / 2 - box[0], 250 - box[1]), "RMW", font=font, fill=255)
    for i in range(2):  # two chevrons, like a rank
        y = 700 + i * 92
        d.polygon([(S/2, y), (770, y + 110), (770, y + 160), (S/2, y + 50), (254, y + 160), (254, y + 110)], fill=255)
    im.paste(gold, mask=mask)
    shape = Image.new("L", (S, S)); ImageDraw.Draw(shape).rounded_rectangle((24, 24, S - 24, S - 24), 190, fill=255)
    edge = Image.new("L", (S, S)); ImageDraw.Draw(edge).rounded_rectangle((34, 34, S - 34, S - 34), 182, outline=255, width=14)
    im.paste(gold, mask=edge.point(lambda v: v * 0.75))
    out = Image.new("RGBA", (S, S)); out.paste(im, mask=shape); return out
e = emblem()
e.resize((256, 256), Image.LANCZOS).save(here / "emblem.png")
e.save(here / "icon.ico", sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
