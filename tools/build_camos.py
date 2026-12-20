"""Camouflage textures from the exported images of MW2, MW3 and Black Ops II.
    python tools/build_camos.py "<folder with the extracted zones>"
Dark Matter has no source here: Black Ops III is not installed, so its textures are generated."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

SRC = Path(sys.argv[1])
OUT = Path(__file__).resolve().parent.parent / 'assets/camo'
MW2, MW3 = SRC / 'mw2_common_mp/images', SRC / 'mw3_common_mp/images'
UI, MTX = SRC / 'bo2_frontend_icons/images', SRC / 'bo2_peacekeeper/images'

def read(folder, name):
    found = [folder / f'{name}.dds'] if '*' not in name else sorted(folder.glob(f'{name}.dds'))
    return Image.open(found[0]).convert('RGBA')

def save(key, part, image):
    (OUT / key).mkdir(parents=True, exist_ok=True)
    image.save(OUT / key / f'{part}.png', optimize=True)

# Enlarged with its neighbours around it, so that it still tiles.
def enlarge(image, size, blocks=False):
    image = image.convert('RGB')
    w = image.width
    if blocks:
        return image.resize((size, size), Image.NEAREST)
    around = Image.new('RGB', (w * 3, w * 3))
    for x in range(3):
        for y in range(3):
            around.paste(image, (x * w, y * w))
    k = size // w
    big = around.crop((w // 2, w // 2, w * 5 // 2, w * 5 // 2)).resize((size * 2, size * 2), Image.BICUBIC)
    big = big.filter(ImageFilter.GaussianBlur(k * 0.45)).filter(ImageFilter.UnsharpMask(k * 1.2, 170, 1))
    return big.crop((size // 2, size // 2, size * 3 // 2, size * 3 // 2))

# These games keep X and Y of a normal only.
def normal(image):
    a = np.asarray(image.convert('RGB')).astype(float)
    x, y = a[..., 0] / 127.5 - 1, a[..., 1] / 127.5 - 1
    z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1))
    return Image.fromarray(np.stack([a[..., 0], a[..., 1], z * 127.5 + 127.5], -1).clip(0, 255).astype('uint8'))

def icon(key, image, part=1.0):
    n = int(image.width * part)
    image.convert('RGB').crop((0, 0, n, n)).resize((128, 128), Image.LANCZOS).save(OUT / key / 'icon.png', optimize=True)

for key, folder, name, blocks in [
        ('desert', MW2, 'weapon_camo_desert', False), ('arctic', MW2, 'weapon_camo_arctic', False),
        ('multicam', MW3, 'weapon_camo_multi', False), ('digital_urban', MW3, 'weapon_camo_d_urban', True),
        ('hex', MW3, 'weapon_camo_hex', False), ('blue_tiger', MW2, 'weapon_camo_blue_tiger', False),
        ('red_tiger', MW2, 'weapon_camo_red_tiger', False), ('red', MW3, 'weapon_camo_red', True),
        ('fall', MW2, 'weapon_camo_orange_fall', False), ('kryptek', UI, 't6_camo_kryptek_typhon_pattern', False),
        ('cherry_blossom', UI, 't6_camo_blossom_pattern', False)]:
    source = read(folder, name)
    pattern = source.convert('RGB') if source.width >= 512 else enlarge(source, 512, blocks)
    save(key, 'pattern', pattern)
    icon(key, pattern)

carbon = read(UI, '~~-gcamo_carbon_fiber_spc*')
save('carbon_fiber', 'pattern', carbon.convert('RGB'))
save('carbon_fiber', 'normal', normal(read(UI, 'camo_carbon_fiber_nml')))
icon('carbon_fiber', carbon, 0.5)

gems = read(UI, '~~-gcamo_diamond_spc*')
save('diamond', 'pattern', gems.convert('RGB'))
save('diamond', 'normal', normal(read(UI, 'camo_diamond_nml')))
save('diamond', 'noise', read(UI, 'diamond_noise').convert('RGB'))
icon('diamond', gems, 0.35)

cracks = read(MTX, '~-gcamo_mystic_col')
save('afterlife', 'pattern', cracks.convert('RGB'))
save('afterlife', 'normal', normal(read(MTX, 'camo_mystic_nml')))
glow = [read(MTX, n).convert('RGB').resize((512, 512)) for n in ['camo_mystic_reveal', 'camo_mystic_heat']]
save('afterlife', 'glow', Image.merge('RGB', [glow[0].convert('L'), glow[1].convert('L'), Image.new('L', (512, 512))]))
save('afterlife', 'embers', read(MTX, 'camo_mystic_ember').convert('RGB'))
icon('afterlife', Image.fromarray((np.asarray(cracks.convert('RGB')).astype(float) * 2.6).clip(0, 255).astype('uint8')), 0.5)

goo = read(MTX, '*mtl_t6_wpn_toxic_camo_col')
save('115', 'pattern', goo.convert('RGB'))
save('115', 'normal', normal(read(MTX, 'mtl_t6_wpn_toxic_camo_nml')))
save('115', 'embers', read(MTX, '*mtl_t6_wpn_toxic_camo_e').convert('RGB'))
icon('115', goo)

# Dark Matter: flowing veins (red), clouds (green) and stars (blue), all tiling.
def noise(size, cells, seed):
    grid = np.random.default_rng(seed).random((cells, cells))
    at = np.arange(size) * cells / size
    i = at.astype(int); f = at - i; f = f * f * f * (f * (f * 6 - 15) + 10); j = (i + 1) % cells
    fx, fy = f[None, :], f[:, None]
    return (grid[np.ix_(i, i)] * (1 - fx) + grid[np.ix_(i, j)] * fx) * (1 - fy) + (grid[np.ix_(j, i)] * (1 - fx) + grid[np.ix_(j, j)] * fx) * fy
def layers(size, cells, seed):
    return sum(noise(size, cells << n, seed + n) * 0.5 ** n for n in range(5)) / 1.9375
n = 512
y, x = np.mgrid[0:n, 0:n]
def warped(field, a, b, by):
    return field[(y + (b - 0.5) * by).astype(int) % n, (x + (a - 0.5) * by).astype(int) % n]
a, b = layers(n, 3, 10), layers(n, 3, 30)
veins = 1 - np.abs(warped(layers(n, 4, 50), a, b, 260) - 0.5) * 2
veins = ((veins - veins.min()) / np.ptp(veins)) ** 9
clouds = warped(layers(n, 3, 70), b, a, 200)
clouds = (clouds - clouds.min()) / np.ptp(clouds)
stars = np.zeros((n, n)); spots = np.random.default_rng(5).integers(0, n, (420, 2))
for k, (sy, sx) in enumerate(spots):
    d = (np.minimum(abs(y - sy), n - abs(y - sy)) ** 2 + np.minimum(abs(x - sx), n - abs(x - sx)) ** 2)
    stars = np.maximum(stars, np.exp(-d / (0.6 + k % 7 * 0.25)) * (0.35 + k % 5 * 0.16))
flow = np.stack([veins, clouds, stars], -1)
save('dark_matter', 'pattern', Image.fromarray((flow * 255).clip(0, 255).astype('uint8')))
look = np.array([.02, .0, .05]) + clouds[..., None] ** 2 * np.array([.30, .04, .55]) + veins[..., None] * np.array([.85, .25, 1.0]) + stars[..., None]
icon('dark_matter', Image.fromarray((look.clip(0, 1) ** 0.75 * 255).astype('uint8')), 0.6)

(OUT / 'gold').mkdir(exist_ok=True)
read(MW3, 'weapon_camo_menu_gold').convert('RGB').resize((128, 128), Image.LANCZOS).save(OUT / 'gold/icon.png', optimize=True)
