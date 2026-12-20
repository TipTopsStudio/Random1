extends RefCounted
# Weapons lying on the ground. Anyone who dies leaves the gun they were holding.
# Walking over one you already carry takes its ammunition; the interact key swaps it with the gun in hand.

const Parts := preload("res://sunset/attachments.gd")
const Attach := preload("res://sunset/attachment_play.gd")
const Config := preload("res://sunset/loadout.gd")
const WORLD := "res://sunset/cast/world/%s_world.glb"
const INCH := 0.0254
const LIMIT := 20
const LIFETIME := 45.0
const REACH := 1.65
const AMMO_REACH := 1.3
const FALL_TIME := 0.42
# Extra kinds of the online prop message. The server passes them on without looking inside.
const TAKEN := 90
const PLACED := 91
const Camo := preload("res://sunset/camo.gd")

var g
var items: Array[Dictionary] = []
var near := {}
var wanted := -1 # pressed while the weapon was still loading
var wanted_for := 0.0
var placed := 0
var box: PanelContainer
var key_label: Label
var name_label: Label
var picture: TextureRect
var note: Label
var note_left := 0.0


func _init(game) -> void:
	g = game


func enabled() -> bool:
	return g.game_mode not in Config.Party.MODES


# ---- Putting weapons down

# gun: key, camo, parts, mag, reserve and the rounds of a weapon under the barrel
func spawn(gun: Dictionary, pos: Vector3, id := -1) -> void:
	if not enabled():
		return
	if id < 0:
		placed += 1
		id = 20000 + placed
	for other in items:
		if other.id == id:
			return
	while items.size() >= LIMIT:
		_remove(items[0])
	var root := Node3D.new()
	root.name = "DroppedWeapon"
	g.add_child(root)
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.9, pos + Vector3.DOWN * 12.0, 1))
	var facing := Basis(Vector3.UP, fmod(id * 2.399, TAU))
	if not hit.is_empty() and hit.normal.y > 0.6:
		facing = Basis(Quaternion(Vector3.UP, hit.normal)) * facing
	root.global_transform = Transform3D(facing, hit.get("position", pos))
	var item := gun.duplicate(true)
	# Keep it in sight above the blades of the lawns.
	var lift := 0.05 if g._get_footstep_surface(root.position) in ["grass", "dirt"] else -0.006
	item.merge({"id": id, "node": root, "pivot": null, "lift": lift, "left": LIFETIME, "age": 0.0})
	items.append(item)
	_dress(item)


# The model appears once it is in memory, so a death never waits for the disk.
func _dress(item: Dictionary) -> void:
	var needed := [WORLD % item.key]
	if item.parts:
		needed.append(Parts.KIT % item.key)
	for path in needed:
		if not g.warm_models.get(path):
			g._request_model(path)
			if not g.warm_models.get(path):
				return
	var pivot := Node3D.new()
	var hand := Node3D.new() # stands in for the hand bone: inches, Z up
	hand.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * INCH), Vector3.ZERO)
	pivot.add_child(hand)
	var model: Node3D = g.warm_models[needed[0]].instantiate()
	model.rotation.x = PI * 0.5
	model.scale = Vector3.ONE / INCH
	hand.add_child(model)
	var filter: String = Config.get_weapon_def(item.key).camo_filter
	Camo.paint(model, filter, item.camo)
	if item.parts:
		var extras := Parts.fit_world(hand, item.key, item.parts, g.warm_models[needed[1]])
		if extras:
			Camo.paint(extras, filter, item.camo)
	item.node.add_child(pivot)
	item.pivot = pivot
	# Lying on its flattest side, centred over the spot, with the lowest point on the floor.
	var box := bounds(model, pivot)
	item.roll = PI * 0.5 if box.size.z <= box.size.y else 0.0 # a crossbow is wider than it is tall
	item.box = Transform3D(Basis(Vector3.RIGHT, item.roll), Vector3.ZERO) * box
	_settle(item)


