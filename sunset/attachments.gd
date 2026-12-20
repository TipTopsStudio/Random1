extends RefCounted
# Attachments of the assault rifles, submachine guns, shotguns, light machine guns, sniper rifles and handguns: names, rules, numbers and fitting them to a first person or world model.
# The numbers, hand animations and mount points come from sunset/attachment_data.gd, written by tools/build_attachments.py.

const GUNS := preload("res://sunset/attachment_data.gd").GUNS
const WORLD := preload("res://sunset/attachment_data.gd").WORLD
const SHORT_BARRELS := {"an94": 2.1, "galil": 0.9, "mpl": 1.4, "hk21": 2.0, "rpk": 1.9, "rpd": 2.0, "as50": 6.5, "psg1": 7.0, "msr": 2.3, "barrett": 8.9} # inches their world models end before the first person ones
const KIT := "res://sunset/cast/attachments/%s.glb"
const ICON := "res://assets/hud/attachments/%s_%s.png"
const RETICLE := preload("res://sunset/reticle.gdshader")
const AkimboHand := preload("res://sunset/akimbo_hand.gd")
const THERMAL_LENS := preload("res://sunset/thermal_lens.gdshader")

# One attachment of each type fits on a weapon.
const TYPES := {
	"reflex": "optic", "acog": "optic", "holo": "optic", "elbit": "optic", "hybrid": "optic", "hamr": "optic", "thermal": "optic", "infrared": "optic", "vzoom": "optic",
	"grip": "underbarrel", "shotgun": "underbarrel", "gl": "underbarrel", "flamer": "underbarrel",
	"silencer": "muzzle", "xmags": "magazine", "fmj": "ammunition", "selectfire": "fire mode", "burst": "fire mode", "semi": "fire mode",
	"rapid": "fire mode", "longbarrel": "muzzle", "akimbo": "second gun", "tactical": "knife", "ironsights": "optic",
}
const NAMES := {
	"reflex": "Red Dot Sight", "acog": "ACOG Scope", "holo": "Holographic Sight", "elbit": "Reflex Sight", "hybrid": "Hybrid Sight", "hamr": "HAMR Scope", "thermal": "Thermal Scope", "infrared": "Infrared Scope", "vzoom": "Variable Zoom",
	"grip": "Foregrip", "shotgun": "Shotgun", "gl": "Grenade Launcher", "flamer": "Flamethrower", "silencer": "Silencer", "xmags": "Extended Mags",
	"fmj": "FMJ", "selectfire": "Select Fire", "burst": "Burst Fire", "semi": "Semi-Automatic",
	"rapid": "Rapid Fire", "longbarrel": "Long Barrel", "akimbo": "Akimbo", "tactical": "Tactical Knife", "ironsights": "Upgraded Iron Sights",
}
const GAME_NAMES := {
	"bo2": {"holo": "EOTech Sight", "silencer": "Suppressor", "acog": "ACOG Sight", "hybrid": "Hybrid Optic"},
	"bo1": {"silencer": "Suppressor", "shotgun": "Masterkey", "akimbo": "Dual Wield"},
	"ghosts": {"thermal": "Thermal Hybrid Scope"},
}
const SHELL_GUNS := ["model1887", "striker", "spas12", "r870", "ksg"]
const OPEN_REFLEX := ["pdw57", "vector", "msmc", "peacekeeper", "r870", "ksg", "lsat"] # Black Ops II calls its open sight a reflex sight
const ABOUT := {
	"reflex": "Clear red dot for close and medium range.", "acog": "Magnified scope for longer range.", "holo": "Open holographic reticle.",
	"elbit": "Illuminated reflex reticle.", "hybrid": "Magnified sight that flips aside for close range.", "hamr": "Magnified scope that flips to the red dot on top.", "thermal": "Enemies glow white through the scope.", "infrared": "Enemies glow white through the scope.", "vzoom": "Three levels of zoom. Switch while aiming.",
	"grip": "Less recoil.", "shotgun": "Shotgun under the barrel.", "gl": "Two 40 mm grenades under the barrel.", "flamer": "Flamethrower under the barrel.",
	"silencer": "Quiet shots with no muzzle flash. Shorter range.", "xmags": "More rounds in every magazine.", "fmj": "Bullets go through thicker walls and cover.",
	"selectfire": "Switch between fire modes.", "burst": "Three round bursts with a higher fire rate.", "semi": "One shot per pull with more damage.",
	"rapid": "Higher rate of fire.", "longbarrel": "More range.", "akimbo": "One in each hand. Left and right click fire them.", "tactical": "A knife in your other hand. Much faster melee.",
	"ironsights": "Bright sights that are easier to line up.",
}


