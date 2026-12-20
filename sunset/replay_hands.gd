extends RefCounted
# What a killcam shows besides guns, bodies and shots: killstreak devices, grenades and other equipment in the
# killer's hands, reloading and changing weapons, and everything that flies, lies or explodes in the world.
# Every player tells the others when their hands begin something else; the rest is written down on each computer.

const Config = preload("res://sunset/loadout.gd")

const HAND := 107 # online prop kinds, after those of streak_play.gd
const TARGET := 108
const KEEP := 9.0 # seconds
const STEP := 1.0 / 60.0
const STREAKS := ["uav", "lightning", "swarm", "moab"]
# What hands do, in the order of the online message. The guns' idle, sprint, firing and aiming are known from the pose.
const CLIPS := ["putaway", "pullout", "first_raise", "reload", "reload_empty", "reload_start", "reload_end", "rechamber",
	"rechamber_ads", "sprint_in", "sprint_out", "d2p_in", "d2p", "d2p_out", "crawl_in", "crawl_out", "crawl_forward",
	"crawl_back", "crawl_left", "crawl_right", "pullpin", "fire", "raise", "idle", "drop", "detonate"]
const GUN_CLIPS := 20 # this many of them belong to guns
const EMPTY := 1 # it has left the hand
const TABLET := 2 # the map for the Lightning Strike is open
const SHARE := 4 # the time is a share of the clip instead of seconds
const THROW := 0.78 # how long a bot throws

var g
var gear := Config.LETHAL_EQUIPMENT + Config.TACTICAL_EQUIPMENT
var last := {} # seat or bot slot -> what its hands did when we last looked
var loads := {} # bot slot -> how long its reload takes
var track: Array[Dictionary] = [] # {time, things}: where everything was
var notes: Array[Dictionary] = [] # {time, what, args}: effects
var quiet := 0 # inside an effect that is noted as a whole
var replaying := false
var acting := false # the replayed gun is in the middle of an action
var ghosts := {}
var hidden := {}
var devices := {}
var shown := {}
var markers := []
var reached := -1.0
var flash := 0.0
var beep := 0.0


func _init(game) -> void:
	g = game


# ---- What hands do now. Empty, or {item, clip, at, speed, flags}: item 0 is the gun, then equipment, then killstreaks.

func _mine() -> Dictionary:
	if g.player_dead or g.killcam_active or (g.player_melee_active and g.player_melee_phase == "knife"): return {}
	var ap: AnimationPlayer = g.view_anim
	var item := 0
	var flags := 0
	if not g.streak_anim_key.is_empty() and g.streak_anim_phase != "putaway":
		ap = g.streak_vm_anims.get(g.streak_anim_key)
		item = 1 + gear.size() + STREAKS.find(g.streak_anim_key)
		flags = TABLET if g.ls_tablet_open else 0
	elif g.equip_phase in ["hold", "throw"]:
		var def: Dictionary = Config.get_lethal_def() if g.equip_active_slot == "lethal" else Config.get_tactical_def()
		ap = g.equip_vm_anims.get(g.equip_active_slot)
		item = 1 + gear.find_custom(func(d): return d.key == def.key)
		flags = EMPTY if g.equip_released and not g.equip_is_c4_detonate else 0
	if ap == null: return {}
	var clip := CLIPS.find(String(ap.assigned_animation))
	if clip < 0 or (item == 0 and (clip >= GUN_CLIPS or not ap.is_playing())): return {}
	var length := ap.get_animation(CLIPS[clip]).length
	var at := length
	if ap.is_playing(): at = ap.current_animation_position
	elif g.equip_phase == "hold" and CLIPS[clip] != "pullpin": at = 0.0
	return {"item": item, "clip": clip, "at": at, "speed": ap.get_playing_speed() if ap.is_playing() else 0.0, "flags": flags}


func _bots(b) -> Dictionary:
	if not b.alive or b.melee_timer > 0.0: return {}
	if b.throw_timer > 0.0:
		return {"item": 1 + gear.find_custom(func(d): return d.key == b.throw_kind), "clip": CLIPS.find("fire"),
			"at": (THROW - b.throw_timer) * 0.7, "speed": 0.7, "flags": EMPTY if b.throw_released else 0}
	if b.reload_timer <= 0.0:
		loads.erase(b.slot)
		return {}
	loads[b.slot] = maxf(loads.get(b.slot, 0.0), b.reload_timer)
	var whole: float = loads[b.slot]
	var clip := "pullout" if b.draw_wait > 1.75 else "reload"
	return {"item": 0, "clip": CLIPS.find(clip), "at": 1.0 - b.reload_timer / whole, "speed": 1.0 / whole, "flags": SHARE}