static func bounds(model: Node3D, space: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var skel := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		var node: Node = mesh
		if mesh.skin and skel:
			var bone := skel.find_bone(mesh.skin.get_bind_name(0)) if mesh.skin.get_bind_name(0) else mesh.skin.get_bind_bone(0)
			at = skel.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(0)
			node = skel
		while node != space:
			if node is Node3D:
				at = node.transform * at
			node = node.get_parent()
		var part := at * mesh.get_aabb()
		out = out.merge(part) if out.has_volume() else part
	return out


# It falls from the hands and rolls onto its side.
func _settle(item: Dictionary) -> void:
	var t := clampf(item.age / FALL_TIME, 0.0, 1.0)
	var rest: AABB = item.box
	var pivot: Node3D = item.pivot
	pivot.rotation.x = item.roll * smoothstep(0.0, 1.0, t)
	pivot.position = Vector3(-rest.get_center().x, 0.0, -rest.get_center().z) * t
	pivot.position.y = lerpf(1.15, -rest.position.y + item.lift, t * t)


func _remove(item: Dictionary) -> void:
	if is_instance_valid(item.node):
		item.node.queue_free()
	items.erase(item)
	if near == item:
		near = {}


# A bot's weapon as it falls: what is left in the magazine and one more.
func from_bot(b) -> void:
	var arm: Dictionary = g._bot_arm(b)
	var size := int(g._bot_stats(b).clip_size)
	spawn({"key": b.weapon, "camo": Config.camo_at(int(arm.get("camo", 0))), "parts": arm.get("parts", []).duplicate(), "mag": clampi(b.ammo, 0, size), "reserve": size, "under": []}, b.body.position)


# Online, every machine builds the same weapon from the victim's last pose.
func from_row(i: int, row: Array, weapons: Array) -> void:
	var pose: Array = row[0]
	if pose.size() != 9 or int(pose[7]) not in range(weapons.size()):
		return
	var bits := int(pose[6])
	var gun := _online_gun(int(pose[7]) + 100 * (bits >> 26 & 31), bits >> 16 & 1023, weapons)
	var size := int(Config.get_mw2_stats(gun.key).clip_size)
	gun.mag = size
	gun.reserve = size
	spawn(gun, Vector3(pose[0], pose[1], pose[2]) * 0.01, i * 1000 + int(row[6]) % 1000)


func _online_gun(index: int, code: int, weapons: Array) -> Dictionary:
	var key: String = weapons[index % 100].key
	return {"key": key, "camo": Config.camo_at(index / 100), "parts": Attach.unpack(key, code).fitted, "under": []}


func receive(e: Array, weapons: Array) -> void:
	if int(e[3]) == TAKEN:
		for item in items:
			if item.id == int(e[2]):
				_remove(item)
				return
	elif int(e[3]) == PLACED and int(e[7]) >= 0 and int(e[7]) % 100 < weapons.size():
		var gun := _online_gun(int(e[7]), int(e[8]) & 1023, weapons)
		gun.mag = int(e[9]) & 127
		gun.reserve = int(e[9]) >> 7
		spawn(gun, Vector3(e[4], e[5], e[6]) * 0.01, int(e[2]))


func _tell(kind: int, id: int, rest := [0, 0, 0, 0, 0, 0]) -> void:
	if g.online:
		g.online.send([8, g.online.lives[g.online.me], id, kind] + rest)


# ---- Picking them up

func _free_hands() -> bool:
	return not (g.player_dead or g.killcam_active or g.prematch_active or g.pause_open or g.mantling or g.on_ladder
		or g.player_melee_active or g.ls_tablet_open or g.stance == g.Stance.DIVE or g.vm_loco == "first_raise"
		or not g.equip_active_slot.is_empty() or not g.streak_anim_key.is_empty() or not g.match_winner.is_empty())


func carried_slot(key: String) -> int:
	for idx in g.slot_defs.size():
		if g.slot_defs[idx].key == key:
			return idx
	return -1


func update(delta: float) -> void:
	var here: Vector3 = g.actor.position
	var walking: bool = not (g.player_dead or g.killcam_active or g.prematch_active) and g.match_winner.is_empty()
	var ahead: Vector3 = -g.cam.global_basis.z
	var best := INF
	near = {}
	for item: Dictionary in items.duplicate():
		item.left -= delta
		if item.left <= 0.0 or not is_instance_valid(item.node):
			_remove(item)
			continue
		if item.pivot == null:
			_dress(item)
			if item.pivot == null:
				continue
		if item.age < FALL_TIME:
			item.age += delta
			_settle(item)
			if item.age < FALL_TIME:
				continue
			g._play_sfx_3d("fly_an94_bolt_release", item.node.position, -13.0, 18.0, 3.0, 0.62, 0.7)
		if not walking:
			continue
		var offset: Vector3 = item.node.position - here
		var flat := Vector2(offset.x, offset.z).length()
		if flat > REACH or absf(offset.y) > 1.5:
			continue
		var slot := carried_slot(item.key)
		if slot >= 0:
			if flat <= AMMO_REACH:
				_take_ammo(item, slot)
			continue
		# Prefer the one being looked at when several lie together.
		var score := flat - 0.8 * ahead.dot((item.node.position - g.cam.global_position).normalized())
		if score < best:
			best = score
			near = item
	if near:
		_warm(near)
	if wanted >= 0:
		wanted_for -= delta
		if wanted_for <= 0.0 or near.get("id", -1) != wanted:
			wanted = -1
		else:
			grab()
	_show_prompt(delta)


func _take_ammo(item: Dictionary, slot: int) -> void:
	var got: int = g.attach.give(slot, int(item.mag) + int(item.reserve))
	if got <= 0:
		return # already full, or the gun on the ground is empty
	_say("+%d   %s AMMO" % [got, str(g.slot_defs[slot].name).to_upper()])
	g._play_sound("bo2_streaks_bo2_scavenger_pickup", -5.0, 1.08)
	_tell(TAKEN, item.id)
	_remove(item)
	if slot == g.active_weapon and g.ammo == 0 and not g.swapping and not g.reloading and _free_hands():
		g._start_reload()


func _warm(item: Dictionary) -> bool:
	var paths := [Config.get_weapon_def(item.key).glb]
	if item.parts:
		paths.append(Parts.KIT % item.key)
	var ready := true
	for path in paths:
		g._request_model(path)
		ready = ready and not g.pending_models.has(path)
	return ready


# The interact key. Returns false when there is nothing to pick up.
func grab() -> bool:
	if near.is_empty() or not is_instance_valid(near.node) or not _free_hands() or g.swapping or g.knife_pickup_label.visible:
		return false
	if not _warm(near):
		if wanted < 0:
			wanted_for = 2.0
		wanted = near.id
		return true
	wanted = -1
	var item := near
	if g.reloading:
		g._cancel_reload()
	var idx: int = g.active_weapon
	var held: Dictionary = g._held_gun(idx)
	g._hold_gun(idx, item)
	_tell(TAKEN, item.id)
	_remove(item)
	_put_down(held)
	return true


func _put_down(gun: Dictionary) -> void:
	placed += 1
	var pos: Vector3 = g.actor.position - g.actor.global_basis.z * 0.45
	# Never through a wall.
	var from: Vector3 = g.actor.position + Vector3.UP * 0.9
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, pos + Vector3.UP * 0.9, 1))
	if not hit.is_empty():
		pos = g.actor.position
	var id := 20000 + placed % 1000 + (int(g.online.me) * 1000 if g.online else 0)
	spawn(gun, pos, id)
	if g.online:
		var list: Array = g.online.weapons
		var index: int = list.find_custom(func(w): return w.key == gun.key)
		_tell(PLACED, id, [roundi(pos.x * 100), roundi(pos.y * 100), roundi(pos.z * 100),
			index + 100 * Config.camo_index(gun.camo), Attach.pack(gun.key, gun.parts, false, false),
			mini(int(gun.mag), 127) | mini(int(gun.reserve), 700) << 7])