# Modern Warfare 3 has no aimed pose for a thermal scope on these two. This moves the plain one, in inches, until
# the scope sits where it does on the P90.
const AIM_SHIFT := {"mp7": {"thermal": Vector3(-1.05, 0, -0.303)}, "pm9": {"thermal": Vector3(-4.0, 0, -0.65)}}


static func available(gun: String) -> Array:
	return GUNS[gun].attachments.keys() if GUNS.has(gun) else []


static func label(gun: String, id: String) -> String:
	if not GUNS.has(gun):
		return ""
	if id == "reflex" and gun in OPEN_REFLEX:
		return "Reflex Sight"
	return GAME_NAMES.get(GUNS[gun].game, {}).get(id, NAMES.get(id, ""))


static func about(gun: String, id: String) -> String:
	if id == "selectfire":
		var mode: String = GUNS[gun].attachments[id].alt["set"].fire_type
		if gun == "m8a1":
			return "Switch to fully automatic fire."
		if gun == "vector":
			return "Switch to a %s." % mode.to_lower().replace("-round", " round")
	if id == "silencer" and gun in WORLD_SCOPES:
		return "Quiet shots with no muzzle flash." + ("" if gun == "dsr50" else " Less damage.")
	if id == "xmags" and gun in SHELL_GUNS:
		return "Holds more shells."
	if id == "hybrid" and GUNS[gun].game == "bo2":
		return "Magnified scope with a red dot on top."
	if id == "thermal" and GUNS[gun].game == "ghosts":
		return "Thermal scope that flips to a clear sight."
	return ABOUT.get(id, "")


static func icon(gun: String, id: String) -> Texture2D:
	var path := ICON % [GUNS[gun].game, id]
	return load(path) if ResourceLoader.exists(path) else null


static func has_alt(gun: String, id: String) -> bool:
	return GUNS[gun].attachments[id].has("alt")


# Why two attachments cannot share a weapon. Empty when they can.
static func conflict(gun: String, a: String, b: String) -> String:
	if a == b:
		return "Already fitted"
	if "akimbo" in [a, b] and "optic" in [TYPES[a], TYPES[b]]:
		return "Akimbo has no sights"
	if "akimbo" in [a, b] and "tactical" in [a, b]:
		return "Both need your other hand"
	if TYPES[a] == TYPES[b]:
		return "Only one " + str(TYPES[a])
	# Both need the attachment key. Ghosts allows its hybrid scope above a launcher.
	if has_alt(gun, a) and has_alt(gun, b) and GUNS[gun].game != "ghosts":
		return "Does not fit with " + label(gun, b)
	return ""


# Drop whatever does not belong on this weapon, so an edited or old save can never break a class.
static func clean(gun: String, wanted, limit := 2, sorted := true) -> Array:
	var kept := []
	if wanted is Array:
		for id in wanted:
			if kept.size() < limit and id is String and id in available(gun) and kept.all(func(other): return conflict(gun, id, other).is_empty()):
				kept.append(id)
	if sorted: # the order the animation pairs are stored in
		kept.sort_custom(func(a, b): return available(gun).find(a) < available(gun).find(b))
	return kept


static func stats(base: Dictionary, gun: String, fitted: Array) -> Dictionary:
	var out := base.duplicate()
	for id in fitted:
		out.merge(GUNS[gun].attachments[id].set, true)
	# Two that change the range or the kick both count.
	if fitted.size() == 2:
		var a: Dictionary = GUNS[gun].attachments[fitted[0]].set
		var b: Dictionary = GUNS[gun].attachments[fitted[1]].set
		for field in ["max_range_m", "min_range_m"]:
			if a.has(field) and b.has(field):
				out[field] = float(a[field]) * float(b[field]) / float(base[field])
		if "rapid" in fitted and a.has("center_speed") and b.has("center_speed"):
			out.center_speed = minf(a.center_speed, b.center_speed)
		if "akimbo" in fitted and "xmags" in fitted:
			out.clip_size = int(GUNS[gun].attachments.xmags.set.clip_size) * 2
	if fitted.has("acog") and fitted.has("silencer"):
		out.center_speed = minf(GUNS[gun].attachments.acog.set.get("center_speed", base.center_speed), GUNS[gun].attachments.silencer.set.get("center_speed", base.center_speed))
	return out


