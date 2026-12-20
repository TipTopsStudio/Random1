"""Build the attachment kits of the assault rifles, submachine guns, shotguns, light machine guns, sniper rifles and handguns from the extracted game files.

Every weapon gets sunset/cast/attachments/<key>.glb: the skeleton of its shipped first person model, the
attachment meshes of its own game, and the hand animations those attachments use. Mount points, hidden
sights, clips and timings are read from each game's weapon files. Nothing here is placed by eye.

    python tools/build_attachments.py [key ...]

Needs the extraction folder (build/export/.../extracted), attach_dump (BO2 attachment files, bo2_dlc for
the Peacekeeper) and the Ghosts ZoneTool dump. The results are committed, so the game never needs those folders.
"""
import glob
import io
import json
import math
import os
import re
import struct
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
X = os.path.join(ROOT, "build/export/COD Making Tool/export models")
E = X + "/extracted/"
GHOSTS = os.environ.get("GHOSTS_DUMP", "F:/Cracked PC Games/Call of Duty Ghosts/dump/assets/")
OUT = os.path.join(ROOT, "sunset/cast/attachments/")
sys.path[:0] = [X + "/scripts", os.path.dirname(os.path.abspath(__file__))]
import build_assets as old  # noqa: E402  the original rifle builder
import cast_reader as cast  # noqa: E402

BO2, MW2, MW3, BO1 = (E + d for d in ("common_mp/", "mw2_common_mp/", "mw3_common_mp/", "bo1_common_mp/"))
PEACE = E + "bo2_peacekeeper/"  # the Peacekeeper came with a map pack
TO_ZUP = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float)