# ---- On screen

func _say(text: String) -> void:
	_build_prompt()
	note.text = text
	note_left = 1.5


func _build_prompt() -> void:
	if box:
		return
	var root: Control = g.knife_pickup_label.get_parent()
	box = PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.04, 0.05, 0.62)
	back.set_content_margin_all(8)
	back.content_margin_left = 12
	back.content_margin_right = 14
	back.border_width_bottom = 2
	back.border_color = Color(1.0, 0.79, 0.3, 0.85)
	box.add_theme_stylebox_override("panel", back)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_top = -196
	box.offset_bottom = -138
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	key_label = g._make_label(row, "F", 18)
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(0.94, 0.95, 0.96)
	cap.set_corner_radius_all(4)
	cap.content_margin_left = 10
	cap.content_margin_right = 10
	key_label.add_theme_stylebox_override("normal", cap)
	key_label.add_theme_color_override("font_color", Color(0.07, 0.08, 0.1))
	key_label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	key_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label = g._make_label(row, "", 18)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture = TextureRect.new()
	picture.custom_minimum_size = Vector2(104, 40)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(picture)
	root.add_child(box)
	note = g._make_label(root, "", 17)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	note.offset_left = -240
	note.offset_right = 240
	note.offset_top = -132
	note.offset_bottom = -108
	for control: Control in [box, row, key_label, name_label, picture, note]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.hide()


func _show_prompt(delta: float) -> void:
	if box == null and near.is_empty():
		return
	_build_prompt()
	note_left = maxf(0.0, note_left - delta)
	note.visible = note_left > 0.0 and not g.killcam_active
	note.modulate.a = clampf(note_left / 0.35, 0.0, 1.0)
	box.visible = not near.is_empty() and _free_hands() and not g.swapping and not g.knife_pickup_label.visible
	if box.visible and box.get_meta("id", -1) != near.id:
		box.set_meta("id", near.id)
		key_label.text = Config.get_bind_label("interact")
		var extras: Array = near.parts.map(func(id): return Parts.label(near.key, id)) if near.parts else []
		name_label.text = "PICK UP  " + str(Config.get_weapon_def(near.key).name).to_upper() + ("\n" + " + ".join(extras) if extras else "")
		var path := "res://sunset/portraits/%s.png" % near.key
		picture.texture = load(path) if ResourceLoader.exists(path) else null
		box.reset_size()