# The second mode of a fitted attachment: an underbarrel weapon, the other half of a flip sight, or a fire mode.
static func alt_of(gun: String, fitted: Array, kinds: Array) -> Dictionary:
	for id in fitted:
		var alt: Dictionary = GUNS[gun].attachments[id].get("alt", {})
		if not alt.is_empty() and alt.kind in kinds:
			return alt.merged({"id": id})
	return {}


static func _clip_names(gun: String, fitted: Array, under: bool, flipped: bool) -> Dictionary:
	var parts: Dictionary = GUNS[gun].attachments
	var names := {}
	for id in fitted:
		names.merge(parts[id].clips, true)
	for id in fitted:
		if TYPES[id] == "optic":
			for clip in parts[id].clips:
				if clip.begins_with("ads_"):
					names[clip] = parts[id].clips[clip]
	if fitted.size() == 2:
		names.merge(GUNS[gun].pairs.get(fitted[0] + "+" + fitted[1], {}), true)
	if flipped:
		names.merge(alt_of(gun, fitted, ["sight"]).get("clips", {}), true)
		names.merge(GUNS[gun].pairs.get("+".join(fitted) + "/flipped", {}), true)
	for id in fitted:
		if parts[id].has("alt"):
			for clip in ["alt_in", "alt_out"]:
				if parts[id].alt.clips.has(clip) and not names.has(clip):
					names[clip] = parts[id].alt.clips[clip]
	if under:
		names.merge(alt_of(gun, fitted, ["under"]).get("clips", {}), true)
	return names


static func _same_path(path: NodePath, skeleton: String) -> NodePath:
	return NodePath(skeleton + ":" + path.get_concatenated_subnames())


# Put the attachments on a first person model. Returns the animation set of every mode.
static func fit(gun_node: Node3D, anim: AnimationPlayer, gun: String, fitted: Array) -> Dictionary:
	if fitted.is_empty() or not GUNS.has(gun) or anim == null:
		return {}
	var kit := (load(KIT % gun) as PackedScene).instantiate()
	var skel: Skeleton3D = gun_node.find_child("Skeleton3D", true, false)
	var kit_skel: Skeleton3D = kit.find_child("Skeleton3D", true, false)
	var made := {"nodes": [], "screens": [], "sets": {}, "gun": gun, "fitted": fitted}
	_add_bones(skel, kit_skel)
	for id in fitted:
		for surface in GUNS[gun].attachments[id].hide:
			_hide_surface(gun_node, surface)
	for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		if str(mesh.name).get_slice("__", 0) not in fitted:
			continue
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skel.add_child(mesh)
		mesh.skeleton = NodePath("..")
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = 3
		mesh.set_meta("attachment", true)
		dress(mesh)
		made.nodes.append(mesh)
		if (mesh.get_surface_override_material(0) as ShaderMaterial) and mesh.get_surface_override_material(0).shader == THERMAL_LENS:
			made.screens.append(mesh)
	var source: AnimationPlayer = kit.find_child("AnimationPlayer", true, false)
	var base := anim.get_animation_library("")
	var path := str(anim.get_node(anim.root_node).get_path_to(skel))
	for under in [false, true]:
		for flipped in [false, true]:
			if (under and alt_of(gun, fitted, ["under"]).is_empty()) or (flipped and alt_of(gun, fitted, ["sight"]).is_empty()):
				continue
			var library := AnimationLibrary.new()
			for clip in base.get_animation_list():
				library.add_animation(clip, base.get_animation(clip).duplicate())
			var names := _clip_names(gun, fitted, under, flipped)
			for clip in names:
				if not source.has_animation(names[clip]):
					continue
				var copy := source.get_animation(names[clip]).duplicate() as Animation
				for i in copy.get_track_count():
					copy.track_set_path(i, _same_path(copy.track_get_path(i), path))
				if library.has_animation(clip):
					library.remove_animation(clip)
				library.add_animation(clip, copy)
				if clip == "sprint_loop" and library.has_animation("sprint"):
					library.remove_animation("sprint")
					library.add_animation("sprint", copy)
			if not alt_of(gun, fitted, ["sight"]).is_empty():
				_hold_flip(library, "alt_in" if flipped else "alt_out")
			for id in fitted:
				if AIM_SHIFT.get(gun, {}).has(id):
					_shift_aim(library.get_animation("ads_up"), AIM_SHIFT[gun][id], true)
					_shift_aim(library.get_animation("ads_down"), AIM_SHIFT[gun][id], false)
			made.sets[mode_name(under, flipped)] = library
	if "akimbo" in fitted:
		made.left = _left_gun(gun_node, anim, source, gun, fitted)
		_drop_arm(skel, anim, &"j_shoulder_le")
		_drop_arm(made.left.model.find_child("Skeleton3D", true, false), made.left.hand, &"j_shoulder_ri")
	kit.free()
	anim.remove_animation_library("")
	anim.add_animation_library("", made.sets[""])
	return made


