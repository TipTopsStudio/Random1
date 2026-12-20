# Draws the medals of this game's own: Longshot, One Shot, One Kill and Collateral. They go beside the others in assets/hud/medals.
# usage: python tools/build_medals.py
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

S = 512
out = Path(__file__).resolve().parent.parent / 'assets/hud/medals'


def plate():
    pic = Image.new('RGBA', (S, S))
    d = ImageDraw.Draw(pic)
    for x in (150, 206, 262, 318):  # ribbon
        d.polygon([(x, 380), (x + 44, 380), (x + 44, 474), (x + 22, 492), (x, 474)], fill=(214, 218, 222, 255) if x in (150, 318) else (24, 60, 74, 255))
    edge = [(96, 46), (416, 46), (446, 92), (446, 300), (256, 462), (66, 300), (66, 92)]
    face = [(116, 72), (396, 72), (418, 106), (418, 288), (256, 426), (94, 288), (94, 106)]
    steel = Image.linear_gradient('L').resize((S, S))
    pic.paste(Image.composite(Image.new('RGBA', (S, S), (58, 63, 70, 255)), Image.new('RGBA', (S, S), (176, 182, 188, 255)), steel), (0, 0), poly(edge))
    glow = Image.radial_gradient('L').resize((int(S * 1.5), S)).crop((S // 4, 110, S // 4 + S, S + 110))
    pic.paste(Image.composite(Image.new('RGBA', (S, S), (5, 10, 14, 255)), Image.new('RGBA', (S, S), (30, 98, 124, 255)), glow), (0, 0), poly(face))
    d.line(face + face[:2], fill=(16, 20, 24, 255), width=6, joint='curve')
    return pic


def poly(points):
    mask = Image.new('L', (S, S))
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask


def finish(name, mask):
    pic = plate()
    dark = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    dark.putalpha(mask.filter(ImageFilter.GaussianBlur(9)))
    pic.alpha_composite(dark, (4, 8))
    shine = Image.linear_gradient('L').resize((S, S))
    pic.paste(Image.composite(Image.new('RGBA', (S, S), (168, 178, 186, 255)), Image.new('RGBA', (S, S), (255, 255, 255, 255)), shine), (0, 0), mask)
    pic.resize((128, 128), Image.LANCZOS).save(out / f'{name}.png')


# A scope's crosshair with range marks
m = Image.new('L', (S, S))
d = ImageDraw.Draw(m)
c = (256, 232)
d.ellipse([c[0] - 104, c[1] - 104, c[0] + 104, c[1] + 104], outline=255, width=16)
for a, b in [((-132, 0), (-34, 0)), ((34, 0), (132, 0)), ((0, -132), (0, -34)), ((0, 34), (0, 132))]:
    d.line([c[0] + a[0], c[1] + a[1], c[0] + b[0], c[1] + b[1]], fill=255, width=12)
for y in (56, 80):
    d.line([c[0] - 20, c[1] + y, c[0] + 20, c[1] + y], fill=255, width=8)
d.ellipse([c[0] - 10, c[1] - 10, c[0] + 10, c[1] + 10], fill=255)
finish('longshot', m)

# One standing cartridge and a 1
m = Image.new('L', (S, S))
d = ImageDraw.Draw(m)
x = 208
d.pieslice([x - 34, 96, x + 34, 264], 180, 360, fill=255)
d.rectangle([x - 34, 178, x + 34, 196], fill=255)
d.polygon([(x - 34, 206), (x + 34, 206), (x + 44, 236), (x + 44, 340), (x - 44, 340), (x - 44, 236)], fill=255)
d.rectangle([x - 48, 350, x + 48, 366], fill=255)
d.polygon([(304, 152), (336, 132), (350, 132), (350, 312), (318, 312), (318, 176), (304, 184)], fill=255)
d.rectangle([296, 312, 372, 330], fill=255)
finish('oneshot', m)

# Two heads in a row and the bullet that went through both
m = Image.new('L', (S, S))
d = ImageDraw.Draw(m)
for x in (186, 300):
    d.ellipse([x - 40, 134, x + 40, 230], outline=255, width=14)
    d.pieslice([x - 62, 246, x + 62, 400], 180, 360, fill=255)
d.rectangle([100, 170, 372, 194], fill=0)
d.rectangle([108, 176, 350, 188], fill=255)
d.polygon([(346, 164), (404, 182), (346, 200)], fill=255)
finish('collateral', m)
