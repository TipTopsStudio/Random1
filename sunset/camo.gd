extends RefCounted
# Lays a camouflage over a weapon: models in hand, on other players, on the ground, in killcams and menus.

const Config = preload("res://sunset/loadout.gd")
const SHADER = preload("res://sunset/camo.gdshader")
const GOLD_SHADER = preload("res://sunset/mw3_gold.gdshader")
const GOLD_DETAIL := "res://assets/camo/mw3_gold/mw3_gold_spc.png"
const FOLDER := "res://assets/camo/%s/%s.png"
# Parts with a job of their own keep their look.
const NEVER := ["lens", "string", "strap", "_level", "ammo", "bullet", "shells", "tritium", "trinium"]
const SIGHTS := ["iron_sight", "ironsight", "_iron", "aimsight", "aimup", "_sights"]

static var made := {} # finished materials, shared by everything that looks the same
static var sizes := {} # mesh and surface to the inches its texture spans


static func paint(root: Node, filter: String, camo: String) -> void:
	var def: Dictionary = Config.get_camo_def(camo)
	if def.key.is_empty() or root == null:
		return
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var own := mi.mesh.surface_get_material(s)
			if own == null or not takes(own.resource_name.to_lower(), filter, def.key, mi.has_meta("attachment")):
				continue
			mi.set_surface_override_material(s, material(def, own, mi.mesh, s))


static func takes(part: String, filter: String, key: String, attachment := false) -> bool:
	if not filter in part or (attachment and not part.begins_with("body__")):
		return false # Lenses and reticles of attachments
	for word in NEVER:
		if word in part:
			return false
	if key != "gold":
		for word in SIGHTS:
			if word in part:
				return false
	return true


static func material(def: Dictionary, own: Material, mesh: Mesh, surface: int) -> ShaderMaterial:
	var fit := Vector2.ONE if def.key == "gold" else inches(mesh, surface) / float(def.tile)
	var id := [def.key, own.get_instance_id(), fit.snappedf(0.05)]
	if made.has(id) and is_instance_id_valid(id[1]):
		return made[id]
	var mat := ShaderMaterial.new()
	mat.resource_name = "camo_" + own.resource_name.to_lower()
	var base := own as BaseMaterial3D
	if def.key == "gold":
		mat.shader = GOLD_SHADER
		mat.set_shader_parameter("normal_strength", 0.72)
		mat.set_shader_parameter("gold_detail", load(GOLD_DETAIL))
		mat.set_shader_parameter("has_gold_detail", true)
	else:
		mat.shader = SHADER
		mat.set_shader_parameter("repeats", fit)
		for field in ["look", "metal", "rough", "strength", "contrast"]:
			if def.has(field):
				mat.set_shader_parameter(field, def[field])
		for part in def.get("maps", {"pattern": "pattern"}):
			mat.set_shader_parameter(part, load(FOLDER % [def.key, def.get("maps", {"pattern": "pattern"})[part]]))
	if base and base.albedo_texture:
		mat.set_shader_parameter("orig_albedo" if def.key == "gold" else "own_albedo", base.albedo_texture)
		mat.set_shader_parameter("has_orig_albedo", true)
	if base and base.normal_enabled and base.normal_texture:
		mat.set_shader_parameter("orig_normal" if def.key == "gold" else "own_normal", base.normal_texture)
		mat.set_shader_parameter("has_orig_normal" if def.key == "gold" else "has_own_normal", true)
	if made.size() >= 160: # Weapons in use hold on to theirs.
		made.clear()
	made[id] = mat
	return mat


# How many inches the whole texture would span on this surface, so that a pattern has the same size on every gun.
static func inches(mesh: Mesh, surface: int) -> Vector2:
	var id := [mesh.get_instance_id(), surface]
	if sizes.has(id):
		return sizes[id]
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	var index = arrays[Mesh.ARRAY_INDEX]
	var count: int = (index.size() if index else points.size()) / 3
	var total := 0.0
	var sum := Vector2.ZERO
	if uvs:
		for t in range(0, count, maxi(1, count / 300)):
			var i := [t * 3, t * 3 + 1, t * 3 + 2]
			if index:
				i = [index[i[0]], index[i[1]], index[i[2]]]
			var a := points[i[1]] - points[i[0]]
			var b := points[i[2]] - points[i[0]]
			var ua: Vector2 = uvs[i[1]] - uvs[i[0]]
			var ub: Vector2 = uvs[i[2]] - uvs[i[0]]
			var turn := ua.x * ub.y - ub.x * ua.y
			var area := a.cross(b).length()
			if absf(turn) < 1e-9 or area < 1e-7:
				continue
			var along := ((a * ub.y - b * ua.y) / turn).length()
			var across := ((b * ua.x - a * ub.x) / turn).length()
			if along < 0.01 or across < 0.01:
				continue
			sum += Vector2(along, across).clampf(0.0, 200.0) * area
			total += area
	sizes[id] = (sum / total if total > 0.0 else Vector2.ONE * 30.0)
	return sizes[id]