# Tells the others when hands begin something.
func _tell(seat: int, now: Dictionary, delta: float) -> void:
	var was: Dictionary = last.get(seat, {})
	last[seat] = now
	if was.is_empty() and now.is_empty(): return
	var same: bool = not was.is_empty() and not now.is_empty() and was.item == now.item and was.clip == now.clip and was.flags == now.flags and absf(was.speed - now.speed) < 0.01
	if same and absf(was.at + was.speed * delta - now.at) < 0.06: return
	if same and CLIPS[now.clip] in ["idle", "d2p"] : return # it goes round
	var text := [8, g.online.lives[g.online.me], seat, HAND]
	text.append_array([now.item, now.clip, roundi(now.at * 1000), roundi(now.speed * 1000), now.flags, 0] if now else [0, -1, 0, 0, 0, 0])
	g.online.send(text)


# A place chosen on the tablet.
func target(at: Vector3) -> void:
	if g.online: g.online.send([8, g.online.lives[g.online.me], g.online.me, TARGET, g.ls_targets.size(), roundi(at.x * 100), roundi(at.z * 100), 0, 0, 0])


func receive(from: int, e: Array) -> void:
	var seat := int(e[2])
	if seat == g.online.me or seat not in range(g.online.names.size()): return
	if seat != from and not (from == g.online.driver and g.online.ai.has(seat)): return
	var b = g.online.peer(seat)
	if int(e[3]) == TARGET:
		if int(e[4]) <= 1: b.marks = []
		b.marks = b.marks.slice(0, 2) + [Vector2(e[5], e[6]) * 0.01]
		return
	var item := int(e[4])
	var clip := int(e[5])
	if clip not in range(CLIPS.size()) or item not in range(1 + gear.size() + STREAKS.size()):
		b.hand = {}
		return
	if item > gear.size() and b.hand.get("item", 0) != item: b.marks = []
	if item in range(1, 1 + gear.size()): g._request_model(gear[item - 1].vm_glb)
	b.hand = {"item": item, "clip": clip, "at": e[6] * 0.001, "speed": clampf(e[7] * 0.001, 0.0, 10.0), "flags": int(e[8]), "since": g.record_time}


# For the recording of this moment.
func of(b) -> Dictionary:
	if g.online == null or g.online.is_bot_slot(b.slot) and g.online.is_bot_host(): return _bots(b)
	if not b.alive: b.hand = {}
	if b.hand.is_empty(): return {}
	var now: Dictionary = b.hand.duplicate()
	now.at += now.speed * (g.record_time - now.since)
	now.marks = b.marks
	return now


# ---- The world

func _things() -> Array:
	var found := []
	for group in [g.projectiles, g.embedded_bolts, g.active_equipment, g.attach.rounds, g.grenades, g.gear.mines.values(),
			g.streaks.jets, g.streaks.bombs, g.perks.uavs.values(), g.perks.pals.values()]:
		for item in group: found.append(item.node)
	for flock in g.streaks.swarms.values():
		for drone in flock.drones: found.append(drone.node)
	if g.online:
		for prop in g.online.props.values(): found.append(prop.node)
	if g.uav_node: found.append(g.uav_node)
	return found.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())


# How to build it again when the thing itself is long gone.
func _recipe(node: Node, place: Transform3D, parts: Array) -> Array:
	for child in node.get_children():
		if not child is Node3D: continue
		var at: Transform3D = place * child.transform
		if not child.scene_file_path.is_empty(): parts.append([child.scene_file_path, at])
		elif child is MeshInstance3D: parts.append([child.mesh, at, child.material_override])
		elif child is OmniLight3D: parts.append([child.light_color, at, child.light_energy, child.omni_range])
		elif not child is CollisionObject3D: _recipe(child, at, parts)
	return parts


func record(delta: float) -> void:
	if g.online and not g.prematch_active:
		_tell(g.online.me, _mine(), delta)
		if g.online.is_bot_host():
			for b in g.bots:
				if g.online.is_bot_slot(b.slot): _tell(g.online.peers[b.slot], _bots(b), delta)
	var now: float = g.record_time
	if track and now - track[-1].time < STEP: return
	var before: Dictionary = track[-1].things if track else {}
	var things := {}
	for node in _things():
		var id: int = node.get_instance_id()
		if not node.visible and not hidden.has(id): continue
		things[id] = [node.global_transform, before[id][1] if before.has(id) else _recipe(node, Transform3D.IDENTITY, [])]
	track.append({"time": now, "things": things})
	while track[0].time < now - KEEP: track.pop_front()
	while notes and notes[0].time < now - KEEP: notes.pop_front()