# Blend the shift in with the move itself, so the hip end stays where it was.
static func _shift_aim(clip: Animation, by: Vector3, up: bool) -> void:
	for i in clip.get_track_count():
		if clip.track_get_type(i) != Animation.TYPE_POSITION_3D or clip.track_get_path(i).get_subname(0) != &"tag_ads":
			continue
		var hip := clip.position_track_interpolate(i, 0.0 if up else clip.length)
		var aimed := clip.position_track_interpolate(i, clip.length if up else 0.0)
		for k in clip.track_get_key_count(i):
			var at: Vector3 = clip.track_get_key_value(i, k)
			clip.track_set_key_value(i, k, at + by * (hip.distance_to(at) / hip.distance_to(aimed)))


# Both models of a pair have two arms. The one without a gun could hang into view, open at the shoulder.
static func _drop_arm(skel: Skeleton3D, anim: AnimationPlayer, shoulder: StringName) -> void:
	var bone := skel.find_bone(shoulder)
	if bone < 0:
		return
	var drop := func() -> void:
		if is_instance_valid(skel):
			skel.set_bone_pose_position(bone, Vector3(-40, 0, -40))
			skel.set_bone_pose_scale(bone, Vector3.ONE * 0.0001)
	drop.call()
	anim.mixer_applied.connect(drop)


# The gun in the other hand: the same model again, with the left hand's animations.
static func _left_gun(gun_node: Node3D, main: AnimationPlayer, source: AnimationPlayer, gun: String, fitted: Array) -> AkimboHand:
	var model := (load("res://sunset/cast/%s_viewmodel.glb" % gun) as PackedScene).instantiate() as Node3D
	model.name = "LeftGun"
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	fit(model, anim, gun, fitted.filter(func(id): return id != "akimbo"))
	var path := str(anim.get_node(anim.root_node).get_path_to(model.find_child("Skeleton3D", true, false)))
	var library := AnimationLibrary.new()
	var names: Dictionary = GUNS[gun].attachments.akimbo.left
	for clip in names:
		var copy := source.get_animation(names[clip]).duplicate() as Animation
		for i in copy.get_track_count():
			copy.track_set_path(i, _same_path(copy.track_get_path(i), path))
		library.add_animation(clip, copy)
		if clip == "sprint_loop":
			library.add_animation("sprint", copy)
	anim.remove_animation_library("")
	anim.add_animation_library("", library)
	var hand := AkimboHand.new()
	hand.name = "AkimboHand"
	hand.main = main
	hand.hand = anim
	hand.model = model
	gun_node.add_child(model)
	model.add_child(hand)
	return hand


