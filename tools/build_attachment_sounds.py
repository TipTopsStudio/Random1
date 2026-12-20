"""Collect the attachment sounds of each game into sunset/audio/attachments.

Black Ops keeps its sounds inside common_mp.ff as WMA or MS ADPCM, the others are already extracted WAV files.
"""
import io
import os
import struct
import zlib

import av
import numpy as np
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
E = ROOT + "/build/export/COD Making Tool/export models/extracted/"
BO1_FF = os.environ.get("BO1_DIR", "C:/Program Files (x86)/Steam/steamapps/common/Call of Duty Black Ops") + "/zone/Common/common_mp.ff"
OUT = ROOT + "/sunset/audio/attachments/"

BO1 = {
    "bo1_silenced": "assault/m16/plr/shot/silenced/silenced_00",
    "bo1_shotgun_silenced": "shotgun/spas/plr/shot/silenced/silenced_00",
    "bo1_sniper_silenced": "sniper/wa2000/plr/shot/silenced/silenced_00",
    "bo1_gl_fire": "gren_launcher/attachment/plr/shot/shot_00",
    "bo1_gl_open": "gren_launcher/attachment/reload/fly_grenlaunch_open", "bo1_gl_out": "gren_launcher/attachment/reload/fly_grenlaunch_gren_out",
    "bo1_gl_in": "gren_launcher/attachment/reload/fly_grenlaunch_gren_in", "bo1_gl_close": "gren_launcher/attachment/reload/fly_grenlaunch_close",
    "bo1_shotgun_fire": "shotgun/ithaca/plr/shot/shot_00", "bo1_shotgun_load": "shotgun/foley/load/load_00",
    "bo1_shotgun_pull": "shotgun/remington870/reload/fly_rem870_pull", "bo1_shotgun_push": "shotgun/remington870/reload/fly_rem870_push",
    "bo1_flamer_start": "flame/plr/start/start_00", "bo1_flamer_loop": "flame/plr/loop/front/front_00_l", "bo1_flamer_stop": "flame/plr/stop/stop_00",
    "bo1_flamer_out": "flame/foley/fly_ft_remove_bottle", "bo1_flamer_in": "flame/foley/fly_ft_replace_bottle", "bo1_flamer_close": "flame/foley/fly_ft_lock_bottle",
}
B2, M2, M3 = E + "bo2_all_sounds/sound/wpn/", E + "mw2_localized_sounds/sound/", E + "mw3_localized_sounds/sound/"
FILES = {
    "bo2_silenced": [B2 + "assault/m27/plr/shot/silenced/wpn_m27_sil_shot_plr.LN65.pc.snd.wav", B2 + "assault/decay/int/silenced/wpn_aslt_decay_silenced_int.LN65.pc.snd.wav"],
    "bo2_gl_fire": [B2 + "gren_launcher/attachment/plr/shot/shot_00.LN65.pc.snd.wav", B2 + "gren_launcher/attachment/lfe/lfe_00.LN65.pc.snd.wav"],
    "mw2_silenced": [M2 + "weapons/m4/weap_m4_silencer_slst_2b.wav"], "mw2_gl_fire": [M2 + "weapons/m203/weap_m203_sl_1b.wav"],
    "mw3_silenced": [M3 + "weapons/m4/weap_m4_silencer_slst_2b.wav"], "mw3_silenced_magpul": [M3 + "weapons/magpul/weap_magpulsilenced_slst_3d3.wav"],
    "mw3_gl_fire": [M3 + "weapons/m320/weap_m320_slst_1.wav"],
    "mw3_gl_open": [M3 + "foley/wpfoly_m320_reload_open_v1.wav"], "mw3_gl_out": [M3 + "foley/wpfoly_m320_reload_eject_v1.wav"],
    "mw3_gl_in": [M3 + "foley/wpfoly_m320_reload_load_v1.wav"], "mw3_gl_close": [M3 + "foley/wpfoly_m320_reload_close_v1.wav"],
    "mw2_gl_open": [M2 + "foley/wpfoly_m203_chamber_open_v12.wav"], "mw2_gl_in": [M2 + "foley/wpfoly_m203_load_v12.wav"], "mw2_gl_close": [M2 + "foley/wpfoly_m203_chamber_close_v12.wav"],
}
FILES["ghosts_gl_fire"] = [os.environ.get("GHOSTS_DUMP", "F:/Cracked PC Games/Call of Duty Ghosts/dump/assets/") + "loaded_sound/weapons/mk32/weap_mk32_slst_04.wav"]
FILES["bo2_smg_silenced"] = [B2 + "smg/msmc/plr/shot/silenced/wpn_msmc_sil_shot_plr.LN65.pc.snd.wav", B2 + "assault/decay/int/silenced/wpn_aslt_decay_silenced_int.LN65.pc.snd.wav"]
FILES["mw2_smg_silenced"] = [M2 + "weapons/mp5/weap_mp5_silencer_slst_2d.wav"]
FILES["mw3_smg_silenced"] = [M3 + "weapons/smgsilenced/weap_smgsilenced_slst_1.wav"]
FILES["bo2_shotgun_silenced"] = [B2 + "shotgun/saiga12/plr/shot/silenced/wpn_saiga12_sil_shot_plr.LN65.pc.snd.wav", B2 + "assault/decay/int/silenced/wpn_aslt_decay_silenced_int.LN65.pc.snd.wav"]
FILES["mw3_shotgun_silenced"] = [M3 + "weapons/shotgun/weap_shotgunsilenced_slst_17.wav"]
FILES["bo2_lmg_silenced"] = [B2 + "lmg/lsat/plr/shot/silenced/wpn_lsat_sil_shot_plr.LN65.pc.snd.wav", B2 + "assault/decay/int/silenced/wpn_aslt_decay_silenced_int.LN65.pc.snd.wav"]
FILES["mw2_lmg_silenced"] = [M2 + "weapons/m240/wpnfire_lmg_silenced_plyr.wav"]
FILES["mw3_lmg_silenced"] = [M3 + "weapons/m240/wpnfire_lmg_silenced_plyr.wav"]
FILES["bo2_sniper_silenced"] = [B2 + "sniper/ballista/plr/shot/silenced/wpn_ballista_sil_shot_plr.LN65.pc.snd.wav", B2 + "assault/decay/int/silenced/wpn_aslt_decay_silenced_int.LN65.pc.snd.wav"]
FILES["mw2_sniper_silenced"] = [M3 + "weapons/sniper/weap_snipersilenced_slst_1.wav"]  # the same shot, but Modern Warfare 2's file stops early
FILES["mw3_sniper_silenced"] = [M3 + "weapons/sniper/weap_snipersilenced_slst_1.wav"]
FILES["mw2_pistol_silenced"] = [M2 + "weapons/colt45/weap_usp45sd_slst_y1.wav"]
FILES["mw3_pistol_silenced"] = [M3 + "weapons/colt45/weap_usp45sd_slst_y1.wav"]
FILES["bo2_scope_zoom"] = [B2 + "scope/zoom/wpn_scope_zoom.LN65.pc.snd.wav"]
for p in ("open", "gren_out", "gren_in", "close"):
    FILES["bo2_gl_" + p.removeprefix("gren_")] = [f"{B2}gren_launcher/attachment/reload/fly_grenlaunch_{p}.LN65.pc.snd.wav"]