# True when the effect must not be seen now, because a replay is on the screen.
func note(what: String, args: Array) -> bool:
	if replaying: return false
	if quiet == 0: notes.append({"time": g.record_time, "what": what, "args": args})
	return watching() and quiet == 0


func watching() -> bool:
	return g.killcam_active or not g.finale.is_empty()


# ---- Playing it back

func begin(from: float) -> void:
	reached = from
	flash = 0.0
	shown = {}


func show_world(at: float, delta: float, things: Array[Dictionary], effects: Array[Dictionary]) -> void:
	for node in _things():
		if node.visible:
			hidden[node.get_instance_id()] = node
			node.hide()
	var i := things.size() - 1
	while i > 0 and things[i].time > at: i -= 1
	var now := {}
	if i >= 0 and absf(things[i].time - at) < 0.5: now = things[i].things
	var next: Dictionary = things[i + 1].things if i >= 0 and i + 1 < things.size() else {}
	var part := clampf((at - things[i].time) / maxf(0.0001, things[i + 1].time - things[i].time), 0.0, 1.0) if next else 0.0
	for id in ghosts:
		if not now.has(id): ghosts[id].hide()
	var made := 0
	for id in now:
		if not ghosts.has(id):
			if made >= 2: continue # a whole swarm at once would hold up the picture
			made += 1
			ghosts[id] = _build(now[id][1])
		var place: Transform3D = now[id][0]
		if next.has(id): place = place.interpolate_with(next[id][0], part)
		ghosts[id].global_transform = place
		ghosts[id].show()
	for effect in effects:
		if effect.time <= reached or effect.time > at: continue
		replaying = true
		_effect(effect.what, effect.args)
		replaying = false
	reached = maxf(reached, at)
	flash = maxf(0.0, flash - delta)
	if g.flash_overlay and g.finale.is_empty(): g.flash_overlay.color = Color(1.0, 0.99, 0.96, clampf(flash / 1.5, 0.0, 1.0))


func _effect(what: String, args: Array) -> void:
	match what:
		"blast":
			g._blast_visual(args[0], args[1])
			match args[1]:
				"rpg7": g._play_sfx_3d("mw3_rpg7_impact", args[0], 0, 95, 18)
				"crossbow": g._play_sfx_3d("bo1_crossbow_blast", args[0], 0, 65, 13)
				_: g._play_destruction("mw3_equip_explode", args[0], -4.0, 60.0, 7.0)
		"streak": g._streak_blast(args[0], args[1])
		"emp": g._spawn_emp_blast(args[0])
		"moab":
			flash = 2.4
			g._moab_cue("bo2_streaks_moab_detonation", -4.0)
		"sprite":
			g.callv("_spawn_fx_sprite", args[0])
			var puff: Dictionary = g.fx_particles.back()
			for trait_name in ["burst", "fixed_tile", "cloud"]:
				if args[1].has(trait_name): puff[trait_name] = true
			if puff.has("fixed_tile"): puff.node.frame = args[1].get("tile", 0)


func _build(parts: Array) -> Node3D:
	var root := Node3D.new()
	for part in parts:
		var node: Node3D
		if part[0] is String: node = load(part[0]).instantiate()
		elif part[0] is Mesh:
			node = MeshInstance3D.new()
			node.mesh = part[0]
			node.material_override = part[2]
		elif part[0] is Color:
			node = OmniLight3D.new()
			node.light_color = part[0]
			node.light_energy = part[2]
			node.omni_range = part[3]
		else: continue
		root.add_child(node)
		node.transform = part[1]
	g.add_child(root)
	return root


