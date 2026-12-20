"""Copy the AN-94 out of the operator body into its own world model, so it can lie on the ground."""
import json, os, struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
raw = open(f"{ROOT}/sunset/cast/fbi_player.glb", "rb").read()
size = struct.unpack("<I", raw[12:16])[0]
src, data = json.loads(raw[20:20 + size]), raw[28 + size:]
out = {"asset": {"version": "2.0"}, "scene": 0, "nodes": [], "meshes": [], "materials": [], "textures": [], "images": [],
       "accessors": [], "bufferViews": []}
blob, seen = bytearray(), {}


def view(i):
    if ("view", i) not in seen:
        v = dict(src["bufferViews"][i])
        at = v.get("byteOffset", 0)
        blob.extend(b"\0" * (-len(blob) % 4))
        start = len(blob)
        blob.extend(data[at:at + v["byteLength"]])
        v["byteOffset"] = start
        out["bufferViews"].append(v)
        seen["view", i] = len(out["bufferViews"]) - 1
    return seen["view", i]


def copy(kind, i, change):
    if (kind, i) not in seen:
        item = json.loads(json.dumps(src[kind][i]))
        change(item)
        out[kind].append(item)
        seen[kind, i] = len(out[kind]) - 1
    return seen[kind, i]


def accessor(i):
    return copy("accessors", i, lambda a: a.update(bufferView=view(a["bufferView"])))


def same_image(i):
    """The magazine carries its own copy of the gun's pictures."""
    def pixels(n):
        v = src["bufferViews"][src["images"][n]["bufferView"]]
        return data[v["byteOffset"]:v["byteOffset"] + v["byteLength"]]
    return next((n for kind, n in seen if kind == "images" and pixels(n) == pixels(i)), i)


def texture(i):
    def image(t):
        t["source"] = copy("images", same_image(t["source"]), lambda m: m.update(bufferView=view(m["bufferView"])))
    return copy("textures", i, image)


def material(i):
    def maps(m):
        for info in (m["pbrMetallicRoughness"]["baseColorTexture"], m["normalTexture"]):
            info["index"] = texture(info["index"])
    return copy("materials", i, maps)


gun, mag = [], []
for node in src["nodes"]:
    if "mesh" not in node:
        continue
    prims = [p for p in src["meshes"][node["mesh"]]["primitives"] if "an94" in src["materials"][p["material"]]["name"]]
    if not prims:
        continue
    kept = [{"attributes": {k: accessor(p["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0")},
             "indices": accessor(p["indices"]), "material": material(p["material"]), "mode": 4} for p in prims]
    if node["name"] == "world_mag":
        mag.append((node, kept))
    else:
        gun += kept
assert len(gun) == 4 and len(mag) == 1
out["meshes"] = [{"primitives": gun}, {"primitives": mag[0][1]}]
# The gun's skin turns it upright again. The magazine hangs from the weapon bone, where Z is up.
out["nodes"] = [
    {"name": "an94_world", "scale": [0.0254] * 3, "children": [1, 2]},
    {"name": "gun", "mesh": 0},
    {"name": "tag_weapon", "rotation": [-0.5 ** 0.5, 0, 0, 0.5 ** 0.5], "children": [3]},
    {"name": "mag", "mesh": 1, "rotation": mag[0][0]["rotation"], "translation": mag[0][0]["translation"]}]
out["scenes"] = [{"nodes": [0]}]
blob.extend(b"\0" * (-len(blob) % 4))
out["buffers"] = [{"byteLength": len(blob)}]
head = json.dumps(out, separators=(",", ":")).encode()
head += b" " * (-len(head) % 4)
with open(f"{ROOT}/sunset/cast/world/an94_world.glb", "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(head) + 8 + len(blob)))
    f.write(struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
print("an94_world.glb", len(blob))