# A flipped sight stays where its own animation left it, whatever the hands do next.
static func _hold_flip(library: AnimationLibrary, from: String) -> void:
	var source := library.get_animation(from)
	var pose := {}
	for clip in ["alt_in", "alt_out"]:
		# The aim is blended by the match, so the toggle only moves the hands and the sight.
		var toggle := library.get_animation(clip)
		for i in range(toggle.get_track_count() - 1, -1, -1):
			if str(toggle.track_get_path(i).get_subname(0)) in ["tag_ads", "tag_torso", "tag_view", "tag_weapon"]:
				toggle.remove_track(i)
	for i in source.get_track_count():
		if "_j_" in str(source.track_get_path(i).get_subname(0)) and source.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			pose[source.track_get_path(i)] = source.rotation_track_interpolate(i, source.length)
	for clip in library.get_animation_list():
		if clip in ["alt_in", "alt_out"]:
			continue
		var animation := library.get_animation(clip)
		for path in pose:
			var old := animation.find_track(path, Animation.TYPE_ROTATION_3D)
			if old >= 0:
				animation.remove_track(old)
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, path)
			animation.rotation_track_insert_key(track, 0.0, pose[path])


static func mode_name(under: bool, flipped: bool) -> String:
	return ("under" if under else "") + ("flipped" if flipped else "")


static func _add_bones(skel: Skeleton3D, from: Skeleton3D) -> void:
	for i in from.get_bone_count():
		var name := from.get_bone_name(i)
		var there := skel.find_bone(name)
		if there >= 0:
			# Two models carry a spare handgun mount under the name of their own suppressor's.
			if "silence" in name and from.get_bone_parent(i) >= 0:
				var seat := from.get_bone_name(from.get_bone_parent(i))
				if skel.get_bone_name(skel.get_bone_parent(there)) != seat and skel.find_bone(seat) >= 0:
					skel.set_bone_parent(there, skel.find_bone(seat))
					skel.set_bone_rest(there, from.get_bone_rest(i))
					skel.reset_bone_pose(there)
			continue
		var bone := skel.add_bone(name)
		skel.set_bone_parent(bone, skel.find_bone(from.get_bone_name(from.get_bone_parent(i))))
		skel.set_bone_rest(bone, from.get_bone_rest(i))
		skel.reset_bone_pose(bone)


static func _hide_surface(gun_node: Node3D, surface: Array) -> void:
	for mesh: MeshInstance3D in gun_node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.has_meta("attachment"):
			continue
		if surface[0] == "tag":
			_cut(mesh, surface[1])
			continue
		var material := mesh.mesh.surface_get_material(0)
		if material and material.resource_name.get_file() == str(surface[0]).get_file() and mesh.mesh.surface_get_array_index_len(0) == int(surface[1]):
			mesh.hide()
			mesh.set_meta("hidden_by_attachment", true)


# Take one tag's triangles out of a surface. Black Ops II keeps its iron sights inside the rifle's own surfaces.
static func _cut(mesh: MeshInstance3D, tag: String) -> void:
	if mesh.skin == null:
		return
	var bind := -1
	for i in mesh.skin.get_bind_count():
		if mesh.skin.get_bind_name(i) == tag:
			bind = i
	if bind < 0:
		return
	var arrays := mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var kept := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var gone := false
		for k in per:
			gone = gone or (bones[index[i] * per + k] == bind and weights[index[i] * per + k] > 0.5)
		if not gone:
			kept.append_array([index[i], index[i + 1], index[i + 2]])
	if kept.size() == index.size():
		return
	if kept.is_empty():
		mesh.hide()
		return
	arrays[Mesh.ARRAY_INDEX] = kept
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
	var cut := ArrayMesh.new()
	cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	cut.surface_set_material(0, mesh.mesh.surface_get_material(0))
	mesh.mesh = cut


static func _uv_middle(mesh: MeshInstance3D) -> Vector2:
	var low := Vector2(INF, INF)
	var high := -low
	for at: Vector2 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
		low = low.min(at)
		high = high.max(at)
	return (low + high) / 2


