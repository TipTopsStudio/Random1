# Converts the perk pictures exported from each game into assets/hud/perks.
# usage: python tools/build_perk_icons.py <extracted folder> <Black Ops II images folder>
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw

src, bo2 = Path(sys.argv[1]), Path(sys.argv[2])
out = Path(__file__).resolve().parent.parent / 'assets/hud/perks'
SIZE = 128
PERKS = {
    'sleight_of_hand': ('mw3', 'specialty_fastreload'), 'scavenger': ('mw2', 'specialty_scavenger'),
    'marathon': ('bo1', 'perk_marathon_256'), 'lightweight': ('bo1', 'perk_lightweight_256'),
    'flak_jacket': ('bo1', 'perk_flak_jacket_256'), 'ghost': ('bo1', 'perk_ghost_256'),
    'hardline': ('mw3', 'specialty_hardline'), 'stopping_power': ('mw2', 'specialty_bulletdamage'),
    'toughness': ('bo2', 'perk_warrior_256'), 'quickdraw': ('mw3', 'specialty_quickdraw'),
    'steady_aim': ('mw3', 'specialty_steadyaim'), 'ninja': ('bo1', 'perk_ninja_256'),
    'sitrep': ('mw3', 'specialty_bombsquad'), 'tactical_mask': ('bo1', 'perk_tactical_mask_256'),
    'blast_shield': ('mw3', 'specialty_blastshield'),
}

def read(game, name):
    folder = bo2 if game == 'bo2' else src / f'{game}_common_mp/images'
    return Image.open(folder / f'{name}.dds').convert('RGBA').resize((SIZE, SIZE), Image.LANCZOS)

# Black Ops II has no Pro perks, so its own picture goes in a star like those of Black Ops.
def star_of(art):
    big = SIZE * 4
    points = [(big / 2 + math.sin(i * math.pi / 5) * big * r, big * 0.535 - math.cos(i * math.pi / 5) * big * r)
              for i in range(10) for r in [0.5 if i % 2 == 0 else 0.235]]
    mask = Image.new('L', (big, big))
    ImageDraw.Draw(mask).polygon(points, fill=255)
    glow = Image.radial_gradient('L').resize((big, big))
    face = Image.composite(Image.new('RGBA', (big, big), (9, 30, 30, 255)), Image.new('RGBA', (big, big), (38, 92, 84, 255)), glow)
    size = int(big * 0.62)
    face.alpha_composite(art.resize((size, size), Image.LANCZOS), ((big - size) // 2, int(big * 0.535) - size // 2))
    star = Image.composite(face, Image.new('RGBA', (big, big)), mask)
    ImageDraw.Draw(star).line(points + points[:2], fill=(122, 190, 178, 255), width=9, joint='curve')
    return star.resize((SIZE, SIZE), Image.LANCZOS)

for key, (game, name) in PERKS.items():
    read(game, name).save(out / f'{key}.png')
    if game == 'bo2':
        pro = star_of(Image.open(bo2 / f'{name}.dds').convert('RGBA'))
    else:
        pro = read(game, name + ('_pro' if game == 'bo1' else '_upgrade'))
    pro.save(out / f'{key}_pro.png')