# key: game, weapon name in that game's files, source gun model, plain idle clip the shipped model was posed with
GUNS = {
    "an94": ("bo2", "an94", BO2 + "model_export/t6_wpn_ar_an94_view_lod0.glb", "viewmodel_an94_idle"),
    "scarh": ("bo2", "scar", BO2 + "model_export/t6_wpn_ar_scarh_view_lod0.glb", "viewmodel_scar_h_idle"),
    "m27": ("bo2", "hk416", BO2 + "model_export/t6_wpn_ar_hk416_view_lod0.glb", "viewmodel_hk416_idle"),
    "m8a1": ("bo2", "xm8", BO2 + "model_export/t6_wpn_ar_xm8_view_lod0.glb", "viewmodel_xm8_idle"),
    "tavor": ("mw2", "tavor", MW2 + "model_export/viewmodel_tavor_lod0.glb", "viewmodel_tavor_hb_open_idle"),
    "m4a1": ("mw2", "m4", MW2 + "model_export/viewmodel_m4_lod0.glb", "viewmodel_m4_idle"),
    "f2000": ("mw2", "fn2000", MW2 + "model_export/viewmodel_f2000_lod0.glb", "viewmodel_fn2000_idle"),
    "acr": ("mw3", "acr", MW3 + "model_export/viewmodel_remington_acr_iw5_lod0.glb", "viewmodel_acr_idle"),
    "g36c": ("mw3", "g36c", MW3 + "model_export/viewmodel_g36_iw5_lod0.glb", "viewmodel_g36_idle"),
    "scarl": ("mw3", "scar", MW3 + "model_export/viewmodel_scar_iw5_lod0.glb", "viewmodel_scar_h_idle"),
    "famas": ("bo1", "famas", BO1 + "model_export/t5_weapon_famas_viewmodel_lod0.glb", "viewmodel_famas_idle_loop"),
    "galil": ("bo1", "galil", BO1 + "model_export/t5_weapon_galil_viewmodel_lod0.glb", "viewmodel_galil_idle_loop"),
    "commando": ("bo1", "commando", BO1 + "model_export/t5_weapon_commando_viewmodel_lod0.glb", "viewmodel_commando_idle"),
    "ak47": ("bo1", "ak47", BO1 + "model_export/t5_weapon_ak47_viewmodel_lod0.glb", "viewmodel_ak47_idle"),
    "honeybadger": ("ghosts", "honeybadger", "", "viewmodel_honeybadger_idle"),
    "ump45": ("mw2", "ump45", MW2 + "model_export/viewmodel_ump45_lod0.glb", "viewmodel_ump45_idle"),
    "p90": ("mw3", "p90", MW3 + "model_export/viewmodel_p90_iw5_lod0.glb", "viewmodel_p90_idle"),
    "pp90m1": ("mw3", "pp90m1", MW3 + "model_export/viewmodel_pp90m1_iw5_lod0.glb", "viewmodel_pp90m1_idle"),
    "mp7": ("mw3", "mp7", MW3 + "model_export/viewmodel_mp7_iw5_lod0.glb", "viewmodel_mp7_idle"),
    "pm9": ("mw3", "m9", MW3 + "model_export/viewmodel_uzi_m9_iw5_lod0.glb", "viewmodel_uzi_m9_idle"),
    "ak74u": ("bo1", "ak74u", BO1 + "model_export/t5_weapon_ak74u_viewmodel_lod0.glb", "viewmodel_ak74u_idle"),
    "mp5k": ("bo1", "mp5k", BO1 + "model_export/t5_weapon_mp5_viewmodel_lod0.glb", "viewmodel_mp5_grip_idle"),
    "mpl": ("bo1", "mpl", BO1 + "model_export/t5_weapon_mpl_viewmodel_lod0.glb", "viewmodel_mpl_sw_idle_loop"),
    "pdw57": ("bo2", "pdw57", BO2 + "model_export/t6_wpn_smg_pdw57_view_lod0.glb", "viewmodel_pdw57_idle"),
    "vector": ("bo2", "vector", BO2 + "model_export/t6_wpn_smg_vector_view_lod0.glb", "viewmodel_vector_idle"),
    "msmc": ("bo2", "insas", BO2 + "model_export/t6_wpn_smg_msmc_view_lod0.glb", "viewmodel_msmc_idle"),
    "peacekeeper": ("bo2", "peacekeeper", PEACE + "model_export/t6_wpn_smg_peacekeeper_view_lod0.glb", "viewmodel_peacekeeper_idle"),
    "model1887": ("mw2", "model1887", MW2 + "model_export/viewmodel_model_1887_lod0.glb", "viewmodel_model1887_idle"),
    "striker": ("mw3", "striker", MW3 + "model_export/viewmodel_striker_iw5_lod0.glb", "viewmodel_striker_idle"),
    "spas12": ("bo1", "spas", BO1 + "model_export/t5_weapon_spas_viewmodel_lod0.glb", "viewmodel_spas12_idle"),
    "r870": ("bo2", "870mcs", BO2 + "model_export/t6_wpn_shotty_870mcs_view_lod0.glb", "viewmodel_870mcs_idle"),
    "ksg": ("bo2", "ksg", BO2 + "model_export/t6_wpn_shotty_ksg_view_lod0.glb", "viewmodel_ksg_idle"),
    "rpd": ("mw2", "rpd", MW2 + "model_export/viewmodel_rpd_lod0.glb", "viewmodel_rpd_idle"),
    "aug": ("mw2", "aug", MW2 + "model_export/viewmodel_steyr_lmg_lod0.glb", "viewmodel_aug_idle"),
    "l86": ("mw3", "sa80", MW3 + "model_export/viewmodel_sa80_iw5_lod0.glb", "viewmodel_sa80lmg_idle"),
    "mg36": ("mw3", "mg36", MW3 + "model_export/viewmodel_mg36_lod0.glb", "viewmodel_mg36_idle"),
    "hk21": ("bo1", "hk21", BO1 + "model_export/t5_weapon_hk21_viewmodel_lod0.glb", "viewmodel_hk21_idle"),
    "rpk": ("bo1", "rpk", BO1 + "model_export/t5_weapon_rpk_viewmodel_lod0.glb", "viewmodel_rpk_idle"),
    "lsat": ("bo2", "lsat", BO2 + "model_export/t6_wpn_lmg_lsat_view_lod0.glb", "viewmodel_lsat_idle"),
    "cheytac": ("mw2", "cheytac", MW2 + "model_export/viewmodel_cheytac_lod0.glb", "viewmodel_cheytac_idle"),
    "barrett": ("mw2", "barrett", MW2 + "model_export/viewmodel_barrett_lod0.glb", "viewmodel_barrett_idle"),
    "msr": ("mw3", "msr", MW3 + "model_export/viewmodel_remington_msr_iw5_lod0.glb", "viewmodel_msr_idle"),
    "as50": ("mw3", "as50", MW3 + "model_export/viewmodel_as50_iw5_lod0.glb", "viewmodel_as50_idle"),
    "l118a": ("mw3", "l96a1", MW3 + "model_export/viewmodel_l96a1_iw5_lod0.glb", "viewmodel_L96_idle"),
    "psg1": ("bo1", "psg1", BO1 + "model_export/t5_weapon_psg1_viewmodel_lod0.glb", "viewmodel_psg1_idle_loop"),
    "dsr50": ("bo2", "dsr50", BO2 + "model_export/t6_wpn_sniper_dsr50_view_lod0.glb", "viewmodel_dsr50_idle"),
    "ballista": ("bo2", "ballista", BO2 + "model_export/t6_wpn_sniper_ballista_view_lod0.glb", "viewmodel_ballista_idle"),
    "deagle": ("mw2", "deserteagle", MW2 + "model_export/viewmodel_desert_eagle_tactical_lod0.glb", "viewmodel_desert_eagle_idle"),
    "coltanaconda": ("mw2", "coltanaconda", MW2 + "model_export/viewmodel_colt_anaconda_lod0.glb", "viewmodel_coltanaconda_idle"),
    "p99": ("mw3", "p99", MW3 + "model_export/viewmodel_walther_p99_iw5_lod0.glb", "viewmodel_p99_idle"),
    "beretta393": ("mw2", "beretta393", MW2 + "model_export/viewmodel_beretta_393_lod0.glb", "viewmodel_beretta393_idle"),
    "fmg9": ("mw3", "fmg9", MW3 + "model_export/viewmodel_fmg_iw5_lod0.glb", "viewmodel_fmg_idle"),
    "cz75": ("bo1", "cz75", BO1 + "model_export/t5_weapon_viewmodel_cz75_lod0.glb", "viewmodel_cz75_sw_idle"),
    "m1911": ("bo1", "m1911", BO1 + "model_export/t5_weapon_1911_viewmodel_lod0.glb", "viewmodel_colt1911_sw_idle"),
}
PISTOLS = {
    "deagle": {"silencer": "silencer", "fmj": "fmj", "tactical": "tactical", "xmags": "xmags", "akimbo": "akimbo"},
    "coltanaconda": {"silencer": "silencer", "fmj": "fmj", "tactical": "tactical", "akimbo": "akimbo"},
    "p99": {"silencer": "silencer02", "fmj": "fmj", "tactical": "tactical", "xmags": "xmags", "akimbo": "akimbo"},
    "beretta393": {"reflex": "reflex", "fmj": "fmj", "silencer": "silencer", "xmags": "xmags", "akimbo": "akimbo"},
    "fmg9": {"reflex": "reflexsmg", "fmj": "fmj", "silencer": "silencer02", "xmags": "xmags", "akimbo": "akimbo"},
    "cz75": {"ironsights": "upgradesight", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip", "akimbo": "dw"},
    "m1911": {"ironsights": "upgradesight", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip", "akimbo": "dw"},
}
# Modern Warfare 2 never put a suppressor on these two. They take the USP's: where its back goes, at the end of the barrel.
BARREL_ENDS = {"deagle": [7.36, 0.0, 1.5], "coltanaconda": [11.35, 0.0, 1.57]}
SNIPERS = ("cheytac", "barrett", "msr", "as50", "l118a", "psg1", "dsr50", "ballista")
LMGS = ("rpd", "aug", "l86", "mg36", "hk21", "rpk", "lsat")
SMGS = ("ump45", "p90", "pp90m1", "mp7", "pm9", "ak74u", "mp5k", "mpl", "pdw57", "vector", "msmc", "peacekeeper")

# Our attachment id -> name in each game's files. The order is the order of the menu.
NAMES = {
    "bo2": {"reflex": "reflex", "acog": "acog", "holo": "holo", "grip": "grip", "selectfire": "sf", "silencer": "silencer",
            "fmj": "fmj", "xmags": "extclip", "gl": "gl"},
    "mw2": {"reflex": "reflex", "acog": "acog", "holo": "eotech", "thermal": "thermal", "shotgun": "shotgun", "gl": "gl",
            "silencer": "silencer", "fmj": "fmj", "xmags": "xmags"},
    "mw3": {"reflex": "reflex", "acog": "acog", "holo": "eotech", "hybrid": "hybrid", "thermal": "thermal", "shotgun": "shotgun",
            "gl": "m320", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags"},
    "bo1": {"reflex": "reflex", "acog": "acog", "elbit": "elbit", "shotgun": "mk", "gl": "gl", "flamer": "ft",
            "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
    "ghosts": {"reflex": "reflex", "acog": "acog", "holo": "eotech", "thermal": "thermal", "grip": "grip", "gl": "gl",
               "burst": "firetypeburst", "semi": "firetypesingle", "fmj": "fmj", "xmags": "xmags"},
}
SMG_NAMES = {
    "mw2": {"reflex": "reflex", "acog": "acog", "rapid": "rof", "holo": "eotech", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags",
            "akimbo": "akimbo", "thermal": "thermal"},
    "mw3": {"reflex": "reflexsmg", "acog": "acogsmg", "rapid": "rof", "holo": "eotechsmg", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags",
            "hamr": "hamrhybrid", "thermal": "thermalsmg"},
    "bo2": {"reflex": "reflex", "holo": "holo", "grip": "grip", "selectfire": "sf", "rapid": "rf", "silencer": "silencer", "fmj": "fmj",
            "xmags": "extclip", "longbarrel": "extbarrel"},
    "bo1": {"reflex": "reflex", "acog": "acog", "rapid": "rf", "elbit": "elbit", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
}
SHOTGUNS = {
    "model1887": {"fmj": "fmj", "xmags": "xmags", "longbarrel": "extbarrel", "akimbo": "akimbo"},
    "striker": {"reflex": "reflex", "fmj": "fmj", "xmags": "xmags", "silencer": "silencer03", "longbarrel": "extbarrel"},
    "spas12": {"fmj": "fmj", "xmags": "extclip", "silencer": "silencer", "longbarrel": "extbarrel"},
    "r870": {"reflex": "reflex", "fmj": "fmj", "xmags": "extclip", "silencer": "silencer", "longbarrel": "extbarrel"},
    "ksg": {"reflex": "reflex", "fmj": "fmj", "xmags": "extclip", "silencer": "silencer", "longbarrel": "extbarrel"},
}
SHOTGUN_SHARED = {"silencer": "silencer_shotgun", "xmags": "extclip_sniper"}  # what the two BO2 shotguns list in their files
BY_HAND = {"rechamberAnim": "rechamber", "reloadStartAnim": "reload_start", "reloadEndAnim": "reload_end"}  # a pair of lever actions
LMG_NAMES = {
    "mw2": {"reflex": "reflex", "acog": "acog", "holo": "eotech", "thermal": "thermal", "grip": "grip", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags"},
    "mw3": {"reflex": "reflexlmg", "acog": "acog", "holo": "eotechlmg", "thermal": "thermal", "grip": "grip", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags"},
    "bo1": {"reflex": "reflex", "acog": "acog", "elbit": "elbit", "infrared": "ir", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
    "bo2": {"reflex": "reflex", "acog": "acog", "holo": "holo", "hybrid": "dualoptic", "grip": "grip", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
}
BOLTS = ("cheytac", "msr", "l118a")
SNIPER_NAMES = {
    "mw2": {"acog": "acog", "thermal": "thermal", "silencer": "silencer", "fmj": "fmj", "xmags": "xmags"},
    "mw3": {"acog": "acog", "thermal": "thermal", "silencer": "silencer03", "fmj": "fmj", "xmags": "xmags"},
    "bo1": {"acog": "acog", "infrared": "ir", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
    "bo2": {"acog": "acog", "vzoom": "vzoom", "silencer": "silencer", "fmj": "fmj", "xmags": "extclip"},
}
SNIPER_SHARED = {"acog": "acog_sniper", "xmags": "extclip_sniper"}
LMG_SHARED = {"xmags": "extclip_lmg"}
# Black Ops has no suppressed machine guns. These rifles lend their suppressor: the RPK is a long AK, the HK21 shares the Galil's big one.
BORROWED = {"rpk": ("ak47", "mtl_t5_weapon_suppressor_ak"), "hk21": ("galil", "mtl_weapon_suppressor")}
SMG_SHARED = {"silencer": "silencer_smg", "rapid": "rf_fast"}  # BO2 keeps the numbers of these per weapon class

# Weapon file field -> clip name used by the match
SLOTS = {
    "idleAnim": "idle", "fireAnim": "fire", "adsFireAnim": "ads_fire", "reloadAnim": "reload", "reloadEmptyAnim": "reload_empty",
    "raiseAnim": "pullout", "dropAnim": "putaway", "firstRaiseAnim": "first_raise", "adsUpAnim": "ads_up", "adsDownAnim": "ads_down",
    "sprintInAnim": "sprint_in", "sprintLoopAnim": "sprint_loop", "sprintOutAnim": "sprint_out",
    "crawlInAnim": "crawl_in", "crawlForwardAnim": "crawl_forward", "crawlBackAnim": "crawl_back",
    "crawlRightAnim": "crawl_right", "crawlLeftAnim": "crawl_left", "crawlOutAnim": "crawl_out",
}
ALT_SLOTS = {
    "idleAnim": "idle", "fireAnim": "fire", "reloadAnim": "reload", "reloadStartAnim": "reload_start", "reloadEndAnim": "reload_end",
    "rechamberAnim": "rechamber", "raiseAnim": "pullout", "dropAnim": "putaway", "altRaiseAnim": "alt_in",
    "sprintInAnim": "sprint_in", "sprintLoopAnim": "sprint_loop", "sprintOutAnim": "sprint_out", "adsFireAnim": "ads_fire",
    "adsUpAnim": "ads_up", "adsDownAnim": "ads_down",
}
ALT_STATS = ("burstFireDelay", "displayName", "fireType", "clipSize", "startAmmo", "maxAmmo", "damage", "minDamage", "maxDamageRange", "minDamageRange",
             "fireTime", "reloadTime", "reloadEmptyTime", "reloadStartTime", "reloadEndTime", "rechamberTime", "altRaiseTime", "shotCount",
             "explosionRadius", "explosionInnerDamage", "explosionOuterDamage", "projectileSpeed", "projectileSpeedUp", "fireSoundPlayer",
             "segmentedReload", "reloadAmmoAdd", "adsZoomFov", "adsZoomFov1", "adsSpread", "hipSpreadStandMin", "hipSpreadMax")
STAT_FIELDS = ("clipSize", "adsZoomFov", "adsZoomFov1", "adsTransInTime", "adsTransOutTime", "adsViewKickCenterSpeed",
               "fireSoundPlayer", "maxDamageRange", "minDamageRange", "damage", "minDamage", "reloadTime", "reloadEmptyTime")


def weapon(path):
    parts = open(path, encoding="latin1").read().split("\\")
    return dict(zip(parts[1::2], parts[2::2]))


def mat4(node):
    m = np.eye(4)
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                 [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                 [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    m[:3, :3] *= np.array(node.get("scale", [1, 1, 1]))
    m[:3, 3] = node.get("translation", [0, 0, 0])
    return m


class Model:
    """A mesh with its bones, in CoD's own space (inches, X forward, Z up)."""

    def __init__(self):
        self.bones = []   # (name, parent index or -1, local translation, local rotation, bind matrix)
        self.parts = []   # dict(name, material, color image, normal image, pos, nrm, uv, joints, weights, index)

    def bone(self, name):
        return next((i for i, b in enumerate(self.bones) if b[0] == name), -1)


def load_glb(path, images):
    g, data = old.read_glb(path)
    nodes = g["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    glob_m = {}

    def world(i):
        if i not in glob_m:
            glob_m[i] = (world(parent[i]) if i in parent else np.eye(4)) @ mat4(nodes[i])
        return glob_m[i]

    def accessor(i):
        a = g["accessors"][i]
        view = g["bufferViews"][a["bufferView"]]
        kind, size = {5120: ("i1", 1), 5121: ("u1", 1), 5122: ("<i2", 2), 5123: ("<u2", 2), 5125: ("<u4", 4), 5126: ("<f4", 4)}[a["componentType"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        at = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", size * width)
        raw = np.frombuffer(bytes(data[at:at + stride * (a["count"] - 1) + size * width]), np.uint8)
        idx = np.arange(a["count"])[:, None] * stride + np.arange(size * width)[None, :]
        out = raw[idx].copy().view(kind).reshape(a["count"], width)
        if a.get("normalized"):
            out = out / float(np.iinfo(out.dtype).max)
        return out

    def image(info):
        if not info:
            return None
        uri = g["images"][g["textures"][info["index"]]["source"]].get("uri", "").replace("\\", "/")
        name = os.path.splitext(os.path.basename(uri))[0]
        return next((p for p in (f"{images}/{name}.dds", f"{images}/{name}.png") if os.path.exists(p)), None) if name else None

    model = Model()
    joints = sorted({j for s in g.get("skins", []) for j in s["joints"]})
    for j in joints:
        n = nodes[j]
        up = joints.index(parent[j]) if parent.get(j) in joints else -1
        rot = n.get("rotation", [0, 0, 0, 1]) if up >= 0 else [0, 0, 0, 1]
        model.bones.append((n["name"], up, list(n.get("translation", [0, 0, 0])), rot, TO_ZUP @ world(j)))
    for i, n in enumerate(nodes):
        if "mesh" not in n:
            continue
        for prim in g["meshes"][n["mesh"]]["primitives"]:
            at = prim["attributes"]
            pos = accessor(at["POSITION"]).astype(float)
            nrm = accessor(at["NORMAL"]).astype(float)
            hom = np.c_[pos, np.ones(len(pos))]
            if "skin" in n:
                skin = g["skins"][n["skin"]]
                ibm = accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
                local = accessor(at["JOINTS_0"]).astype(int)
                weight = accessor(at["WEIGHTS_0"]).astype(float)
                pal = np.array([world(j) @ ibm[k] for k, j in enumerate(skin["joints"])])
                m = np.einsum("vk,vkij->vij", weight, pal[local])
                index = np.array([joints.index(j) for j in skin["joints"]])[local]
            else:
                m = np.repeat(world(i)[None], len(pos), 0)
                index, weight = np.zeros((len(pos), 4), int), np.tile([1.0, 0, 0, 0], (len(pos), 1))
            m = TO_ZUP @ m
            nrm = np.einsum("vij,vj->vi", m[:, :3, :3], nrm)
            mat = g["materials"][prim["material"]]
            # Surfaces share one vertex buffer, so keep only the vertices this one draws.
            used, order = np.unique(accessor(prim["indices"]).astype(int).reshape(-1), return_inverse=True)
            model.parts.append({
                "name": n.get("name", ""), "material": mat["name"].split("/")[-1],
                "color": image(mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")), "normal": image(mat.get("normalTexture")),
                "pos": np.einsum("vij,vj->vi", m, hom)[used, :3], "nrm": (nrm / np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9))[used],
                "uv": accessor(at["TEXCOORD_0"]).astype(float)[used], "joints": index[used], "weights": weight[used],
                "index": order.reshape(-1)})
    return model


def ghost_image(name):
    found = sorted(glob.glob(f"{GHOSTS}/images/{glob.escape(name)}.dds")) + \
        sorted(glob.glob(f"{GHOSTS}/streamed_images/{glob.escape(name)}_stream*.dds"), key=os.path.getsize, reverse=True)
    return found[0] if found else None


def load_cast(name):
    top = next(n for n in cast.load(f"{GHOSTS}/xmodel/{name}.cast")[0].children if n.kind == "modl")
    model = Model()
    for b in top.of("skel")[0].children:
        up = b.one("p", 0)
        up = -1 if up == 0xFFFFFFFF else up
        t, r = list(b.one("lp", (0, 0, 0))), list(b.one("lr", (0, 0, 0, 1)))
        m = mat4({"translation": t, "rotation": r})
        model.bones.append((b.one("n"), up, t, r, model.bones[up][4] @ m if up >= 0 else m))
    mats = {m.key: m.one("n") for m in top.of("matl")}
    for s in top.of("mesh"):
        pos = np.array(s.get("vp"), float)
        influence = s.one("mi", 1)
        joints, weights = np.zeros((len(pos), 4), int), np.zeros((len(pos), 4))
        joints[:, :influence] = np.array(s.get("wb", [0] * len(pos))).reshape(len(pos), -1)[:, :4]
        weights[:, :influence] = np.array(s.get("wv", [1.0] * len(pos))).reshape(len(pos), -1)[:, :4]
        info = json.load(open(f"{GHOSTS}/materials/{mats[s.one('m')]}.json"))
        pics = {}
        for t in info["textureTable"]:
            pics.setdefault(t["semantic"], t["image"])
        model.parts.append({
            "name": s.one("n"), "material": mats[s.one("m")].split("/")[-1], "color": ghost_image(pics.get(2, "")),
            "normal": ghost_image(pics[5]) if 5 in pics and not pics[5].startswith("$") else None, "pos": pos,
            "nrm": np.array(s.get("vn"), float), "uv": np.array(s.get("u0"), float), "joints": joints, "weights": weights,
            "index": np.array(s.get("f"), int)})
    return model


def png(path, kind):
    """Convert a game image. kind: color, normal, glass (keeps alpha), light or red_green (sight pictures, added to the view)."""
    im = Image.open(path)
    im = im.convert("RGBA") if im.mode not in ("RGB", "RGBA") else im
    if kind == "normal":
        a = np.asarray(im.convert("RGBA"), np.float32)
        # DXT5nm keeps X in alpha. BC5 keeps X in red and leaves blue empty.
        packed = a[..., 3].min() < 250 and np.abs(a[..., 0] - a[..., 2]).mean() < 4
        nx, ny = (a[..., 3] if packed else a[..., 0]) / 127.5 - 1, a[..., 1] / 127.5 - 1
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        im = Image.fromarray(np.clip(np.stack([nx, ny, nz], -1) * 127.5 + 127.5, 0, 255).astype(np.uint8), "RGB")
    elif kind == "light":
        a = np.asarray(im.convert("RGBA"), np.float32)
        if a[..., 3].min() < 250:
            a[..., :3] *= a[..., 3:] / 255
        if np.abs(a[..., 0] - a[..., 2]).max() < 24:  # white masks are tinted red by the game
            a[..., :3] *= (1.0, 0.13, 0.07)
        im = Image.fromarray(a[..., :3].astype(np.uint8), "RGB")
    elif kind == "red_green":  # Black Ops II keeps the line in red and its glow in green, and tints both at runtime
        a = np.asarray(im.convert("RGB"), np.float32)
        glow = np.clip(a[..., 0] + a[..., 1] * 0.22, 0, 255)
        im = Image.fromarray(np.stack([glow, a[..., 0] * 0.16, a[..., 0] * 0.1], -1).astype(np.uint8), "RGB")
    elif kind == "color":
        im = im.convert("RGB")
    else:
        im = im.convert("RGBA")
    im.thumbnail((512, 512) if kind == "normal" else (1024, 1024), Image.LANCZOS)
    out = io.BytesIO()
    if kind == "color":
        im.save(out, "JPEG", quality=92, subsampling=0)
    else:
        im.save(out, "PNG", optimize=True)
    return out.getvalue()


def layer(name):
    """How the game draws a sight surface: body, glass, light (a lit picture), screen, lines or mark (thermal)."""
    if re.search("thermal.*scanlines", name):
        return "lines"
    if re.search("thermal.*screen", name):
        return "screen"
    if "dualfov" in name:
        return "mark"
    if re.search("lens|lighton|reticle_base|crosshair|_shade|_alpha[12]$", name):
        return "glass"
    if re.search("reticle|red_cross|red_dot[23]|reflex_red_dot|reader_bars", name):
        return "light"
    return "body"


def kept(name):
    """Godot drops a trailing "_loop" from clip names when it imports them, so give those another ending."""
    if isinstance(name, dict):
        return {k: kept(v) for k, v in name.items()}
    if not isinstance(name, str):
        return name
    return name + "_x" if name.startswith("viewmodel_") and name.endswith("loop") else name


class Kit:
    def __init__(self, key):
        base, self.shipped_bin = old.read_glb(f"{ROOT}/sunset/cast/{key}_viewmodel.glb")
        self.shipped = base
        self.nodes = json.loads(json.dumps(base["nodes"]))
        for n in self.nodes:
            n.pop("mesh", None)
            n.pop("skin", None)
        self.g = {"asset": {"version": "2.0", "generator": "build_attachments.py"}, "scene": 0, "scenes": base["scenes"], "nodes": self.nodes,
                  "meshes": [], "skins": [], "materials": [], "images": [], "textures": [], "accessors": [], "bufferViews": [], "animations": [],
                  "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
        self.bin = bytearray()
        self.pics, self.mats, self.clips = {}, {}, {}
        self.joints = {base["nodes"][j]["name"]: j for s in reversed(base["skins"]) for j in reversed(s["joints"])}
        self.gun_bones = {base["nodes"][j]["name"] for s in base["skins"][1:] for j in s["joints"]}
        self.extra = {}  # bone name in an animation -> node, for parts that have their own bones

    def put(self, array, target=None, bounds=False):
        array = np.ascontiguousarray(array)
        at, size = old.append_buffer(self.bin, array.tobytes())
        view = {"buffer": 0, "byteOffset": at, "byteLength": size}
        if target:
            view["target"] = target
        self.g["bufferViews"].append(view)
        kind = {"f": 5126, "u": {1: 5121, 2: 5123, 4: 5125}.get(array.dtype.itemsize)}[array.dtype.kind]
        width = 1 if array.ndim == 1 else array.shape[1]
        acc = {"bufferView": len(self.g["bufferViews"]) - 1, "componentType": kind, "count": len(array),
               "type": {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}[width]}
        if bounds:
            acc["min"], acc["max"] = np.atleast_1d(array.min(0)).tolist(), np.atleast_1d(array.max(0)).tolist()
        self.g["accessors"].append(acc)
        return len(self.g["accessors"]) - 1

    def texture(self, path, kind):
        if not path:
            return None
        if (path, kind) not in self.pics:
            at, size = old.append_buffer(self.bin, png(path, kind))
            self.g["bufferViews"].append({"buffer": 0, "byteOffset": at, "byteLength": size})
            self.g["images"].append({"bufferView": len(self.g["bufferViews"]) - 1, "mimeType": "image/jpeg" if kind == "color" else "image/png", "name": os.path.splitext(os.path.basename(path))[0]})
            self.g["textures"].append({"source": len(self.g["images"]) - 1, "sampler": 0})
            self.pics[path, kind] = len(self.g["textures"]) - 1
        return self.pics[path, kind]

    def material(self, part):
        name = part["material"]
        if name not in self.mats:
            kind = layer(name)
            pbr = {"metallicFactor": 0.3, "roughnessFactor": 0.45}
            color = self.texture(part["color"], {"light": "red_green" if name.startswith("mtl_t6_") else "light", "body": "color"}.get(kind, "glass"))
            if color is not None:
                pbr["baseColorTexture"] = {"index": color}
            mat = {"name": f"{kind}__{name}", "pbrMetallicRoughness": pbr}
            if kind == "glass":
                mat["alphaMode"] = "BLEND"
            normal = self.texture(part["normal"], "normal") if kind == "body" else None
            if normal is not None:
                mat["normalTexture"] = {"index": normal}
            self.g["materials"].append(mat)
            self.mats[name] = len(self.g["materials"]) - 1
        return self.mats[name]

    def add_part(self, label, part, model, nodes):
        """Add one surface. nodes maps the model's bone index to a node of the rifle."""
        used = sorted(set(part["joints"][part["weights"] > 0].tolist()))
        lookup = np.zeros(max(used) + 1, int)
        lookup[used] = range(len(used))
        joints = np.where(part["weights"] > 0, lookup[np.minimum(part["joints"], max(used))], 0)
        binds = [np.linalg.inv(model.bones[j][4]) if model.bones else np.eye(4) for j in used]
        self.g["skins"].append({"joints": [nodes[j] for j in used],
                                "inverseBindMatrices": self.put(np.array([m.T.reshape(16) for m in binds], np.float32))})
        uv = part["uv"]
        low, high = uv.min(0), uv.max(0)
        if layer(part["material"]) == "light" and (high - low).max() > 2:
            # Black Ops scales this picture in its material. One dot in the middle of the lens.
            part = {**part, "uv": (uv - (low + high) / 2) / (high - low).max() + 0.5}
        if part["material"] in ("mtl_weapon_m68_reticle", "mtl_weapon_hamr_reticle"):
            # Modern Warfare 3 stores these two on their side: the marks for longer shots belong below the middle.
            part = {**part, "uv": np.stack([uv[:, 1], 1 - uv[:, 0]], -1)}
        if part["material"] == "mtl_weapon_hamr_reticle":  # its plate hangs a little below the middle of the tube
            part = {**part, "pos": part["pos"] + np.array([0, 0, 0.07])}
        attributes = {"POSITION": self.put(part["pos"].astype(np.float32), 34962, True), "NORMAL": self.put(part["nrm"].astype(np.float32), 34962),
                      "TEXCOORD_0": self.put(part["uv"].astype(np.float32), 34962), "JOINTS_0": self.put(joints.astype(np.uint16), 34962),
                      "WEIGHTS_0": self.put(part["weights"].astype(np.float32), 34962)}
        self.g["meshes"].append({"name": label, "primitives": [{"attributes": attributes, "material": self.material(part),
                                                              "indices": self.put(part["index"].astype(np.uint32), 34963)}]})
        self.nodes.append({"name": label, "mesh": len(self.g["meshes"]) - 1, "skin": len(self.g["skins"]) - 1})
        self.nodes[0].setdefault("children", []).append(len(self.nodes) - 1)

    def mount(self, attachment, model, tag, offset=(0, 0, 0), alias=None):
        """Fix a separate model to one of the rifle's bones. Its own bones stay movable."""
        up = self.joints[tag] if isinstance(tag, str) else tag
        made = []
        bones = model.bones or [(attachment, -1, [0, 0, 0], [0, 0, 0, 1], np.eye(4))]
        for name, parent, t, r, _ in bones:
            spot = [a + b for a, b in zip(t, offset)] if parent < 0 else list(t)
            label = f"{attachment}_{name}_{len(self.nodes)}"
            self.nodes.append({"name": label, "translation": [float(v) for v in spot], "rotation": [float(v) for v in r]})
            node = len(self.nodes) - 1
            self.nodes[made[parent] if parent >= 0 else up].setdefault("children", []).append(node)
            made.append(node)
            if parent >= 0 and name not in self.gun_bones:
                self.extra[name] = node
        for i, part in enumerate(model.parts):
            self.add_part(f"{attachment}__{i}", part, model, made)
        return {b[0]: n for b, n in zip(bones, made)}

    def fit(self, attachment, model, parts):
        """Show surfaces the game ships inside the rifle's own model."""
        nodes = [self.joints[b[0]] for b in model.bones]
        for i, part in enumerate(parts):
            self.add_part(f"{attachment}__{i}", part, model, nodes)

    def loose(self, attachment, parts, origin, spot):
        """Put surfaces on a bone of their own, with the point `origin` of the source at `spot` of the gun."""
        moved = Model()
        moved.parts = [{**p, "pos": p["pos"] - np.array(origin), "joints": np.zeros_like(p["joints"]),
                        "weights": np.tile([1.0, 0, 0, 0], (len(p["pos"]), 1))} for p in parts]
        self.mount(attachment, moved, "j_gun", spot)

    def clip(self, source, tracks, fps, binds, centered="", settled={}):
        """Add an animation once. Gun parts move relative to their bind position, hands are absolute."""
        if source in self.clips:
            return
        channels, samplers = [], []

        def key(node, path, times, values):
            times, values = np.array(times, np.float32) / fps, np.array(values, np.float32)
            if len(values) > 1 and np.abs(values - values[0]).max() < (1e-5 if path == "rotation" else 1e-3):
                times, values = times[:1], values[:1]
            keep = np.ones(len(values), bool)
            if len(values) > 2 and path != "scale":  # drop keys that sit on the line between their neighbours
                last = 0
                for i in range(1, len(values) - 1):
                    span = (times[last + 1:i + 1] - times[last]) / (times[i + 1] - times[last])
                    line = values[last] + (values[i + 1] - values[last]) * span[:, None]
                    if np.abs(line - values[last + 1:i + 1]).max() < (4e-5 if path == "rotation" else 2e-3):
                        keep[i] = False
                    else:
                        last = i
            samplers.append({"input": self.put(times[keep], bounds=True), "output": self.put(values[keep]), "interpolation": "STEP" if path == "scale" else "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": node, "path": path}})

        length = max([1] + [f for t in tracks.values() for k in t.values() for f, _ in k])
        for bone, track in tracks.items():
            if bone in ("tag_view", "tag_camera", "tag_cambone"):
                continue
            node = self.extra.get(bone, self.joints.get(bone))
            if node is None:
                continue
            if centered and bone in ("tag_clip", "tag_clip1"):
                if bone == "tag_clip" and centered.startswith("reload"):
                    for part, rest in (("t", [0.0, 0.0, 0.0]), ("q", track["q"][0][1])):
                        track[part] = [(f, v) for f, v in track[part] if f <= old.OLD_MAG_GONE_FRAME] + [(old.OLD_MAG_GONE_FRAME + 1, rest), (length, rest)]
                track["t"] = track["t"] or [(0, [0.0, 0.0, 0.0])]
                old.center_mag(centered, bone, track)
            if bone in settled:  # the shipped pose comes from the idle clip, which may throw unused launcher parts about
                place, turn = settled[bone]
                if not track["q"] and turn is not None:
                    track = {**track, "q": [(0, turn)]}
                if not track["t"] and place:
                    track = {**track, "t": [(0, [0.0, 0.0, 0.0])]}
            if track["q"]:
                key(node, "rotation", [f for f, _ in track["q"]], [v for _, v in track["q"]])
            if track["t"]:
                base = self.nodes[node]["translation"] if bone in self.extra else binds.get(bone, [0, 0, 0])
                key(node, "translation", [f for f, _ in track["t"]], [[a + b for a, b in zip(base, v)] for _, v in track["t"]])
        if centered:
            gone, seated = old.OLD_MAG_GONE_FRAME, old.NEW_MAG_SEATED_FRAME
            on, off = old.SHOWN, old.HIDDEN
            swap = centered.startswith("reload")
            key(self.joints["tag_clip"], "scale", [0, gone, seated] if swap else [0], [on, off, on] if swap else [on])
            key(self.joints["tag_clip1"], "scale", [0, 2, seated] if swap else [0], [off, on, off] if swap else [off])
            key(self.joints["tag_bullet"], "scale", [0, seated] if centered == "reload_empty" else [0], [off, on] if centered == "reload_empty" else [on])
        if channels:
            # Hold the last frame so the clip keeps the game's own length.
            samplers.append({"input": self.put(np.array([0, length / fps], np.float32), bounds=True),
                             "output": self.put(np.array([self.nodes[0].get("rotation", [0, 0, 0, 1])] * 2, np.float32)), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": 0, "path": "rotation"}})
            self.g["animations"].append({"name": source, "channels": channels, "samplers": samplers})
            self.clips[source] = length / fps

    def shipped_hide(self, tag):
        """The shipped model's own surfaces that use a tag or its children, as material + index count."""
        nodes, out = self.shipped["nodes"], []
        below = {self.joints[tag]}
        while True:
            more = {c for i in below for c in nodes[i].get("children", [])} - below
            if not more:
                break
            below |= more
        for n in nodes:
            if "skin" not in n or "mesh" not in n:
                continue
            joints = self.shipped["skins"][n["skin"]]["joints"]
            for prim in self.shipped["meshes"][n["mesh"]]["primitives"]:
                index, weight = (self.read(prim["attributes"][k]) for k in ("JOINTS_0", "WEIGHTS_0"))
                if {joints[j] for j in set(index[weight > 0].tolist())} & below:
                    out.append([self.shipped["materials"][prim["material"]]["name"], self.shipped["accessors"][prim["indices"]]["count"]])
        return out

    def read(self, i):
        a = self.shipped["accessors"][i]
        view = self.shipped["bufferViews"][a["bufferView"]]
        kind = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        size, at = np.dtype(kind).itemsize * 4, view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", size)
        raw = np.frombuffer(bytes(self.shipped_bin[at:at + stride * (a["count"] - 1) + size]), np.uint8)
        return raw[np.arange(a["count"])[:, None] * stride + np.arange(size)].copy().view(kind)

    def whole_skeleton(self):
        """The importer only makes bones of nodes that are skinned to, so skin one empty triangle to all of them."""
        joints = sorted(set(self.joints.values()) | {i for i in range(len(self.shipped["nodes"]), len(self.nodes)) if "mesh" not in self.nodes[i]})
        self.g["skins"].append({"joints": joints, "inverseBindMatrices": self.put(np.tile(np.eye(4, dtype=np.float32).reshape(16), (len(joints), 1)))})
        blank = np.zeros((3, 3), np.float32)
        ids = np.zeros((3, 4), np.uint16)
        attributes = {"POSITION": self.put(blank, 34962, True), "JOINTS_0": self.put(ids, 34962), "WEIGHTS_0": self.put(np.tile(np.array([1, 0, 0, 0], np.float32), (3, 1)), 34962)}
        self.g["meshes"].append({"name": "skeleton", "primitives": [{"attributes": attributes, "indices": self.put(np.arange(3, dtype=np.uint32), 34963)}]})
        self.nodes.append({"name": "skeleton", "mesh": len(self.g["meshes"]) - 1, "skin": len(self.g["skins"]) - 1})
        self.nodes[0].setdefault("children", []).append(len(self.nodes) - 1)

    def save(self, path):
        for clip in self.g["animations"]:
            clip["name"] = kept(clip["name"])
        self.whole_skeleton()
        for name in [k for k, v in self.g.items() if v == []]:
            del self.g[name]
        old.write_glb(path, self.g, self.bin)


def cast_tracks(name):
    top = next(n for n in cast.load(f"{GHOSTS}/xanim/{name}.cast")[0].children if n.kind == "anim")
    tracks = {}
    raw = {}
    for c in top.of("curv"):
        raw.setdefault(c.one("nn"), {})[c.one("kp")] = list(zip(c.get("kb"), c.get("kv")))
    for bone, c in raw.items():
        t = []
        if "tx" in c:
            frames = sorted({f for a in ("tx", "ty", "tz") for f, _ in c.get(a, [])})
            axes = [np.interp(frames, *zip(*c[a])) if a in c else np.zeros(len(frames)) for a in ("tx", "ty", "tz")]
            t = [(f, [float(v) for v in p]) for f, p in zip(frames, zip(*axes))]
        q = []
        for f, v in c.get("rq", []):
            q.append((f, [-a for a in v] if q and sum(a * b for a, b in zip(q[-1][1], v)) < 0 else list(v)))
        tracks[bone] = {"q": q, "t": t}
    return top.one("fr", 30.0), tracks


def clip_source(folder):
    files = {f.lower(): f for f in os.listdir(folder + "xanim")}

    def read(name):
        if name.lower() not in files:
            return None
        fps, _, tracks = old.load_xanim(f"{folder}xanim/{files[name.lower()]}")
        return float(fps), tracks
    return read


def one_hand(read):
    """Black Ops moves a pair of handguns with clips for both hands, where the left gun's bones end in 1. Our pairs are two
    whole models, so "_rh" and "_lh" give one hand's half of a clip and keep the other arm behind the eye."""
    def half(name):
        if not name.endswith(("_rh", "_lh")):
            return read(name)
        got = read(name[:-3])
        if got is None:
            return None
        left = name.endswith("_lh")
        mine, away = ("_le", "_ri") if left else ("_ri", "_le")
        out = {}
        for bone, track in got[1].items():
            if f"{away}_" in bone + "_":
                continue
            if f"{mine}_" not in bone + "_" and (bone.startswith(("tag_", "j_gun", "j_bolt", "j_press"))):
                second = bone.endswith("1")
                if bone not in ("tag_torso", "tag_ads", "tag_view", "tag_camera", "tag_cambone", "tag_gasmask") and second != left:
                    continue
                bone = bone.removesuffix("1")
            out[bone] = track
        out["j_shoulder" + away] = {"q": [(0, [0.0, 0.0, 0.0, 1.0])], "t": [(0, [-60.0, 0.0, -40.0])]}
        return got[0], out
    return half


def split(text):
    return [t for t in text.replace("\r", "").split("\n") if t]


def combo_file(folder, gun, a, b):
    for name in (f"{gun}_{a}_{b}_mp", f"{gun}_{b}_{a}_mp"):
        if os.path.exists(f"{folder}weapons/{name}"):
            return weapon(f"{folder}weapons/{name}")
    return None


def changed(info, base, table):
    return {slot: info[f].lower() for f, slot in table.items() if info.get(f) and info[f].lower() != base.get(f, "").lower()}


def numbers(info, base, fields):
    return {f: info[f] for f in fields if info.get(f, "") != "" and info.get(f) != base.get(f)}


def read_alt(path):
    info = weapon(path)
    return {"clips": {s: info[f].lower() for f, s in ALT_SLOTS.items() if info.get(f)}, "stats": {f: info[f] for f in ALT_STATS if info.get(f, "") not in ("", "0")}}


def build(key):
    game, gun, source, idle = GUNS[key]
    kit, data = Kit(key), {"game": game, "attachments": {}, "pairs": {}}
    smg = key in SMGS
    shotgun = key in SHOTGUNS
    lmg = key in LMGS
    sniper = key in SNIPERS
    pistol = key in PISTOLS
    names = PISTOLS[key] if pistol else SHOTGUNS[key] if shotgun else (SMG_NAMES if smg else LMG_NAMES if lmg else SNIPER_NAMES if sniper else NAMES)[game]
    found = data["attachments"]
    read = cast_clip if game == "ghosts" else clip_source({"bo2": BO2, "mw2": MW2, "mw3": MW3, "bo1": BO1}[game])
    if key == "peacekeeper":
        common, own = read, clip_source(PEACE)
        read = lambda name: own(name) or common(name)  # noqa: E731
    if key == "lsat":  # its files have no way down from the lower half of the hybrid sight, so play the way up backwards
        forward = read

        def read(name):
            if name != "viewmodel_lsat_rmr_bottom_ads_down":
                return forward(name)
            rate, moves = forward("viewmodel_lsat_rmr_bottom_ads_up")
            end = max(f for t in moves.values() for k in t.values() for f, _ in k)
            return rate, {bone: {k: [(end - f, v) for f, v in reversed(keys)] for k, keys in t.items()} for bone, t in moves.items()}
    if pistol and game == "bo1":
        read = one_hand(read)
    if key in BOLTS:
        own_clips = read

        def read(name):
            """The Intervention's aimed shot changes the hands for a moment, and Modern Warfare 3 has none for the two
            rifles it holds the same way. So keep each rifle's own hands and take only the push of the shot."""
            if name != "viewmodel_cheytac_fire_ads":
                return own_clips(name)
            rate, shot = clip_source(MW2)(name)
            push = [(f, [a - b for a, b in zip(v, shot["tag_weapon"]["t"][0][1])]) for f, v in shot["tag_weapon"]["t"]]
            still = own_clips(idle)[1]
            moves = {bone: {k: [(0, keys[0][1])] if keys else [] for k, keys in t.items()} for bone, t in still.items()}
            for bone in ("tag_weapon", "j_shoulder_le", "j_shoulder_ri"):
                if moves[bone]["t"]:
                    moves[bone]["t"] = [(f, [a + b for a, b in zip(moves[bone]["t"][0][1], p)]) for f, p in push]
            return rate, moves
    model = load_glb(source, (PEACE if key == "peacekeeper" else {"bo2": BO2, "mw2": MW2, "mw3": MW3, "bo1": BO1}[game]) + "images") if source else None

    if game == "bo2":
        folder = X + ("/attach_dump/bo2_dlc/" if key == "peacekeeper" else "/attach_dump/bo2/")
        general = X + "/attach_dump/bo2/attachment/"
        base = weapon(f"{folder}weapons/{gun}_mp")
        plain = weapon(f"{folder}attachmentunique/au_{gun}_none")

        def unique(name):
            path = f"{folder}attachmentunique/au_{gun}_{name}"
            return weapon(path) if os.path.exists(path) else None
        for ours, theirs in names.items():
            info, shared = unique(theirs) or {}, weapon(general + (SHOTGUN_SHARED if shotgun else SMG_SHARED if smg else LMG_SHARED if lmg else SNIPER_SHARED if sniper else {}).get(ours, theirs))
            entry = {"clips": changed(info, {**base, **{k: v for k, v in plain.items() if v}}, SLOTS), "stats": {}}
            fields = {"adsZoomFov1": "adsZoomFov", "damageRangeScale": "rangeScale", "clipSizeScale": "clipScale", "adsRecoilReductionRate": "recoilRate",
                      "adsViewKickCenterSpeedScale": "centerScale", "adsZoomInFrac": "zoomIn",
                      "fireTimeScale": "fireScale", "hipSpreadMinScale": "hipScale"}
            entry["stats"] = {ours_f: shared[f] for f, ours_f in fields.items() if shared.get(f, "0") not in ("", "0", "1")}
            if ours == "silencer":
                entry["stats"]["fireSoundPlayer"] = info.get("fireSoundPlayer", "")
            if info.get("viewModel"):
                kit.mount(ours, load_glb(f"{BO2}model_export/{info['viewModel']}_lod0.glb", BO2 + "images"), info.get("viewModelTag") or "j_gun",
                          [float(info.get("viewModelOffset" + a) or 0) for a in "XYZ"])
                entry["world"] = [info["worldModel"], info.get("worldModelTag", ""), [float(info.get("worldModelOffset" + a) or 0) for a in "XYZ"]]
            hidden = set(split(info.get("hideTags", "")))
            sights = hidden & {"tag_sights", "tag_sights_front", "tag_sights_on"}
            entry["hide"] = [["tag", t] for t in sorted(sights)]
            if sights and model.bone("tag_sights_off") >= 0:
                kit.fit(ours + "__folded", model, only(model, "tag_sights_off"))
            if sniper:
                entry["hide"] = []
                if ours == "acog":  # it takes the place of the rifle's own scope
                    entry["clips"]["rechamber_ads"] = base["adsRechamberAnim"].lower()
                    entry["hide"] = [["tag", t] for t in ("tag_scope", "tag_scope_dial", "tag_scope_knob", "j_bubble") if t in kit.joints]
                elif ours == "silencer" and key == "dsr50":
                    entry["hide"] = [["tag", "tag_muzzle"]]
                elif ours == "vzoom":
                    entry["stats"] = {"steps": [float(shared["adsZoomFov2"]), float(shared["adsZoomFov3"])]}
            if (smg or lmg) and info:  # the LSAT swaps its handguard, the Peacekeeper swaps its angled grip, the MSMC bares its rails, the PDW takes its sights off
                plainly = set(split(base["hideTags"]))
                entry["hide"] = [["tag", t] for t in sorted(hidden - plainly)]
                for tag in sorted(plainly - hidden - {"tag_fast_mag", "tag_sights_off"}):
                    kit.fit(f"{ours}__{tag}", model, only(model, tag))
            if info.get("altWeapon"):
                entry["alt"] = read_alt(f"{folder}weapons/{info['altWeapon']}")
                if ours == "hybrid":  # the scope below, the red dot on top of it
                    flip, shot = entry["alt"]["clips"], "viewmodel_lsat_rangefinder_ads_fire"
                    entry["clips"].update(ads_up="viewmodel_lsat_rmr_bottom_ads_up", ads_down="viewmodel_lsat_rmr_bottom_ads_down", ads_fire=shot,
                                          alt_out=info["altRaiseAnim"].lower())
                    entry["alt"] = {"stats": {"altRaiseTime": 0.3}, "clips": {"ads_up": flip["ads_up"], "ads_down": flip["ads_down"], "ads_fire": shot,
                                                                              "alt_in": weapon(f"{folder}weapons/{info['altWeapon']}")["altRaiseAnim"].lower()}}
                    entry["stats"]["adsZoomFov"] = shared["adsZoomFov2"]
                    hold = {"ads_fire": "viewmodel_lsat_grip_rangefinder_ads_fire", "alt_in": "viewmodel_lsat_grip_idle", "alt_out": "viewmodel_lsat_grip_idle"}
                    data["pairs"]["hybrid+grip"] = dict(hold)
                    data["pairs"]["hybrid+grip/flipped"] = dict(hold)
                elif ours == "selectfire":
                    entry["alt"]["clips"] = {"alt_in": info["altRaiseAnim"].lower(), "alt_out": info["altDropAnim"].lower()}
                elif info.get("altRaiseAnim"):
                    entry["clips"]["alt_out"] = info["altRaiseAnim"].lower()
            found[ours] = entry
        for a in ("reflex", "acog", "holo"):
            for b in ("grip", "gl"):
                both = unique(f"{names.get(a)}+{names.get(b)}")
                if both and both.get("adsFireAnim"):
                    data["pairs"][f"{a}+{b}"] = {"ads_fire": both["adsFireAnim"].lower()}
        both = unique("grip+sf") if smg else None
        if both and "_grip_" in both.get("altRaiseAnim", ""):
            data["pairs"]["grip+selectfire"] = {"alt_in": both["altRaiseAnim"].lower(), "alt_out": both["altDropAnim"].lower()}

    elif game in ("mw2", "bo1"):
        folder = MW2 if game == "mw2" else BO1
        base = weapon(f"{folder}weapons/{gun}_mp")
        hidden = set(split(base["hideTags"]))
        shown = {id(p) for p in model.parts if not touches(model, p, hidden)}
        for ours, theirs in names.items():
            path = f"{folder}weapons/{gun}_{theirs}_mp"
            info = weapon(path) if os.path.exists(path) else dict(base)
            tags = set(split(info["hideTags"]))
            entry = {"clips": changed(info, base, SLOTS), "stats": numbers(info, base, STAT_FIELDS + ("adsZoomFov3",))}
            if ours == "rapid":
                entry["stats"].update(numbers(info, base, ("fireTime", "rapidFire")))
            if ours == "tactical":
                entry["clips"]["melee"] = info["meleeAnim"].lower()
            if ours == "akimbo" and game == "bo1":  # two weapons, whose shared clips move both hands
                other = weapon(f"{folder}weapons/{gun}lh_mp")
                info = weapon(f"{folder}weapons/{gun}dw_mp")
                tags = hidden
                fields = {f: slot for f, slot in SLOTS.items() if not slot.startswith(("ads_", "crawl_"))}
                entry["clips"] = {slot: info[f].lower() + "_rh" for f, slot in fields.items() if info.get(f)}
                entry["left"] = {slot: (other.get(f + "Left") or other[f]).lower() + "_lh" for f, slot in fields.items() if other.get(f + "Left") or other.get(f)}
                entry["stats"] = {**numbers(info, base, ("reloadTime", "reloadEmptyTime", "hipSpreadStandMin", "hipSpreadMax")), "startAmmo": other["startAmmo"], "maxAmmo": other["maxAmmo"]}
            elif ours == "akimbo":
                sides = {side: {slot: info[f + side].lower() for f, slot in (SLOTS | BY_HAND if shotgun else SLOTS).items() if info.get(f + side) and not slot.startswith("ads_")} for side in "RL"}
                entry["clips"], entry["left"] = sides["R"], sides["L"]
                entry["stats"].update(numbers(info, base, ("startAmmo", "maxAmmo", "hipSpreadStandMin", "hipSpreadMax")))
            if ours == "silencer":
                entry["stats"]["fireSoundPlayer"] = info.get("fireSoundPlayer", "")
            if lmg and ours == "silencer" and game == "mw2":
                entry["stats"]["closeDamage"] = float(info["damage"]) / float(base["damage"])
            if sniper and ours == "silencer":
                entry["stats"] = {"fireSoundPlayer": info["fireSoundPlayer"], "damageScale": float(info["damage"]) / float(base["damage"])}
            if ours == "silencer" and key in BORROWED:
                lender, surface = BORROWED[key]
                other = load_glb(GUNS[lender][2], BO1 + "images")
                part = next(p for p in other.parts if p["material"] == surface)
                kit.loose(ours, [part], other.bones[other.bone("tag_flash")][4][:3, 3], model.bones[model.bone("tag_flash")][4][:3, 3])
                plainly, quietly = (weapon(f"{BO1}weapons/{GUNS[lender][1]}{end}") for end in ("_mp", "_silencer_mp"))
                entry["stats"] = numbers(quietly, plainly, STAT_FIELDS)
            if ours == "fmj":
                tags = hidden  # FMJ is ammunition. Its file only reorders the hidden sights.
            parts = [p for p in model.parts if id(p) not in shown and not touches(model, p, tags)]
            if ours == "tactical":
                parts = [p for p in model.parts if "knife" in p["material"]]
            if key in BARREL_ENDS and ours == "silencer":
                usp = load_glb(MW2 + "model_export/viewmodel_usp_lod0.glb", MW2 + "images")
                tube = [p for p in usp.parts if "suppressor" in p["material"]]
                back = [tube[0]["pos"][:, 0].min() + 0.12, *((tube[0]["pos"].min(0) + tube[0]["pos"].max(0)) / 2)[1:]]
                kit.loose(ours, tube, back, BARREL_ENDS[key])
            elif key == "rpd" and ours == "silencer":  # the shipped model left this bone at the receiver
                middle = (parts[0]["pos"].min(0) + parts[0]["pos"].max(0)) / 2
                flash, seat = model.bones[model.bone("tag_flash")][4][:3, 3], model.bones[model.bone("tag_silencer")][4][:3, 3]
                kit.loose(ours, parts, [seat[0], middle[1], middle[2]], flash)
            else:
                kit.fit(ours, model, parts)
            entry["hide"] = [i for i, p in enumerate(model.parts) if id(p) in shown and touches(model, p, tags)]
            entry["hide"] = shipped_parts(kit, model, entry["hide"])
            if info.get("altWeapon") and ours in ("gl", "shotgun", "flamer"):
                entry["alt"] = read_alt(f"{folder}weapons/{info['altWeapon']}")
                if info.get("altRaiseAnim"):
                    entry["clips"]["alt_out"] = info["altRaiseAnim"].lower()
            found[ours] = entry
        order = list(names)
        for i, a in enumerate(order):
            for b in order[i + 1:]:
                both = combo_file(folder, gun, names[a], names[b])
                if both and "akimbo" not in (a, b):  # these list their clips per hand
                    layered = {**found[a]["clips"], **found[b]["clips"], **{s: c for s, c in (found[a]["clips"] if a in SIGHTS else {}).items() if s.startswith("ads_")}}
                    real = {s: both[f].lower() for f, s in SLOTS.items() if both.get(f)}
                    plain_clips = {s: base[f].lower() for f, s in SLOTS.items() if base.get(f)}
                    diff = {s: c for s, c in real.items() if c != layered.get(s, plain_clips.get(s))}
                    if diff:
                        data["pairs"][f"{a}+{b}"] = diff

    elif game == "mw3":
        base = weapon(f"{MW3}weapons/iw5_{gun}_mp")
        overrides = [line.split() for line in split(base["animOverrides"])]
        sounds = [line.split() for line in split(base["soundOverrides"])]
        slot_names = {"idle": "idle", "fire": "fire", "reload": "reload", "reload_empty": "reload_empty", "raise": "pullout", "drop": "putaway",
                      "first_raise": "first_raise", "ads_up": "ads_up", "ads_down": "ads_down", "ads_fire": "ads_fire", "sprint_in": "sprint_in",
                      "sprint_loop": "sprint_loop", "sprint_out": "sprint_out", "reload_start": "reload_start", "reload_end": "reload_end",
                      "rechamber": "rechamber", "alt_raise": "alt_out"}
        views = {"reflex": ["viewmodel_reflex_iw5", "tag_red_dot", "viewmodel_reticle_reflex"], "acog": ["viewmodel_acog", "tag_acog_2", "viewmodel_reticle_acog"],
                 "holo": ["viewmodel_eotech", "tag_eotech", "viewmodel_reticle_eotech"], "hybrid": ["viewmodel_magnifier", "tag_magnifier", ""],
                 "thermal": ["viewmodel_thermal_scope", "tag_thermal_scope", ""], "shotgun": ["viewmodel_shotgun", "tag_shotgun", ""],
                 "gl": ["viewmodel_m320_gl", "tag_m320", ""], "silencer": ["viewmodel_silencer_01", "tag_silencer", ""],
                 "hamr": ["viewmodel_hamr_hybrid", "tag_hamr_hybrid", ""], "grip": ["viewmodel_mp5k_foregrip", "tag_foregrip", ""]}
        if shotgun:
            views["silencer"][0] = "viewmodel_silencer_03"
        if pistol:
            views["silencer"][0] = "viewmodel_silencer_02"
            slot_names = {**slot_names, "melee": "melee"}
        if sniper:
            views["silencer"][0] = "viewmodel_silencer_03"
            factory = [[kit.shipped["materials"][p["material"]]["name"], kit.shipped["accessors"][p["indices"]]["count"]]
                       for n in kit.shipped["nodes"] if "mesh" in n and "skin" not in n for p in kit.shipped["meshes"][n["mesh"]]["primitives"]]
        for ours, theirs in names.items():
            path = f"{MW3}attachment/{theirs}.json"
            info = json.load(open(path)) if os.path.exists(path) else {}
            entry = {"clips": {}, "stats": {}, "hide": []}
            alt = {}
            for part, other, slot, first, second, *_ in overrides:
                if part == theirs and other == "none" and slot in slot_names:
                    if first != "none":
                        entry["clips"][slot_names[slot]] = first.lower()
                    if second != "none":
                        alt["alt_in" if slot == "alt_raise" else slot_names[slot]] = second.lower()
                elif theirs in (part, other) and other != "none" and slot in slot_names and first != "none":
                    pair = [next((o for o, t in names.items() if t == p), "") for p in (part, other)]
                    if all(pair):
                        data["pairs"].setdefault("+".join(sorted(pair, key=list(names).index)), {})[slot_names[slot]] = first.lower()
            for part, other, slot, first, second in sounds:
                if part == theirs and other == "none" and slot == "player_fire":
                    if ours == "silencer":
                        entry["stats"]["fireSoundPlayer"] = first
                    elif second != "none":
                        alt["_sound"] = second
            if smg and ours != "hamr":
                # The files list the HAMR's recoil under the ACOG. Both halves belong to the HAMR.
                found_fire = {"entry": entry["clips"].get("ads_fire", ""), "alt": alt.pop("ads_fire", "")}
                if "hamr" in found_fire["alt"]:
                    data["_hamr"] = found_fire
                alt = {}
            elif ours == "hamr" and data.get("_hamr"):
                entry["clips"].setdefault("ads_fire", data["_hamr"]["entry"])
                alt.setdefault("ads_fire", data["_hamr"]["alt"])
            if ours == "rapid":
                entry["stats"]["fireTimersScale"] = info["fireTimersScale"]
            if ours == "tactical":
                kit.fit(ours, model, [p for p in model.parts if "knife" in p["material"]])
            if ours == "akimbo":
                sides = {side: {slot: base[f + side].lower() for f, slot in SLOTS.items() if base.get(f + side) and not slot.startswith("ads_")} for side in "RL"}
                entry["clips"], entry["left"] = sides["R"], sides["L"]
                # One more degree of spread, like every pair in Modern Warfare 2.
                entry["stats"] = {"startAmmo": 2 * int(base["startAmmo"]), "maxAmmo": 2 * int(base["maxAmmo"]),
                                  "hipSpreadStandMin": float(base["hipSpreadStandMin"]) + 1, "hipSpreadMax": float(base["hipSpreadMax"]) + 1}
                if key == "fmg9":  # fires and reloads faster as a pair
                    entry["stats"].update({f: base[f + "Akimbo"] for f in ("fireTime", "reloadTime", "reloadEmptyTime")})
            if lmg and ours == "silencer":
                entry["stats"]["closeDamage"] = info["damageScale"]
            if lmg and ours == "grip":
                entry["stats"].update({f: info[f] for f in ("viewKickScale", "viewCenterScale")})
                for sight in SIGHTS:  # the hand stays on the grip while a sight changes how the gun kicks
                    if found.get(sight, {}).get("clips", {}).get("ads_fire"):
                        data["pairs"][f"{sight}+grip"] = {"ads_fire": entry["clips"]["ads_fire"]}
            if sniper and ours == "acog" and key in BOLTS:
                entry["clips"]["ads_fire"] = "viewmodel_cheytac_fire_ads"
            if (shotgun or sniper) and ours == "silencer":
                entry["stats"]["damageScale"] = info["damageScale"]
            ads = info.get("adsSettings") or {}
            for f in ("adsZoomFov", "adsTransInTime", "adsTransOutTime"):
                if ours in SIGHTS and ads.get(f):
                    entry["stats"][f] = ads[f]
            if ours in views:
                name, tag, reticle = views[ours]
                if (smg or lmg) and info["viewModels"][0] != name:
                    print(f"  {key}: {ours} uses {info['viewModels'][0]}, not {name}")
                if smg and ours in SIGHTS and key == "pp90m1":
                    kit.fit(ours + "__rail", model, only(model, "tag_rail"))
                if tag not in kit.joints:
                    print(f"  {key}: no {tag}; has {sorted(t for t in kit.joints if t.startswith('tag_'))}")
                    tag = {"tag_m320": "tag_m203", "tag_magnifier": "tag_eotech"}.get(tag, tag)
                part_model = load_glb(f"{MW3}model_export/{name}_lod0.glb", MW3 + "images")
                made = kit.mount(ours, part_model, tag)
                if reticle:
                    picture = load_glb(f"{MW3}model_export/{reticle}_lod0.glb", MW3 + "images")
                    for i, part in enumerate(picture.parts):
                        kit.add_part(f"{ours}__reticle{i}", part, picture, [made["tag_reticle_attach"]])
                entry["world"] = ["weapon_" + name.removeprefix("viewmodel_"), tag, [0, 0, 0]]
            if ours in SIGHTS:
                entry["hide"] = factory if sniper else hide_parts(kit, model, {"tag_sight_on"})
            if alt:
                sound = alt.pop("_sound", "")
                general = info.get("altWeaponAdsSettings") or info.get("altWeapon") or {}
                entry["alt"] = {"clips": alt, "stats": {"fireSoundPlayer": sound} if sound else {}, "source": general if isinstance(general, dict) else {}}
                if info.get("ammunition"):
                    entry["alt"]["stats"].update({k: v for k, v in info["ammunition"].items() if v})
                for group in ("damage", "projectile"):
                    entry["alt"]["stats"].update({k: v for k, v in (info.get(group) or {}).items() if v})
            found[ours] = entry

    else:
        info = json.load(open(f"{GHOSTS}/weapons/iw6_honeybadger_mp.json"))
        order = ["", *info["scopes"]]
        slots = {1: "idle", 3: "fire", 16: "reload", 17: "reload_empty", 24: "pullout", 25: "first_raise", 27: "putaway", 28: "alt_out", 38: "sprint_in",
                 40: "sprint_loop", 41: "sprint_out", 48: "ads_fire", 90: "ads_up", 91: "ads_down", 31: "scope_override", 32: "scope_on", 33: "scope_off"}
        ids = {1: "acog", 2: "holo", 4: "reflex", 5: "thermal", 8: "gl", 16: "grip"}
        views = {"reflex": ("viewmodel_reddot_reflex_iw6", "tag_red_dot", "viewmodel_reticle_reflex_default"),
                 "acog": ("viewmodel_acog_iw6", "tag_acog_2", "viewmodel_reticle_acog_default"),
                 "holo": ("viewmodel_eotech_pwr_reader", "tag_eotech", "viewmodel_reticle_eotech_default"),
                 "thermal": ("viewmodel_thermal_hybrid", "tag_thermal_scope", "viewmodel_reticle_eotech_02"),
                 "grip": ("viewmodel_folding_grip", "tag_folding_grip", ""),
                 "gl": ("viewmodel_grenade_launcher_no_cover", "tag_grenade_launcher", "")}
        for ours, theirs in names.items():
            shared = json.load(open(f"{GHOSTS}/attachments/{theirs}.json"))
            entry = {"clips": {}, "stats": {}, "hide": []}
            alt = {}
            for o in info["animOverrides"]:
                slot = slots.get(o["animTreeType"])
                if not slot or ids.get(o["attachment1"]) != ours:
                    continue
                if o["attachment2"]:
                    other = ids.get(o["attachment2"])
                    if other:
                        data["pairs"].setdefault(f"{ours}+{other}", {})[slot] = o["overrideAnim"]
                    continue
                if o["overrideAnim"]:
                    entry["clips"].setdefault(slot, o["overrideAnim"])
                if o["altmodeAnim"]:
                    alt.setdefault("alt_in" if slot == "alt_out" else slot, o["altmodeAnim"])
            # ads_up appears twice for the thermal: the plain clip for one lens, the later one for the flip model
            later = [o["overrideAnim"] for o in info["animOverrides"] if ids.get(o["attachment1"]) == ours and not o["attachment2"] and o["animTreeType"] in (90, 91)]
            if ours == "thermal" and len(later) == 4:
                entry["clips"].update(ads_up=later[2], ads_down=later[3])
                # Both halves are aimed from the same place. The toggles fold the thermal half away and back.
                alt = {"alt_in": entry["clips"].pop("scope_on")}
                entry["clips"]["alt_out"] = entry["clips"].pop("scope_off")
                entry["clips"].pop("scope_override", None)
            for f in ("damageScale", "fireTimersScale", "viewKickScale", "viewCenterScale", "ammunitionScale"):
                if shared.get(f) not in (None, 0, 1.0):
                    entry["stats"][f] = shared[f]
            ads = shared.get("adsSettings") or {}
            for f in ("adsZoomFov", "adsTransInTime", "adsTransOutTime"):
                if ours in SIGHTS and ads.get(f):
                    entry["stats"][f] = ads[f]
            second = shared.get("altAdsSettings") or shared.get("adsSettingsMain") or {}
            if ours in views:
                name, tag, reticle = views[ours]
                made = kit.mount(ours, load_cast(name), tag)
                if reticle:
                    picture = load_cast(reticle)
                    for i, part in enumerate(picture.parts):
                        kit.add_part(f"{ours}__reticle{i}", part, Model(), [made["tag_reticle_attach"]])
                entry["world"] = [(shared.get("worldModels") or [""])[0], tag, [0, 0, 0]]
            if ours in SIGHTS:
                entry["hide"] = kit.shipped_hide("tag_sight_on")
            if alt:
                entry["alt"] = {"clips": alt, "stats": {**shared["damage"], **shared["projectile"], **shared["ammunition"]} if ours == "gl" else {}, "second": second}
            found[ours] = entry

    if shotgun and game != "bo2":  # long barrels, and the longer tube of the Model 1887, are Black Ops II's
        shared = X + "/attach_dump/bo2/attachment/"
        found["longbarrel"]["stats"] = {"rangeScale": weapon(shared + "extbarrel")["damageRangeScale"]}
        if key == "model1887":
            found["xmags"]["stats"] = {"clipScale": weapon(shared + "extclip_sniper")["clipSizeScale"]}

    # The shipped pose is the bind pose plus the idle clip, so the bind pose is what is left without it.
    rest = {n["name"]: n.get("translation", [0, 0, 0]) for n in reversed(kit.nodes[:len(kit.shipped["nodes"])])}
    fps, tracks = read(idle)
    binds = {}
    for bone in kit.gun_bones - {"j_gun"}:
        t = tracks.get(bone, {}).get("t")
        binds[bone] = [a - b for a, b in zip(rest[bone], t[0][1])] if t else list(rest[bone])
    if key == "an94":
        binds["tag_clip"], binds["tag_clip1"] = list(old.MAG_SEAT), binds["tag_clip1"]
    settled = {}
    for name, _, _, turn, _ in model.bones if model else []:
        if any(word in name for word in ("m203", "grenade", "gp25", "flamer", "masterkey", "pump2", "ammo2", "m320", "shotgun")) and name in kit.joints:
            idle_track = tracks.get(name, {})
            placed = bool(idle_track.get("t")) and max(map(abs, idle_track["t"][0][1])) > 0.05
            turned = bool(idle_track.get("q")) and abs(sum(a * b for a, b in zip(idle_track["q"][0][1], turn))) < 0.999
            if placed or turned:
                settled[name] = (placed, [float(v) for v in turn] if turned else None)
    if key == "p99":  # its spare magazine: thrown out of sight by the plain idle clip, tucked into the grip by the others
        spare = model.bones[model.bone("tag_clip2")]
        binds["tag_clip2"], settled["tag_clip2"] = list(spare[2]), (True, [float(v) for v in spare[3]])
    if settled:
        print(f"  {key}: reset when a clip leaves them alone: {sorted(settled)}")
    missing = set()
    data.pop("_hamr", None)
    groups = [e["clips"] for e in found.values()] + [e["left"] for e in found.values() if "left" in e] + [e["alt"]["clips"] for e in found.values() if "alt" in e] + list(data["pairs"].values())
    for clips in groups:
        for slot, name in list(clips.items()):
            got = read(name)
            if got is None:
                missing.add(name)
                del clips[slot]
                continue
            still = slot in ("ads_up", "ads_down")
            # Without its own clips the AN-94 shows both magazines, like the original export.
            kit.clip(name, got[1], got[0], binds, slot if key == "an94" and not still else "", {} if still else settled)
            if name not in kit.clips:
                del clips[slot]
    if missing:
        print(f"  {key}: not in the game files: {sorted(missing)}")
    os.makedirs(OUT, exist_ok=True)
    kit.save(f"{OUT}{key}.glb")
    data["seconds"] = {n: round(v, 4) for n, v in sorted(kit.clips.items())}
    print(f"{key}: {len(kit.g['meshes'])} parts, {len(kit.clips)} clips, {os.path.getsize(OUT + key + '.glb') / 1e6:.1f} MB")
    return data


SIGHTS = ("reflex", "acog", "holo", "elbit", "hybrid", "hamr", "thermal", "infrared", "vzoom")


def cast_clip(name):
    return cast_tracks(name) if os.path.exists(f"{GHOSTS}/xanim/{name}.cast") else None


def touches(model, part, tags):
    """The engine skips a whole surface when any bone it uses is hidden. Children of a hidden tag go with it."""
    hidden = []
    for name, parent, *_ in model.bones:
        hidden.append(name in tags or (parent >= 0 and hidden[parent]))
    used = set(part["joints"][part["weights"] > 0].tolist())
    return any(hidden[j] for j in used)


def only(model, tag):
    """The triangles that belong to one tag. Black Ops II keeps raised and folded sights in the same surfaces."""
    j, out = model.bone(tag), []
    for p in model.parts:
        faces = p["index"].reshape(-1, 3)
        faces = faces[(p["joints"][faces][..., 0] == j).all(1)]
        if len(faces):
            used, order = np.unique(faces, return_inverse=True)
            out.append({**p, **{k: p[k][used] for k in ("pos", "nrm", "uv", "joints", "weights")}, "index": order.reshape(-1)})
    return out


def shipped_parts(kit, model, indices):
    """Indices among the rifle's own surfaces that the shipped model still shows, as material + index count."""
    out = []
    for i in indices:
        p = model.parts[i]
        same = [q for q in model.parts if q["material"] == p["material"] and len(q["index"]) == len(p["index"])]
        bones = {model.bones[j][0] for j in set(p["joints"][p["weights"] > 0].tolist())}
        if len(same) > 1 and len(bones) == 1 and bones == {"tag_clip"}:
            out.append(["tag", "tag_clip"])  # the HK21's box and part of its bipod are the same size
            continue
        out.append([p["material"], len(p["index"])])
    return out


def hide_parts(kit, model, tags):
    return shipped_parts(kit, model, [i for i, p in enumerate(model.parts) if touches(model, p, tags)])


INCH = 0.0254
SOUNDS = {  # suppressed shot, launcher, underbarrel shotgun
    "bo2": ("bo2_silenced", "bo2", ""), "mw2": ("mw2_silenced", "mw2", "mw2"), "mw3": ("mw3_silenced", "mw3", "mw3"),
    "bo1": ("bo1_silenced", "bo1", "bo1"), "ghosts": ("", "ghosts", ""),
}


def settle(key, data):
    """Turn the games' own fields into the fields of our weapon table."""
    gun = json.load(open(f"{ROOT}/assets/weapons/mw2_weapons.json"))[key]
    game, out = data["game"], {}
    quiet, launcher, shotgun = SOUNDS[game]
    smg = key in SMGS
    if smg and game != "bo1":
        quiet = game + "_smg_silenced"
    lmg = key in LMGS
    if lmg and game != "bo1":
        quiet = game + "_lmg_silenced"
    sniper = key in SNIPERS
    if sniper:
        quiet = game + "_sniper_silenced"
    pistol = key in PISTOLS
    if pistol and game != "bo1":
        quiet = game + "_pistol_silenced"
    if key in ("beretta393", "fmg9"):  # the machine pistols sound like submachine guns
        quiet = game + "_smg_silenced"
    shot = key in SHOTGUNS
    if shot:
        quiet = game + "_shotgun_silenced"

    def f(v):
        return round(float(v), 4)

    for name, e in data["attachments"].items():
        s, put, item = e["stats"], {}, {"clips": e["clips"], "hide": e["hide"]}
        if "left" in e:
            item["left"] = e["left"]
        zoom = s.get("adsZoomFov3") or s.get("adsZoomFov")
        if zoom:
            put["ads_zoom_fov"] = f(zoom)
        for theirs, ours in (("adsTransInTime", "ads_in_time"), ("adsTransOutTime", "ads_out_time"), ("adsViewKickCenterSpeed", "center_speed"),
                             ("fireTime", "fire_time"), ("hipSpreadStandMin", "hip_min"), ("hipSpreadMax", "hip_max"),
                             ("reloadTime", "reload_time"), ("reloadEmptyTime", "reload_empty_time")) if pistol else (
                             ("adsTransInTime", "ads_in_time"), ("adsTransOutTime", "ads_out_time"), ("adsViewKickCenterSpeed", "center_speed"),
                             ("fireTime", "fire_time"), ("hipSpreadStandMin", "hip_min"), ("hipSpreadMax", "hip_max")):
            if s.get(theirs):
                put[ours] = f(s[theirs])
        for theirs, ours in (("maxDamageRange", "max_range_m"), ("minDamageRange", "min_range_m")):
            if s.get(theirs):
                put[ours] = f(float(s[theirs]) * INCH)
        if s.get("rangeScale"):
            put.update({k: f(gun[k] * float(s["rangeScale"])) for k in ("max_range_m", "min_range_m")})
        for scale in ("centerScale", "viewCenterScale"):
            if s.get(scale):
                put["center_speed"] = f(gun["center_speed"] * float(s[scale]))
        if s.get("clipSize"):
            put["clip_size"] = int(s["clipSize"])
        if s.get("clipScale") or s.get("ammunitionScale"):
            put["clip_size"] = int(gun["clip_size"] * float(s.get("clipScale") or s["ammunitionScale"]) + 0.001)
        if name == "xmags":
            put.setdefault("clip_size", gun["clip_size"] * 3 // 2)
        if s.get("damageScale"):
            put.update({k: f(gun[k] * s["damageScale"]) for k in ("damage", "min_damage")})
        if s.get("fireTimersScale"):
            put["fire_time"] = f(gun["fire_time"] * s["fireTimersScale"])
        if s.get("fireScale") or s.get("rapidFire"):  # BO1 leaves its figure to the engine: the same 0.75 as Double Tap
            put["fire_time"] = f(gun["fire_time"] * float(s.get("fireScale") or 0.75))
        if s.get("hipScale"):
            put.update({k: f(gun[k] * float(s["hipScale"])) for k in ("hip_min", "hip_max")})
        if name == "akimbo":  # a magazine in each hand
            put.update(akimbo=True, clip_size=gun["clip_size"] * 2, start_ammo=int(s["startAmmo"]), max_ammo=int(s["maxAmmo"]))
        kick = float(s.get("viewKickScale") or 1) * (0.95 if name == "grip" and game == "bo2" else 1)
        if kick != 1:
            put.update({k: f(gun[k] * kick) for k in ("kick_pitch_min", "kick_pitch_max", "kick_yaw_min", "kick_yaw_max")})
        if name == "burst":
            put.update(fire_type="3-Round Burst", burst_delay=0.2)
        if name == "semi":
            put["fire_type"] = "Single Shot"
        if name == "silencer":
            put.update(fire_sound="mw3_silenced_magpul" if "magpul" in s.get("fireSoundPlayer", "") and not smg else quiet, silenced=True)
            if s.get("closeDamage"):  # quiet machine guns lose the extra damage they do up close
                put["damage"] = f(max(gun["damage"] * s["closeDamage"], gun["min_damage"]))
            elif pistol:
                if game != "bo1" and key != "beretta393":  # what the USP loses. The Raffica has its own figures.
                    put.update(max_range_m=f(gun["max_range_m"] * 250 / 450), min_range_m=f(gun["min_range_m"] * 650 / 1000))
            elif game == "mw3" and not shot and not sniper:  # MW3 keeps the MW2 cut in range for rifles
                put.update(max_range_m=f((400 if smg else 500) * INCH), min_range_m=f((600 if smg else 1000) * INCH))
        if name == "thermal":  # MW2 covers the whole view, MW3 and Ghosts draw on the scope's own screen
            put.update(thermal="full" if game == "mw2" else "lens", lens_fov={"mw2": 15.0, "mw3": 30.0, "ghosts": 20.0}[game])
        if name == "infrared":
            put.update(thermal="full", lens_fov=22.0 if sniper else f(zoom), scope_reticle=f"res://assets/hud/scopes/scope_bo1_{'nsp3a' if key == 'rpk' else 'anpvs'}.png")
        if sniper and name == "thermal" and game == "mw2":  # as close as the rifle's own scope
            put.update(lens_fov=22.0, scope_reticle="res://assets/hud/scopes/scope_mw2_thermal.png")
        if sniper and (name == "acog" or put.get("thermal") == "lens"):  # looks through the sight itself, not a picture of a scope
            put["open_sight"] = True
        if name == "vzoom":  # the rifle's own scope, then the game's two other steps
            put.update(zoom_steps=[22.0, *s["steps"]], scope_reticle="res://assets/hud/scopes/scope_bo2_vzoom.png")
        if key == "ballista" and name == "silencer":  # the file takes its bonus for the stomach and arms away
            put.update(loc_torso_lower=1.0, loc_arm=1.0)
        if name == "fmj":
            put["fmj"] = True
        if name == "tactical":
            put["melee_time"] = 0.529
        item["set"] = put
        if "alt" in e:
            a, st = e["alt"], e["alt"]["stats"]
            clips, change = dict(a["clips"]), {}
            kind = {"gl": "under", "shotgun": "under", "flamer": "under", "selectfire": "fire"}.get(name, "sight")
            if kind == "under":
                inner = float(st.get("explosionInnerDamage") or st.get("damage") or 0)
                zoom = float(st.get("adsZoomFov") or st.get("adsZoomFov1") or 0)
                if zoom < 20:  # the Commando's parts hold leftovers of 1 and 10 degrees
                    zoom = {"gl": 80, "shotgun": 55}.get(name, 65)
                change = {"key": name, "intro_fire_time": 0.0, "burst_delay": 0.0, "pellets": int(st.get("shotCount") or 1), "silenced": False, "is_shotgun": name == "shotgun",
                          "fire_type": "Full Auto" if name == "flamer" else "Single Shot", "fmj": False,
                          "hip_min": f(st.get("hipSpreadStandMin") or 5), "hip_max": f(st.get("hipSpreadMax") or 6),
                          "ads_zoom_fov": f(zoom),
                          "damage": f(st.get("damage") or 30), "min_damage": f(st.get("minDamage") or st.get("damage") or 10),
                          "max_range_m": f(min(float(st.get("maxDamageRange") or 500) * INCH, 200)), "min_range_m": f(min(float(st.get("minDamageRange") or 650) * INCH, 200)),
                          "reload_time": f(st.get("reloadTime") or data["seconds"].get(clips.get("reload"), 2.6))}
                change["reload_empty_time"] = change["reload_time"]
                change.update({"loc_" + z: 1.0 for z in ("head", "neck", "torso_upper", "torso_lower", "arm", "leg")})
                if name == "gl":
                    change.update(clip_size=1, start_ammo=1, fire_time=0.5, projectile="gl", fire_sound=launcher + "_gl_fire",
                                  blast=[inner, f(st.get("explosionOuterDamage") or 25), f(float(st.get("explosionRadius") or 256) * INCH)],
                                  speed=f(float(st.get("projectileSpeed") or 2400) * INCH))
                    foley = "mw2" if launcher == "ghosts" else launcher
                    change["cues"] = [[0.16, foley + "_gl_open"], [0.5, foley + "_gl_in"], [0.8, foley + "_gl_close"]]
                    if foley != "mw2":
                        change["cues"].insert(1, [0.3, foley + "_gl_out"])
                    change.update(kick_pitch_min=60.0, kick_pitch_max=90.0, kick_yaw_min=-30.0, kick_yaw_max=30.0)
                elif name == "shotgun":
                    total = int(st.get("startAmmo") or 4)
                    change.update(clip_size=int(st["clipSize"]), start_ammo=total, fire_time=f(st.get("fireTime") or 0.33), fire_sound=shotgun + "_shotgun_fire",
                                  reload_sound=shotgun + "_shotgun_load", clip_out_sound=shotgun + ("_shotgun_pull" if shotgun == "bo1" else "_shotgun_lift"),
                                  kick_pitch_min=70.0, kick_pitch_max=110.0, kick_yaw_min=-40.0, kick_yaw_max=40.0)
                else:  # one bottle is four seconds of fire
                    change.update(clip_size=40, start_ammo=40, fire_time=0.1, flame=True, fire_sound="", kick_pitch_min=0.0, kick_pitch_max=3.0, kick_yaw_min=-3.0, kick_yaw_max=3.0,
                                  cues=[[0.2, "bo1_flamer_out"], [0.6, "bo1_flamer_in"], [0.8, "bo1_flamer_close"]], max_range_m=10.0, min_range_m=10.0)
                if "reload_start" not in clips:
                    clips["reload_empty"] = clips.get("reload", "")
            elif kind == "fire":
                change = {"fire_type": st["fireType"], "fire_time": f(st["fireTime"]), "intro_fire_time": 0.0, "burst_delay": f(float(st["fireTime"]) + float(st.get("burstFireDelay") or 0.048))}
            else:
                # The flip sights start on the magnified half.
                near, far = put["ads_zoom_fov"], 30.0 if name in ("hybrid", "hamr") else 50.0
                put["ads_zoom_fov"], change["ads_zoom_fov"] = far, near
                if name == "thermal":
                    change["thermal"] = ""
            into = clips.get("alt_in", "")
            if smg and name == "selectfire":
                st["altRaiseTime"] = 0.5
            change_time = f(st.get("altRaiseTime") or min(max(data["seconds"].get(into, 0.6), 0.35), 1.1))
            item["alt"] = {"kind": kind, "clips": clips, "set": change, "time": change_time}
        out[name] = item
    return {"game": game, "attachments": out, "pairs": data["pairs"]}


def script(value, depth=1):
    tab = "\t" * depth
    if isinstance(value, dict) and depth < 6 and value:
        return "{\n" + "".join(f"{tab}{json.dumps(k)}: {script(v, depth + 1)},\n" for k, v in value.items()) + "\t" * (depth - 1) + "}"
    return json.dumps(value)


def main():
    keys = sys.argv[1:] or list(GUNS)
    for key in keys:
        if key != "data":
            json.dump(build(key), open(f"{ROOT}/build/attachment_data.json.{key}", "w"), indent=1, default=float)
    parts = {k: f"{ROOT}/build/attachment_data.json.{k}" for k in GUNS}
    if "data" in keys or len(keys) == len(GUNS):
        table = {k: settle(k, json.load(open(p))) for k, p in parts.items()}
        with open(f"{ROOT}/sunset/attachment_data.gd", "w", encoding="utf8", newline="\n") as f:
            f.write("extends RefCounted\n# Written by tools/build_attachments.py from the games' weapon files. Do not edit by hand.\n\nconst GUNS := " + script(kept(table)) + "\n")
            f.write("\n# From the first person rifle to its world model, in inches. Measured by tools/build_attachment_art.py.\nconst WORLD := " + script(json.load(open(f"{ROOT}/build/world_offsets.json"))) + "\n")


if __name__ == "__main__":
    main()