# The kits mark every material with how the game draws it.
static func dress(mesh: MeshInstance3D) -> void:
	var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if source == null:
		return
	var kind := source.resource_name.get_slice("__", 0)
	if kind == "body" and "trinium_sight" in source.resource_name: # dots that glow in the dark
		var dots := StandardMaterial3D.new()
		dots.albedo_texture = source.albedo_texture
		dots.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dots.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		dots.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dots.albedo_color = Color(0.75, 2.2, 0.9)
		mesh.set_surface_override_material(0, dots)
		return
	if kind == "body":
		return
	if kind in ["screen", "lines", "mark"]:
		var lens := ShaderMaterial.new()
		lens.shader = THERMAL_LENS
		lens.set_shader_parameter("picture", source.albedo_texture)
		lens.set_shader_parameter("crosshair", kind == "screen" and "thermal_scope_screen" in source.resource_name and not "iw6" in source.resource_name) # MW3 draws one over the scope
		lens.set_shader_parameter("layer", ["screen", "lines", "mark"].find(kind))
		lens.render_priority = ["screen", "lines", "mark"].find(kind)
		mesh.set_surface_override_material(0, lens)
		return
	if kind == "light":
		var glow := ShaderMaterial.new()
		glow.shader = RETICLE
		glow.set_shader_parameter("picture", source.albedo_texture)
		glow.render_priority = 4
		if "reader_bars" in source.resource_name: # a gauge on the side, not a mark to aim with
			glow.set_shader_parameter("size", 1.0)
			glow.set_shader_parameter("middle", Vector2(0.5, 0.0))
		elif "reticle_reflex_default" in source.resource_name: # already a pinpoint in Ghosts
			glow.set_shader_parameter("size", 1.0)
		elif "red_cross_small2" in source.resource_name and _uv_middle(mesh).y < 0.0: # this plate uses the next copy of the picture
			glow.set_shader_parameter("middle", Vector2(0.5, -0.5))
		mesh.set_surface_override_material(0, glow)
		return
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = source.albedo_texture
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.roughness = 0.08
	finish.metallic = 0.1
	if "lens" in source.resource_name or "_alpha" in source.resource_name:
		finish.albedo_color.a = 0.35
	mesh.set_surface_override_material(0, finish)


# Where the weapon under the barrel ends, measured from the rifle's own muzzle tag.
static func muzzle(gun_node: Node3D, gun: String, fitted: Array) -> Variant:
	var under := alt_of(gun, fitted, ["under"])
	var skel: Skeleton3D = gun_node.find_child("Skeleton3D", true, false)
	if under.is_empty() or skel == null or skel.find_bone("tag_flash") < 0:
		return null
	var front := Vector3(-INF, 0, 0)
	var barrel := skel.get_bone_global_rest(skel.find_bone("tag_flash")).affine_inverse()
	for mesh: MeshInstance3D in skel.get_children().filter(func(n): return n is MeshInstance3D and str(n.name).begins_with(under.id + "__")):
		if mesh.skin == null or mesh.skin.get_bind_count() == 0:
			continue
		var bone := skel.find_bone(mesh.skin.get_bind_name(0))
		if bone < 0:
			continue
		var box := barrel * skel.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(0) * mesh.mesh.get_aabb()
		if box.end.x > front.x:
			front = Vector3(box.end.x, box.get_center().y, box.get_center().z)
	return front if front.x > -INF else null


# The sniper rifles' own scopes on their world models, as material and index count.
const WORLD_SCOPES := {
	"cheytac": [["mtl_weapon_scope01", 846]], "barrett": [["mtl_weapon_wa2000_scope", 1326]],
	"msr": [["mtl_weapon_remington_msr_scope", 756], ["mtl_weapon_scope_lens", 18]],
	"as50": [["mtl_weapon_as50", 288], ["mtl_weapon_as50_scope", 732], ["mtl_weapon_xm25", 42]],
	"l118a": [["mtl_weapon_m14ebr_iw5_scope", 1788]],
	"psg1": [["mtl_t5_weapon_psg1_scope", 1110], ["mtl_t5_weapon_psg1_plastic", 348]],
	"dsr50": [["mtl_t6_wpn_sniper_dsr50_scope", 1728], ["mtl_t6_wpn_sniper_dsr50_camo2", 90], ["mtl_t6_wpn_sniper_dsr50_scope_camo2", 1602]],
	"ballista": [["mtl_t6_wpn_sniper_ballista_scope_camo1", 1113], ["mtl_t6_wpn_sniper_ballista_camo3", 168], ["mtl_t6_wpn_sniper_ballista_scope_camo2", 108]],
}


# What the two Black Ops handguns' own sights and magazine look like there.
const WORLD_SWAPS := {
	"cz75": {"ironsights": ["mtl_t5_weapon_cz75", 174], "xmags": ["mtl_t5_weapon_cz75", 66]},
	"m1911": {"ironsights": ["mtl_t5_weapon_m1911_mp", 168]},
}


