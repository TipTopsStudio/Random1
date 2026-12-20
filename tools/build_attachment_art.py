"""Pictures for the attachments and where their kits sit on the world models.

Icons, the thermal scope picture and the flame sheets come from the extracted game folders.
Icons that no game ships are drawn from the kits by tools/attachment_icons.gd.
Name weapons to measure only those. Run before `python tools/build_attachments.py data`, which stores the offsets.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_attachments as b  # noqa: E402

os.chdir(b.ROOT)
GAME = os.path.join(b.X, "extracted")
ICONS = "assets/hud/attachments/"


def picture(zone, name):
    return Image.open(f"{GAME}/{zone}/images/{name}.dds").convert("RGBA")


def icon(image, name):
    image = image.crop(image.getbbox())
    image.thumbnail((232, 112), Image.LANCZOS) if max(image.width / 232, image.height / 112) > 1 else None
    sheet = Image.new("RGBA", (256, 128))
    sheet.alpha_composite(image, ((256 - image.width) // 2, (128 - image.height) // 2))
    sheet.save(f"{ICONS}{name}.png")


def rounds(count, gap):
    """Plain cartridges for the fire modes."""
    big = Image.new("RGBA", (1024, 512))
    draw = ImageDraw.Draw(big)
    width, step = 88, 88 + gap
    left = (1024 - (step * count - gap)) // 2
    for i in range(count):
        x = left + i * step
        draw.ellipse((x + 10, 60, x + width - 10, 250), fill=(196, 120, 72, 255))
        draw.rectangle((x + 10, 155, x + width - 10, 190), fill=(196, 120, 72, 255))
        draw.polygon([(x + 10, 186), (x + width - 10, 186), (x + width, 226), (x, 226)], fill=(206, 174, 92, 255))
        draw.rectangle((x, 226, x + width, 420), fill=(206, 174, 92, 255))
        draw.rectangle((x + 8, 420, x + width - 8, 432), fill=(120, 98, 48, 255))
        draw.rectangle((x, 432, x + width, 456), fill=(206, 174, 92, 255))
        draw.rectangle((x + 16, 226, x + 30, 420), fill=(244, 222, 156, 255))
        draw.rectangle((x + width - 18, 226, x + width, 456), fill=(158, 128, 64, 255))
    return big.resize((256, 128), Image.LANCZOS)


def barrel():
    """A long steel barrel with a threaded end. No game draws one."""
    big = Image.new("RGBA", (1024, 512))
    draw = ImageDraw.Draw(big)

    def tube(x0, x1, half):
        for i in range(-half, half):
            t = i / half  # lit from above
            shade = 0.30 + 0.70 * max(0.0, 1 - ((t + 0.38) / 0.75) ** 2) - 0.10 * max(0.0, t)
            draw.line((x0, 256 + i, x1, 256 + i), fill=tuple(int(c * shade) for c in (176, 184, 192)) + (255,))
    tube(60, 210, 62)
    tube(210, 250, 48)
    tube(250, 820, 36)
    for x in (360, 372, 384):
        draw.line((x, 222, x, 290), fill=(40, 43, 47, 255), width=5)
    tube(820, 930, 30)
    for x in range(826, 928, 13):
        draw.line((x, 226, x + 5, 286), fill=(38, 40, 44, 255), width=4)
    tube(930, 968, 40)
    draw.ellipse((956, 216, 980, 296), fill=(92, 98, 106, 255))
    draw.ellipse((962, 236, 976, 276), fill=(14, 15, 17, 255))
    return big.rotate(20, Image.BICUBIC, expand=False).resize((256, 128), Image.LANCZOS)


def art():
    os.makedirs(ICONS, exist_ok=True)
    names = {"reflex": "reflex", "acog": "acog", "holo": "eotech", "shotgun": "shotgun", "gl": "m203", "silencer": "suppressor", "xmags": "mags", "fmj": "fmj", "thermal": "thermal", "rapid": "dtap", "akimbo": "akimbo", "grip": "grip", "tactical": "tactical"}
    for ours, theirs in names.items():
        icon(picture("mw2_common_mp", "weapon_attachment_" + theirs), "mw2_" + ours)
    names = {"reflex": "reflex_iw5", "acog": "acog_2", "holo": "eotech_2", "hybrid": "magnifier", "shotgun": "shotgun", "gl": "m203", "silencer": "silencer_01", "xmags": "mags_iw5", "thermal": "thermal_scope_2", "rapid": "dtap", "akimbo": "akimbo_iw5", "tactical": "tactical", "hamr": "hamr_hybrid"}
    for ours, theirs in names.items():
        icon(picture("mw3_common_mp", "weapon_attachment_" + theirs), "mw3_" + ours)
    for ours, theirs in {"flamer": "ft", "gl": "gl", "shotgun": "mk"}.items():
        icon(picture("bo1_common_mp", f"menu_mp_weapons_attach_{theirs}_hirez"), "bo1_" + ours)
    for game in ("mw3", "bo1", "bo2", "ghosts"):  # the same round and magazines for everyone
        icon(picture("mw2_common_mp", "weapon_attachment_fmj"), game + "_fmj")
        if game != "mw3":
            icon(picture("mw2_common_mp", "weapon_attachment_mags"), game + "_xmags")
    icon(picture("mw2_common_mp", "weapon_attachment_akimbo"), "bo1_akimbo")
    for game in ("bo1", "bo2"):
        icon(picture("mw2_common_mp", "weapon_attachment_dtap"), game + "_rapid")
    for game in ("bo2", "bo1", "mw2", "mw3"):
        barrel().save(f"{ICONS}{game}_longbarrel.png")
    rounds(5, 30).save(ICONS + "bo2_selectfire.png")
    rounds(3, 30).save(ICONS + "ghosts_burst.png")
    rounds(1, 0).save(ICONS + "ghosts_semi.png")
    picture("mw2_common_mp", "scope_overlay_m14_night_1024#0").save("assets/hud/scopes/scope_mw2_thermal.png")
    for scope in ("anpvs", "nsp3a"):
        view = np.asarray(picture("bo1_common_mp", f"scope_overlay_{scope}_1024")).copy()
        if scope == "anpvs":  # its marks are dark blue, lost on our dark picture: light them like the other scope's
            y, x = np.mgrid[:1024, :1024]
            marks = np.hypot(x - 512, y - 512) < 268
            view[marks, :3] = (0, 235, 255)
            view[marks, 3] = np.clip(view[marks, 3] * 1.6, 0, 255)
        Image.fromarray(view).save(f"assets/hud/scopes/scope_bo1_{scope}.png")
    picture("common_mp", "scope_overlay_vzoom_1024").save("assets/hud/scopes/scope_bo2_vzoom.png")
    sheet = picture("bo1_common_mp", "fxt_smk_flamethrower")
    sheet.save("assets/fx/bo1/flame_smoke.png")
    base = picture("bo1_common_mp", "fxt_fire_flame_base_01")
    glow = np.asarray(base).copy()
    glow[..., 3] = glow[..., :3].max(2)
    Image.fromarray(glow).save("assets/fx/bo1/flame_base.png")


def acc(g,bn,i):
    a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];w={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    t=np.dtype({5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]);st=v.get('byteStride') or t.itemsize*w
    return np.ndarray((a['count'],w),t,bytes(bn[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]),a.get('byteOffset',0),(st,t.itemsize))
def raw(g, bn, keep):
    out=[];info=[]
    for n in g['nodes']:
        if 'mesh' not in n: continue
        for pr in g['meshes'][n['mesh']]['primitives']:
            mn=g['materials'][pr['material']]['name'] if 'material' in pr else ''
            if not keep(mn.lower(),n.get('name','').lower()): continue
            p=acc(g,bn,pr['attributes']['POSITION']).astype(float)
            if 'JOINTS_0' in pr['attributes']:
                s=g['skins'][n['skin']];j=acc(g,bn,pr['attributes']['JOINTS_0']);u=set(g['nodes'][s['joints'][x]]['name'] for x in set(j[:,0]))
            else: u='static'
            info.append((n.get('name'),mn,u,p.min(0).round(1).tolist(),p.max(0).round(1).tolist()));out.append(p)
    return np.concatenate(out)
def icp(v, w, near=()):
    rng=np.random.default_rng(0);sv=v[rng.permutation(len(v))[:5000]];tr=cKDTree(w);best=None
    for start in (*near,w.max(0)-v.max(0),(w.max(0)+w.min(0)-v.max(0)-v.min(0))/2,w.min(0)-v.min(0)):
        t=start.copy()
        for _ in range(60):
            d,i=tr.query(sv+t);ok=d<=np.quantile(d,.7);r=w[i[ok]]-(sv[ok]+t);step=np.median(r,0)*.5+r.mean(0)*.5;t+=step
            if np.abs(step).max()<1e-4: break
        e=np.quantile(tr.query(sv+t)[0],.5)
        if best is None or e<best[0]: best=(e,t)
    return best


def offsets(keys):
    found = json.load(open("build/world_offsets.json")) if os.path.exists("build/world_offsets.json") else {}
    for key, (game, _, view, _) in b.GUNS.items():
        if keys and key not in keys:
            continue
        model = b.load_glb(view, (b.PEACE if key == "peacekeeper" else b.BO2) + "images") if game == "bo2" else None
        if model:
            v = np.concatenate([p["pos"] for p in model.parts])
            path, keep = f"sunset/cast/world/{key}_world.glb", lambda m, n: True
            if key == "an94":  # its world model is part of the operator
                path, keep = "sunset/cast/fbi_player.glb", lambda m, n: "an94" in m or "world_mag" in n
            w = raw(*b.old.read_glb(path), keep)
            w = np.c_[w[:, 0], -w[:, 2], w[:, 1]]
        else:
            hands = ("viewarm", "viewhand", "glove", "arm_", "hand", "sleeve", "seal", "suppressor", "knife")
            v = raw(*b.old.read_glb(f"sunset/cast/{key}_viewmodel.glb"), lambda m, n: not any(h in m for h in hands))
            w = raw(*b.old.read_glb(f"sunset/cast/world/{key}_world.glb"), lambda m, n: True)
        # The M8A1's two models differ most, so it needs a start close to the answer.
        near = {"m8a1": [-10.0, 0.0, -1.0]}
        gap, shift = icp(v, w, [np.array(near[key])] if key in near else [])
        if game not in ("bo2", "ghosts"):  # these files keep height in Y, the skeletons in Z
            shift = np.array([shift[0], -shift[2], shift[1]])
        found[key] = [round(float(x), 3) for x in shift]
        if key == "mpl":  # its world model has other proportions, so go by the bones the sights hang on
            found[key] = [-4.5, 0.0, -1.2]
        if key == "hk21":  # the two models differ in their stocks, but every bone agrees on this
            found[key] = [-9.765, -0.01, -2.225]
        print(key, "gap", round(gap, 3), found[key])
    return found


if __name__ == "__main__":
    art()
    if "art" not in sys.argv:
        result = offsets(sys.argv[1:])
        json.dump(result, open("build/world_offsets.json", "w"))