# The hands of the killer. False when they only hold the gun.
func show_hands(pose: Dictionary, delta: float) -> bool:
	var hand: Dictionary = pose.get("hand", {})
	var item: int = hand.get("item", 0)
	acting = false
	for other in devices:
		if other != item: devices[other].node.hide()
	_show_tablet(hand)
	if hand.is_empty():
		shown = {}
		return false
	var name: String = CLIPS[hand.clip]
	var ap: AnimationPlayer = g.kc_vm_anim
	if item > 0:
		var device := _device(item)
		if device.is_empty(): return false
		g.kc_vm.hide()
		device.node.show()
		if item <= gear.size(): g._show_held(device.node, hand.flags & EMPTY == 0)
		ap = device.anim
	if ap == null or not ap.has_animation(name): return item > 0
	var length := ap.get_animation(name).length
	var at: float = hand.at * (length if hand.flags & SHARE else 1.0)
	at = fmod(at, length) if name in ["idle", "d2p"] else minf(at, length - 0.001)
	var fresh: bool = shown.get("item", -1) != item or shown.get("clip", -1) != hand.clip or shown.at > at + 0.05
	shown = {"item": item, "clip": hand.clip, "at": at}
	if fresh:
		ap.play(name, 0.0)
		if at < 0.4: _sound(item, name)
		beep = 0.45
	ap.seek(at, true)
	if item == 0:
		acting = true
		if g.kc_fit.has("left") and g.kc_fit.left.hand.has_animation(name):
			if fresh: g.kc_fit.left.hand.play(name, 0.0)
			g.kc_fit.left.hand.seek(at, true)
	elif item == gear.size() + STREAKS.size() and name == "raise":
		beep -= delta
		if beep <= 0.0 and at < length - 0.35:
			beep = 0.24
			g._play_sound("bo2_streaks_moab_keypad", -10.0, randf_range(0.96, 1.08))
	return true


func _device(item: int) -> Dictionary:
	if not devices.has(item):
		if item > gear.size():
			var key: String = STREAKS[item - gear.size() - 1]
			g._ensure_streak_vm(key)
			if not g.streak_vm_nodes.has(key): return {}
			devices[item] = {"node": g.streak_vm_nodes[key], "anim": g.streak_vm_anims.get(key)}
		else:
			var made: Node3D = g._make_equip_vm(gear[item - 1])
			if made == null: return {}
			devices[item] = {"node": made, "anim": made.find_child("AnimationPlayer", true, false)}
		if devices[item].anim: devices[item].anim.speed_scale = 1.0
	return devices[item]


func _sound(item: int, name: String) -> void:
	if item > gear.size():
		if name == "raise": g._play_sound("bo2_streaks_moab_keypad" if item == gear.size() + STREAKS.size() else "bo2_streaks_tablet_beep", -6.0, 1.05)
	elif item > 0:
		var key: String = gear[item - 1].key
		if name == "pullpin": g._play_sound("mw3_equip_pin_pull", -5.5)
		elif name == "detonate": g._play_sound("mw3_equip_c4_click", -3.0)
		elif name == "fire": g._play_sound("mw3_equip_claymore_plant" if key == "claymore" else ("mw3_equip_device_plant" if key in ["betty", "scrambler", "radar", "trophy"] else "mw3_equip_throw_whoosh"), -5.0)
	elif name in ["reload", "reload_empty"]: g._play_sound(str(g.kc_stats.get("reload_sound", "")), -3.5)
	elif name in ["reload_start", "reload_end"]: g._play_sound(str(g.kc_stats.get("clip_out_sound", "")), -3.5)
	elif name in ["pullout", "first_raise"]: g._play_sound("wpn_an94_pickup_plr_00", -7.0)


# The map on the tablet with the places chosen so far.
func _show_tablet(hand: Dictionary) -> void:
	var open: bool = hand.get("flags", 0) & TABLET != 0
	if g.ls_tablet_panel == null: return
	g.ls_tablet_panel.visible = open
	var marks: Array = hand.get("marks", []) if open else []
	if marks.size() == markers.size(): return
	for label in markers: label.queue_free()
	markers = []
	for at: Vector2 in marks:
		markers.append(g._tablet_marker(markers.size() + 1, Vector2((at.y - g.MINIMAP_MIN_Z) / g.MINIMAP_WORLD_SIZE, (g.MINIMAP_MAX_X - at.x) / g.MINIMAP_WORLD_SIZE) * g.ls_tablet_map.size))
	g.ls_tablet_hint.text = "%d / 3 TARGETS" % marks.size()


func put_away() -> void:
	acting = false
	shown = {}
	_show_tablet({})
	for item in devices: devices[item].node.hide()


# Back to the match.
func end() -> void:
	put_away()
	for id in hidden:
		if is_instance_valid(hidden[id]): hidden[id].show()
	hidden = {}
	for id in ghosts:
		ghosts[id].hide()
		ghosts[id].queue_free()
	ghosts = {}
	if g.flash_overlay: g.flash_overlay.color.a = 0.0