# Iron sights and scopes that come off for an optic also come off the gun in somebody's hands.
static func _hide_world_sights(mount: Node3D, gun: String, fitted: Array) -> void:
	if mount.get_child_count() > 0:
		for id in fitted:
			if WORLD_SWAPS.get(gun, {}).has(id):
				_hide_surface(mount.get_child(-1), WORLD_SWAPS[gun][id])
	if WORLD_SCOPES.has(gun) and mount.get_child_count() > 0:
		var model := mount.get_child(-1) as Node3D # the gun these parts are for
		for id in fitted:
			if TYPES[id] == "optic" and id != "vzoom":
				for surface in WORLD_SCOPES[gun]:
					_hide_surface(model, surface)
				if gun == "cheytac" and id == "acog":
					_hide_surface(model, ["mtl_weapon_laser_point", 744])
			elif id == "silencer" and gun == "dsr50":
				_hide_surface(model, ["tag", "tag_muzzle"])
			elif id == "silencer" and gun == "barrett":
				_hide_surface(model, ["mtl_weapon_m82_muzzle_tip", 90])
			elif id == "xmags" and gun == "psg1":
				_hide_surface(model, ["mtl_t5_weapon_psg1", 144])
	var gone := []
	for id in fitted:
		for surface in GUNS[gun].attachments[id].hide:
			if "iron_sight" in str(surface[0]):
				gone.append(str(surface[0]).get_file())
	if gun == "aug" and fitted.any(func(id): return TYPES[id] == "optic"):
		gone.append("mtl_weapon_steyr_scope") # the factory scope of its world model
	if gone.is_empty():
		return
	for mesh: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.mesh.surface_get_material(0) if mesh.mesh and mesh.mesh.get_surface_count() == 1 else null
		if material and material.resource_name.get_file() in gone:
			mesh.hide()


# The same parts on a world model. `mount` is the hand attachment, which works in the game's inches.
static func fit_world(mount: Node3D, gun: String, fitted: Array, scene: PackedScene = null, layer := 1) -> Node3D:
	if fitted.is_empty() or not GUNS.has(gun):
		return null
	var kit := (scene if scene else load(KIT % gun) as PackedScene).instantiate()
	var skel: Skeleton3D = kit.find_child("Skeleton3D", true, false)
	skel.get_parent().remove_child(skel)
	skel.owner = null
	kit.free()
	for mesh: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		var kind := str(mesh.mesh.surface_get_material(0).resource_name).get_slice("__", 0) if mesh.mesh.surface_get_material(0) else ""
		if str(mesh.name).get_slice("__", 0) not in fitted or "folded" in str(mesh.name) or str(mesh.name).begins_with("tactical") or kind not in ["body", "glass"]:
			mesh.free()
			continue
		if str(mesh.name).begins_with("infrared") and kind == "body": # modelled for the player's side only
			var both := mesh.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			both.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.set_surface_override_material(0, both)
		mesh.layers = layer
		mesh.extra_cull_margin = 3
		mesh.set_meta("attachment", true)
		dress(mesh)
	_hide_world_sights(mount, gun, fitted)
	for bone in skel.get_bone_count():
		var part := skel.get_bone_name(bone)
		if "ammo" in part or "j_grenade" in part or "m203_tip" in part:
			skel.set_bone_pose_scale(bone, Vector3.ONE * 0.0001) # spare rounds only appear while reloading
		elif "m203_slide" in part:
			skel.set_bone_pose_rotation(bone, Quaternion.IDENTITY) # closed
	if SHORT_BARRELS.has(gun) and "silencer" in fitted:
		for mesh in skel.get_children():
			if mesh is MeshInstance3D and str(mesh.name).begins_with("silencer") and mesh.skin:
				var seat := skel.find_bone(mesh.skin.get_bind_name(0))
				skel.set_bone_pose_position(seat, skel.get_bone_rest(seat).origin - Vector3(SHORT_BARRELS[gun], 0, 0))
	var at: Array = WORLD[gun]
	skel.transform = Transform3D(Basis.IDENTITY, Vector3(at[0], at[1], at[2])) * skel.get_bone_global_rest(skel.find_bone("j_gun")).affine_inverse()
	mount.add_child(skel)
	return skel