for g, m in (("mw2", M2), ("mw3", M3)):
    FILES[g + "_shotgun_fire"] = [m + "weapons/shotgun/weap_shotgunattach_slst_1.wav"]
    FILES[g + "_shotgun_load"] = [m + "foley/wpfoly_shotattach_reload_clipin1_v1.wav"]
    FILES[g + "_shotgun_lift"] = [m + "foley/wpfoly_shotattach_reload_lift_v1.wav"]
    FILES[g + "_shotgun_end"] = [m + "foley/wpfoly_shotattach_reload_end_v1.wav"]


def bo1_file(zone, name):
    """Wrap one sound of the zone in the WAV or xWMA container its codec expects."""
    label = b"sound\\wpn\\" + name.replace("/", "\\").encode() + b".wav\0"
    at = zone.index(label)
    rate, channels, _, _, _, codec, _, _, seek, _, size, _ = struct.unpack("<12I", zone[at - 48:at])
    body = at + len(label) + seek * 4
    data, table = zone[body:body + size], zone[at + len(label):body]
    if codec == 7:  # WMA v2, one seek entry per packet
        align = size // seek
        fmt = struct.pack("<HHIIHHH", 0x161, channels, rate, 20000 if channels == 2 else 6000, align, 16, 0)
        chunks, kind = b"fmt " + struct.pack("<I", len(fmt)) + fmt + b"dpds" + struct.pack("<I", len(table)) + table, b"XWMA"
    else:  # MS ADPCM, 512 samples a block
        align = 262 * channels
        pairs = [(256, 0), (512, -256), (0, 0), (192, 64), (240, 0), (460, -208), (392, -232)]
        extra = struct.pack("<HH", 512, 7) + b"".join(struct.pack("<hh", *p) for p in pairs)
        fmt = struct.pack("<HHIIHHH", 2, channels, rate, rate * align // 512, align, 4, len(extra)) + extra
        chunks, kind = b"fmt " + struct.pack("<I", len(fmt)) + fmt, b"WAVE"
    chunks += b"data" + struct.pack("<I", len(data)) + data
    return io.BytesIO(b"RIFF" + struct.pack("<I", len(chunks) + 4) + kind + chunks)


def decode(source):
    with av.open(source) as box:
        layout = "stereo" if box.streams.audio[0].channels > 1 else "mono"
        to = av.AudioResampler("s16", layout, 48000)
        parts = [f.to_ndarray() for frame in box.decode(audio=0) for f in to.resample(frame)]
    return np.concatenate(parts, 1).reshape(-1, 2 if layout == "stereo" else 1).astype(np.float32)


def save(name, sound):
    loud = np.abs(sound).max()
    live = np.flatnonzero(np.abs(sound).max(1) > 40)
    sound = sound[:live[-1] + 1] * min(1.0, 31000 / loud) if "loop" not in name else sound
    with wave.open(OUT + name + ".wav", "wb") as w:
        w.setnchannels(sound.shape[1]); w.setsampwidth(2); w.setframerate(48000)
        w.writeframes(np.clip(sound, -32768, 32767).astype("<i2").tobytes())
    print(f"{name}: {len(sound) / 48000:.2f} s, peak {loud:.0f}")


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(BO1_FF, "rb") as f:
        zone = zlib.decompressobj().decompress(f.read()[12:])
    for name, path in BO1.items():
        save(name, decode(bo1_file(zone, path)))
    for name, layers in FILES.items():
        sounds = [decode(p) for p in layers]
        width = max(s.shape[1] for s in sounds)
        mix = np.zeros((max(map(len, sounds)), width), np.float32)
        for i, s in enumerate(sounds):
            mix[:len(s)] += s * (1.0 if i == 0 else 0.5)
        save(name, mix)


if __name__ == "__main__":
    main()
