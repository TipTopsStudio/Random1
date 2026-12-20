extends RefCounted
# Attachments during a match: what each slot carries, which half of it is in use,
# the weapons under the barrel, and the thermal view. sunset/walk.gd owns the shooting itself.

const Parts := preload("res://sunset/attachments.gd")
const Config := preload("res://sunset/loadout.gd")
const THERMAL_VIEW := preload("res://sunset/thermal_view.gdshader")
const THERMAL_BODY := preload("res://sunset/thermal_body.gdshader")
const HEAT_LAYER := 20 # only the thermal camera draws it
const GUN_LAYER := 3 # the player's own rifle, which the thermal camera skips
const FLAME_REACH := 10.0
const LAUNCH_GRAVITY := 20.3 # 800 inches per second squared
const ARMING_DISTANCE := 4.5
const UNDER_NAMES := {"gl": "GRENADE LAUNCHER", "shotgun": "SHOTGUN", "flamer": "FLAMETHROWER"}
const FLAME_SMOKE := "res://assets/fx/bo1/flame_smoke.png"
const FLAME_BASE := "res://assets/fx/bo1/flame_base.png"

var g
var slots: Array[Dictionary] = [{}, {}]
var rounds: Array[Dictionary] = []
var blasting := false # a launcher grenade is dealing damage right now, for the kill feed
var flame_audio := AudioStreamPlayer.new()
var flame_left := 0.0
var flame_reach := FLAME_REACH
var flame_due := 0.0
var aim_from := {}
var aim_blend := 1.0


func _init(game) -> void:
	g = game
	flame_audio.volume_db = -5.0
	g.add_child(flame_audio)


# ---- What is fitted

func chosen(idx: int) -> Array:
	if not Config.Party.classes(g.game_mode):
		return []
	var held: Dictionary = g._carry(idx)
	return Parts.clean(Config.get_weapon_def(held.name).key, held.parts, held.limit)


func mount(idx: int, model: Node3D, anim: AnimationPlayer) -> void:
	var gun: String = g.slot_defs[idx].key
	var list := chosen(idx)
	var slot := {"gun": gun, "fitted": list, "under": false, "flipped": false, "fire": false, "stowed": [0, 0],
		"sets": {}, "screens": [], "caches": {}, "anim": anim, "model": model, "tip": null, "in_left": -1}
	slots[idx] = slot
	if list.is_empty():
		return
	slot.merge(Parts.fit(model, anim, gun, list), true)
	slot.tip = Parts.muzzle(model, gun, list)
	for mode in slot.sets:
		_use(slot, mode)
		g._prepare_clips(model, anim)
	_use(slot, "")
	if slot.has("left"):
		g._prepare_clips(slot.left.model, slot.left.hand)
		slot.left.on_pump = g._pump_sound.bind(idx)
	if str(_rifle_stats(idx).get("thermal", "")) != "":
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = 1 << (GUN_LAYER - 1)
	refill(idx)


func _use(slot: Dictionary, mode: String) -> void:
	var anim: AnimationPlayer = slot.anim
	if slot.sets.is_empty() or anim.get_animation_library("") == slot.sets[mode]:
		return
	anim.stop(true)
	anim.remove_animation_library("")
	anim.add_animation_library("", slot.sets[mode])


func mode_of(idx: int) -> String:
	return Parts.mode_name(slots[idx].get("under", false), slots[idx].get("flipped", false))


func alt(idx: int, kinds: Array) -> Dictionary:
	var slot := slots[idx]
	return Parts.alt_of(slot.gun, slot.fitted, kinds) if slot.get("fitted", []) else {}


func _rifle_stats(idx: int) -> Dictionary:
	var slot := slots[idx]
	var base := Config.get_mw2_stats(str(g.slot_defs[idx].key))
	if slot.get("fitted", []).is_empty():
		return base
	var out := Parts.stats(base, slot.gun, slot.fitted)
	if slot.flipped:
		out.merge(alt(idx, ["sight"])["set"], true)
	if slot.fire:
		out.merge(alt(idx, ["fire"])["set"], true)
	return out


func stats(idx: int) -> Dictionary:
	var out := _rifle_stats(idx)
	if is_under(idx):
		out.erase("thermal")
		out.merge(alt(idx, ["under"])["set"], true)
	return out


func fitted(idx: int) -> Array:
	return slots[idx].get("fitted", [])


func is_under(idx: int) -> bool:
	return slots[idx].get("under", false)


# Underbarrel weapons without their own sights are pointed from the hip.
func aims_from_hip(idx: int) -> bool:
	return is_under(idx) and alt(idx, ["under"]).clips.has("ads_up")


func refill(idx: int) -> void:
	var under := alt(idx, ["under"])
	if under:
		slots[idx].stowed = [int(under["set"].clip_size), int(under["set"].start_ammo)]


# A new life starts with the rifle itself and full ammunition.
func reset() -> void:
	stop_flame()
	for idx in slots.size():
		if slots[idx].get("fitted", []):
			slots[idx].under = false
			slots[idx].flipped = false
			slots[idx].fire = false
			slots[idx].in_left = -1
			slots[idx].zoom = 0
			_apply(idx)
			refill(idx)


func _apply(idx: int) -> void:
	var slot := slots[idx]
	var mode := mode_of(idx)
	var playing: String = slot.anim.current_animation
	var at: float = slot.anim.current_animation_position if playing else 0.0
	_use(slot, mode)
	g.slot_stats[idx] = stats(idx)
	if not slot.caches.has(mode):
		slot.caches[mode] = g._ads_cache(slot.model, slot.anim)
	g._rest_ads_bones(idx)
	g.ads_anim_cache[idx] = slot.caches[mode]
	if playing and slot.anim.has_animation(playing):
		slot.anim.play(playing, 0.0)
		slot.anim.seek(minf(at, slot.anim.get_animation(playing).length), true)
	if idx < g.muzzle_fx_roots.size() and is_instance_valid(g.muzzle_fx_roots[idx]):
		g.muzzle_fx_roots[idx].position = slot.tip if slot.under and slot.tip != null else Vector3.ZERO


# ---- Akimbo: a gun in each hand. The match counts their rounds together, and the slot remembers how many sit in the left one.

var waits := [0.0, 0.0] # until the right and the left gun can fire again
var loose := [true, true] # the trigger came up since its last shot

func paired(idx: int) -> bool:
	return slots[idx].has("left")


func in_left(idx: int) -> int:
	var total: int = g.ammo if idx == g.active_weapon else g.weapon_ammo[idx]
	var each: int = int(g.slot_stats[idx].clip_size) / 2
	var slot := slots[idx]
	if slot.in_left < 0:
		slot.in_left = total / 2
	slot.in_left = clampi(slot.in_left, maxi(0, total - each), mini(each, total))
	return slot.in_left


func in_hand(idx: int, left: bool) -> int:
	return in_left(idx) if left else int(g.ammo if idx == g.active_weapon else g.weapon_ammo[idx]) - in_left(idx)


# Both triggers, left mouse button for the left gun. Full automatic guns keep going while held, the others need a new pull.
func pair_triggers(left: bool, right: bool) -> void:
	var idx: int = g.active_weapon
	for side in [[true, left, right], [false, right, left]]:
		var hand := int(side[0])
		if not side[1]:
			loose[hand] = true
			continue
		if bursts[hand] > 0:
			continue
		if not loose[hand] and not g._slot_is_full_auto(idx):
			continue
		if g.reloading and g.reload_segmented and in_hand(idx, side[0]) > 0:
			g.reload_interrupt = true # stop after this shell
		if g.reloading or g.shot_timer > 0.0 or waits[hand] > 0.0:
			continue
		if in_hand(idx, side[0]) <= 0:
			# Reload once the other gun is done too.
			if g.reserve > 0 and (not side[2] or in_hand(idx, not side[0]) <= 0):
				if g.vm_fire_timer <= 0.1:
					g._start_reload()
			elif g.ammo > 0:
				waits[hand] = 0.28
				g._play_sound("wpn_an94_dryfire_plr", -6.0)
			else:
				_pull(side[0])
			continue
		_pull(side[0])


func _pull(left: bool) -> void:
	var idx: int = g.active_weapon
	var anim: AnimationPlayer = slots[idx].left.hand if left else slots[idx].anim
	g._fire(false, left)
	loose[int(left)] = false
	waits[int(left)] = g.shot_timer
	_keep_burst(left)
	if anim.has_animation("rechamber") and in_hand(idx, left) > 0:
		waits[int(left)] = maxf(g.shot_timer, anim.get_animation("fire").length + anim.get_animation("rechamber").length * 0.92)
	g.shot_timer = 0.0


# Each gun of a pair finishes its own burst.
var bursts := [0, 0]
var burst_waits := [0.0, 0.0]

func _keep_burst(left: bool) -> void:
	bursts[int(left)] = g.burst_pending
	burst_waits[int(left)] = float(g.slot_stats[g.active_weapon].get("fire_time", 0.064))
	g.burst_pending = 0


func pair_bursts(delta: float) -> void:
	if bursts == [0, 0]:
		return
	var idx: int = g.active_weapon
	if not paired(idx) or g.reloading or g.swapping or g.player_dead or g.killcam_active or not g.equip_active_slot.is_empty():
		bursts = [0, 0]
		return
	for hand in 2:
		if bursts[hand] == 0:
			continue
		burst_waits[hand] -= delta
		if burst_waits[hand] > 0.0:
			continue
		if in_hand(idx, hand == 1) <= 0:
			bursts[hand] = 0
			continue
		g.burst_pending = bursts[hand] - 1
		g.shot_timer = 0.0
		g._fire(true, hand == 1)
		waits[hand] = g.shot_timer
		g.shot_timer = 0.0
		_keep_burst(hand == 1)


func cool_down(delta: float) -> void:
	for side in 2:
		waits[side] = maxf(0.0, waits[side] - delta)


# One shell into each gun that has room.
func load_shells(idx: int) -> void:
	var each: int = int(g.slot_stats[idx].clip_size) / 2
	for left in [false, true]:
		var room := in_hand(idx, left) < each
		if room and g.reserve > 0:
			g.ammo += 1
			g.reserve -= 1
			if left:
				slots[idx].in_left += 1


# The emptier gun takes what the reserve still has.
func split_reload(idx: int, right_before: int) -> void:
	var slot := slots[idx]
	var each: int = int(g.slot_stats[idx].clip_size) / 2
	slot.in_left = clampi(g.ammo / 2, maxi(slot.in_left, g.ammo - each), mini(each, g.ammo - right_before))


# ---- Switching between the halves

func toggle() -> void:
	var idx: int = g.active_weapon
	var slot := slots[idx]
	if slot.get("fitted", []).is_empty() or g.swapping or g.player_dead or g.killcam_active or g.mantling or g.on_ladder \
			or g.stance == g.Stance.DIVE or g.vm_loco == "first_raise" or not g.equip_active_slot.is_empty() \
			or g.player_melee_active or not g.streak_anim_key.is_empty():
		return
	var under := alt(idx, ["under"])
	var sight := alt(idx, ["sight"])
	var fire := alt(idx, ["fire"])
	if g.ads_held and g.slot_stats[idx].has("zoom_steps"):
		slot.zoom = (int(slot.get("zoom", 0)) + 1) % g.slot_stats[idx].zoom_steps.size()
		g._play_sound("bo2_scope_zoom", -8.0)
	elif sight and not slot.under and (under.is_empty() or g.ads_held):
		if not g.reloading:
			_flip(idx, sight)
	elif under:
		g._cancel_reload()
		_swap_under(idx)
		_begin(under, slot.under)
	elif fire:
		g._cancel_reload()
		slot.fire = not slot.fire
		_apply(idx)
		_begin(fire, slot.fire)


func _begin(part: Dictionary, entering: bool) -> void:
	g.burst_pending = 0
	g.burst_count = 0
	g.sprinting = false
	g.trigger_released = false
	g.swapping = true
	g.swap_phase = "alt"
	g.swap_timer = float(part.time)
	g.swap_phase_dur = g.swap_timer
	g.vm_loco = "alt"
	g._play_vm_timed("alt_in" if entering else "alt_out", g.swap_timer, 0.05)
	g.view_anim.seek(0.0, true)
	g._play_sound("fly_an94_bolt_back", -14.0, 1.35)


func _flip(idx: int, part: Dictionary) -> void:
	var slot := slots[idx]
	# Remember where the eye was, so the aim glides to the other half.
	aim_from = g._ads_pose(idx) if g.ads_alpha > 0.5 else {}
	aim_blend = 0.0 if aim_from else 1.0
	slot.flipped = not slot.flipped
	_apply(idx)
	g.shot_timer = maxf(g.shot_timer, float(part.time) * 0.6)
	g.vm_loco = "alt"
	g._play_vm_timed("alt_in" if slot.flipped else "alt_out", float(part.time), 0.05)
	g._play_sound("fly_an94_bolt_back", -15.0, 1.4)


func _swap_under(idx: int) -> void:
	var slot := slots[idx]
	stop_flame()
	var held := [g.ammo, g.reserve]
	slot.under = not slot.under
	g.ammo = slot.stowed[0]
	g.reserve = slot.stowed[1]
	slot.stowed = held
	g.weapon_ammo[idx] = g.ammo
	g.weapon_reserve[idx] = g.reserve
	_apply(idx)


# Called while the rifle is off screen, so it comes back out as a rifle.
func put_away(idx: int) -> void:
	stop_flame()
	if is_under(idx):
		_swap_under(idx)


# Scavenger packs refill the rifle even while the launcher is in use.
func resupply(idx: int) -> bool:
	if not is_under(idx):
		return false
	var st := _rifle_stats(idx)
	var size := int(st.clip_size)
	slots[idx].stowed[1] = mini(int(st.get("max_ammo", size * 4)), int(slots[idx].stowed[1]) + size)
	return true


# Ammunition from the same weapon on the ground. Returns how many rounds fit.
func give(idx: int, count: int) -> int:
	var st := _rifle_stats(idx)
	var most := maxi(int(st.get("max_ammo", int(st.clip_size) * 4)), int(st.start_ammo))
	var live: bool = idx == g.active_weapon and not is_under(idx)
	var have: int = int(slots[idx].stowed[1]) if is_under(idx) else (int(g.reserve) if live else int(g.weapon_reserve[idx]))
	var got := clampi(most - have, 0, count)
	if is_under(idx):
		slots[idx].stowed[1] = have + got
	else:
		g.weapon_reserve[idx] = have + got
		if live:
			g.reserve = have + got
	return got


func blend_aim(idx: int, delta: float) -> void:
	if aim_blend >= 1.0:
		return
	aim_blend = minf(1.0, aim_blend + delta / 0.3)
	var data: Dictionary = g.ads_anim_cache[idx]
	if data.is_empty():
		return
	var skel: Skeleton3D = data.skel
	var t := smoothstep(0.0, 1.0, aim_blend)
	for bone in aim_from:
		skel.set_bone_pose_position(bone, (aim_from[bone][0] as Vector3).lerp(skel.get_bone_pose_position(bone), t))
		skel.set_bone_pose_rotation(bone, (aim_from[bone][1] as Quaternion).slerp(skel.get_bone_pose_rotation(bone), t))


func title(idx: int) -> String:
	if is_under(idx):
		return UNDER_NAMES[alt(idx, ["under"])["set"].key]
	var name: String = str(g.slot_defs[idx].name).to_upper()
	if alt(idx, ["fire"]):
		name += "   /   " + str({"Full Auto": "AUTO", "Single Shot": "SEMI"}.get(str(g.slot_stats[idx].fire_type), "BURST"))
	return name


func hint(idx: int) -> String:
	var slot := slots[idx]
	var under := alt(idx, ["under"])
	var sight := alt(idx, ["sight"])
	var text := ""
	if g.slot_stats[idx].has("zoom_steps"):
		if g.ads_held:
			text = "ZOOM  %d / %d" % [int(slot.get("zoom", 0)) + 1, g.slot_stats[idx].zoom_steps.size()]
	elif sight and not slot.under and (under.is_empty() or g.ads_held):
		text = "SWITCH SIGHT"
	elif under:
		text = "RIFLE" if slot.under else UNDER_NAMES[under["set"].key]
	elif alt(idx, ["fire"]):
		text = "FIRE MODE"
	return "[%s] %s" % [Config.get_bind_label("attachment"), text] if text else ""


# ---- Sent with every pose, so other players and replays see the same rifle

static func pack(gun: String, list: Array, under: bool, flipped: bool) -> int:
	var ids := Parts.available(gun)
	var packed := 0
	for i in mini(2, list.size()):
		packed |= (ids.find(list[i]) + 1) << (i * 4)
	return packed | int(under) << 8 | int(flipped) << 9


# The relay drops messages with any number above 100000, so on the wire this shares a field with the eye height.
const WIRE_EYE := 200

static func to_wire(eye: int, packed: int) -> int:
	return clampi(eye, 0, WIRE_EYE - 1) + WIRE_EYE * ((packed & 15) + 11 * (packed >> 4 & 15) + 121 * (packed >> 8 & 3))


# In the same way the camouflage shares the field of the pitch, which stays within two radians.
const CAMO_STEP := 4000


# Move the attachments and the camouflage of a received pose to the upper bits of its state field.
static func from_wire(pose: Array) -> void:
	# How far somebody aims down the sights, in hundredths, comes with the stance.
	var aim := int(pose[5]) >> 2 & 127
	pose[5] = int(pose[5]) & 3
	_unpack_wire(pose)
	pose[6] = int(pose[6]) | aim << 31


static func _unpack_wire(pose: Array) -> void:
	var camo := clampi(roundi(float(pose[4]) / CAMO_STEP), 0, 24)
	if camo:
		pose[4] -= camo * CAMO_STEP
		pose[6] = (int(pose[6]) & 0x3ffffff) | camo << 26
	var sent := int(pose[8])
	if sent < WIRE_EYE or sent >= WIRE_EYE * 484:
		return
	var rest := sent / WIRE_EYE
	pose[8] = sent % WIRE_EYE
	pose[6] = (int(pose[6]) & ~0x3ff0000) | ((rest % 11) | (rest / 11 % 11) << 4 | (rest / 121) << 8) << 16


static func unpack(gun: String, packed: int) -> Dictionary:
	var ids := Parts.available(gun)
	var wanted := []
	for i in 2:
		var id := ((packed >> (i * 4)) & 15) - 1
		if id >= 0 and id < ids.size():
			wanted.append(ids[id])
	var list := Parts.clean(gun, wanted)
	return {"fitted": list, "under": (packed & 256) != 0 and not Parts.alt_of(gun, list, ["under"]).is_empty(),
		"flipped": (packed & 512) != 0 and not Parts.alt_of(gun, list, ["sight"]).is_empty()}


func code(idx: int) -> int:
	var slot := slots[idx]
	return pack(slot.gun, slot.fitted, slot.under, slot.flipped) if slot.get("fitted", []) else 0


# The numbers another player's rifle is firing with.
static func seen_stats(gun: String, packed: int) -> Dictionary:
	var seen := unpack(gun, packed)
	var base := Config.get_mw2_stats(gun)
	if seen.fitted.is_empty():
		return base
	var out := Parts.stats(base, gun, seen.fitted)
	if seen.flipped:
		out.merge(Parts.alt_of(gun, seen.fitted, ["sight"])["set"], true)
	if seen.under:
		out.erase("thermal")
		out.merge(Parts.alt_of(gun, seen.fitted, ["under"])["set"], true)
	return out


# ---- Grenade launcher

static func make_round() -> Node3D:
	var node := Node3D.new()
	var nose := CapsuleMesh.new()
	nose.radius = 0.020
	nose.height = 0.072
	var case := CylinderMesh.new()
	case.top_radius = 0.0205
	case.bottom_radius = 0.0205
	case.height = 0.022
	for part in [[nose, Color("5d6a3c"), 0.0], [case, Color("b99a4a"), 0.024]]:
		var finish := StandardMaterial3D.new()
		finish.albedo_color = part[1]
		finish.roughness = 0.5
		finish.metallic = 0.3
		part[0].material = finish
		var mesh := MeshInstance3D.new()
		mesh.mesh = part[0]
		mesh.rotation.x = PI * 0.5
		mesh.position.z = part[2]
		node.add_child(mesh)
	return node


func launch(st: Dictionary) -> void:
	var view: Basis = g.cam.global_basis
	var loose: float = deg_to_rad(float(st.hip_min) * 0.35) * (1.0 - g.ads_alpha)
	var dir := (-view.z + view.x * randf_range(-loose, loose) + view.y * randf_range(-loose, loose)).normalized()
	var node := make_round()
	g.add_child(node)
	node.global_position = g.cam.global_position
	node.hide()
	rounds.append({"node": node, "key": "gl", "pos": g.cam.global_position, "vel": dir * float(st.speed), "ttl": 6.0, "flown": 0.0, "puff": 0.0,
		"damage": int(st.damage), "blast": st.blast, "gun": str(g.slot_defs[g.active_weapon].key), "offset": view.x * 0.09 - view.y * 0.13})


func update(delta: float) -> void:
	_update_flame(delta)
	for i in range(rounds.size() - 1, -1, -1):
		var r := rounds[i]
		r.vel.y -= LAUNCH_GRAVITY * delta
		r.ttl -= delta
		var next: Vector3 = r.pos + r.vel * delta
		var query := PhysicsRayQueryParameters3D.create(r.pos, next, 1 | g.ENEMY_MASK | g.WINDOW_MASK)
		query.exclude = g.player_clip_rids
		var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(query)
		if hit and g.window_body_map.has(hit.collider):
			g._shatter_window(int(g.window_body_map[hit.collider]), r.vel.normalized())
			hit = {}
		if hit:
			r.flown += r.pos.distance_to(hit.position)
			rounds.remove_at(i)
			blasting = true
			_land(r, hit)
			blasting = false
			continue
		if r.ttl <= 0.0:
			r.node.queue_free()
			rounds.remove_at(i)
			continue
		r.flown += r.pos.distance_to(next)
		r.pos = next
		r.offset = r.offset.move_toward(Vector3.ZERO, delta * 0.8)
		r.node.global_position = next + r.offset
		r.node.look_at(r.node.global_position + r.vel, Vector3.UP)
		r.node.visible = r.flown > 0.8
		r.puff -= delta
		if r.puff <= 0.0 and r.flown > 1.4:
			r.puff = 0.018
			g._spawn_fx_sprite(g.MW3_FX + "whitesmoke.png", r.node.global_position, Vector3(randf_range(-0.1, 0.1), 0.12, randf_range(-0.1, 0.1)), 0.05, 0.30, 0.7, false, -0.05, 1, Color(0.9, 0.9, 0.88, 0.34))


func _land(r: Dictionary, hit: Dictionary) -> void:
	for bot in g.bots:
		if bot.alive and bot.body == hit.collider and g._are_enemies(1, bot.team):
			g._spawn_blood_burst(hit.position, hit.normal, false, r.damage >= bot.hp)
			g._damage_bot(bot, r.damage, false, null, r.vel.normalized(), 7.0, Vector3.ZERO, false, r.gun)
	# The fuse needs a few metres. Closer than that the grenade is only a heavy slug.
	if r.flown < ARMING_DISTANCE:
		r.node.global_position = hit.position + hit.normal * 0.03
		r.node.show()
		g._play_bullet_impact_3d(hit.position, hit.normal, hit.collider)
		g.tracers.append({"node": r.node, "ttl": 6.0})
		return
	r.node.queue_free()
	_explode(hit.position + hit.normal * 0.12, r)


func _explode(at: Vector3, r: Dictionary) -> void:
	if g.online:
		g.online.effect(5, at)
	g._play_destruction("mw3_equip_explode", at, 0.0, 90.0, 9.0)
	g._play_sound("mw3_equip_explode_lfe", -5.0, 1.0)
	g._blast_visual(at, "grenade")
	var inner: float = r.blast[0]
	var outer: float = r.blast[1]
	var reach: float = r.blast[2]
	g.gear.blast(at, reach)
	for bot in g.bots:
		if not bot.alive or not g.bots_enabled or not g._are_enemies(1, bot.team):
			continue
		var d: float = at.distance_to(bot.body.position + Vector3.UP * 0.9)
		if d <= reach and g._has_blast_los(at, bot.body.position):
			g._damage_bot(bot, g.perks.blast_on(bot, lerpf(inner, outer, d / reach)), false, null, (bot.body.position - at).normalized(), 8.0, at, false, r.gun)
	for i in g.cars_list.size():
		if not g.cars_list[i].exploded and at.distance_to(g.cars_list[i].center) < reach:
			g._damage_car(i, 160.0)
	for i in g.windows_list.size():
		if not g.windows_list[i].broken and at.distance_to(g.windows_list[i].center) < reach:
			g._shatter_window(i)
	var self_d: float = at.distance_to(g.actor.position + Vector3.UP * 0.9)
	if self_d < reach and not g.player_dead and not g.killcam_active and g._has_blast_los(at, g.actor.position):
		g.player_hp = maxi(0, g.player_hp - g.perks.blast(lerpf(inner, outer, self_d / reach)))
		g.player_hurt_timer = 0.4
		g.player_regen_delay = g.HEALTH_REGEN_DELAY
		g.player_regen_tick = 0.0
		g._trigger_damage_indicator(at)
		if g.player_hp <= 0:
			g._start_player_death(null, "Grenade Launcher", false)


# ---- Flamethrower

func flame(st: Dictionary) -> void:
	if flame_left <= 0.0:
		g._play_sound("bo1_flamer_start", -5.0)
		flame_audio.stream = g.sounds.get("bo1_flamer_loop")
		flame_audio.play()
	flame_left = 0.18
	var view: Basis = g.cam.global_basis
	var start: Vector3 = g.cam.global_position
	var dir := -view.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(start, start + dir * FLAME_REACH, 1)
	query.exclude = g.player_clip_rids
	var wall: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(query)
	var reach: float = start.distance_to(wall.position) if wall else FLAME_REACH
	flame_reach = reach
	for bot in g.bots:
		if not bot.alive or not g.bots_enabled or not g._are_enemies(1, bot.team):
			continue
		var chest: Vector3 = bot.body.position + Vector3.UP * (0.7 if bot.crouch else 1.1)
		var to := chest - start
		# The stream widens as it goes, so compare the distance from its middle.
		var along := to.dot(dir)
		if along < 0.2 or along > minf(FLAME_REACH, reach + 0.7) or (to - dir * along).length() > 0.45 + along * 0.11 or not g._has_blast_los(start, bot.body.position):
			continue
		if not g.perks.has(bot, "flak_jacket_pro"): # its Pro effect keeps fire out
			g._damage_bot(bot, roundi(float(st.damage) * lerpf(1.0, 0.6, along / FLAME_REACH)), false, null, dir, 3.4, Vector3.ZERO, true)
		g._spawn_fx_sprite(FLAME_BASE, chest + Vector3(randf_range(-0.2, 0.2), randf_range(-0.4, 0.3), randf_range(-0.2, 0.2)), Vector3.UP * 0.9, 0.35, 0.9, 0.5, true, 0.0, 4)
	for i in g.cars_list.size():
		var car: Vector3 = g.cars_list[i].center - start
		if not g.cars_list[i].exploded and car.length() < FLAME_REACH * 0.7 and car.normalized().dot(dir) > 0.9:
			g._damage_car(i, 9.0)


# One burst from another player covers a tenth of a second of the stream.
func spray(from: Vector3, dir: Vector3, reach: float) -> void:
	for i in 7:
		_puff(from, dir, reach, i * 0.015)


func _puff(from: Vector3, dir: Vector3, reach: float, early: float) -> void:
	var speed := randf_range(13.0, 17.0)
	var life := clampf(reach / speed, 0.1, 0.65)
	var way := (dir + Vector3(randf_range(-0.045, 0.045), randf_range(-0.035, 0.05), randf_range(-0.045, 0.045))).normalized()
	var at := from + way * speed * early
	var wide := 0.10 + early * 2.0
	g._spawn_fx_sprite(FLAME_BASE, at, way * speed * 1.04, wide, clampf(reach * 0.13, 0.25, 1.2), life * 0.85, true, -0.8, 4, Color(1.0, 0.82, 0.62, 0.8))
	if randf() < 0.6:
		g._spawn_fx_sprite(FLAME_SMOKE, at, way * speed, wide, clampf(reach * 0.19, 0.3, 1.8), life, false, -1.2, 8)


func stop_flame() -> void:
	flame_left = 0.0
	if flame_audio.playing:
		flame_audio.stop()


func _update_flame(delta: float) -> void:
	if flame_left <= 0.0:
		return
	flame_left -= delta
	if flame_left <= 0.0:
		stop_flame()
		g._play_sound("bo1_flamer_stop", -6.0)
		return
	if not flame_audio.playing:
		flame_audio.play()
	# Pour out of the nozzle at the same rate whatever the frame rate, following the view.
	flame_due = minf(flame_due + delta, 0.05)
	var view: Basis = g.cam.global_basis
	var dir := -view.z.normalized()
	while flame_due > 0.0:
		_puff(g.cam.global_position + dir * 0.62 + view.x * 0.075 - view.y * 0.15, dir, flame_reach, flame_due)
		flame_due -= 0.015


# ---- Thermal sights

var port: SubViewport
var heat_cam: Camera3D
var heat_picture: ColorRect
var heat_body: ShaderMaterial
var heated: Array[MeshInstance3D] = []

func _setup_thermal() -> void:
	port = SubViewport.new()
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	port.positional_shadow_atlas_size = 0
	port.world_3d = g.get_world_3d()
	g.add_child(port)
	heat_cam = Camera3D.new()
	heat_cam.cull_mask = 1 | (1 << (HEAT_LAYER - 1)) # not the player's own body
	heat_cam.near = 0.05
	heat_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	heat_cam.far = 300.0
	# A flat, dim world. The bodies bring their own light.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.10, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	heat_cam.environment = env
	port.add_child(heat_cam)
	heat_body = ShaderMaterial.new()
	heat_body.shader = THERMAL_BODY
	var finish := ShaderMaterial.new()
	finish.shader = THERMAL_VIEW
	finish.set_shader_parameter("view", port.get_texture())
	heat_picture = ColorRect.new()
	heat_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heat_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat_picture.material = finish
	heat_picture.hide()
	var parent: Node = g.sniper_scope_overlay.get_parent()
	parent.add_child(heat_picture)
	parent.move_child(heat_picture, 0)


# "full" is a scope that covers the view, "lens" draws on the scope's own screen, "" is off.
func show_thermal(kind: String, fov: float, screens: Array, bodies: Array) -> void:
	if kind.is_empty() and (port == null or port.render_target_update_mode == SubViewport.UPDATE_DISABLED):
		return
	if port == null:
		_setup_thermal()
	var lit := not kind.is_empty()
	for screen in screens:
		if is_instance_valid(screen):
			var finish := screen.get_surface_override_material(0) as ShaderMaterial
			finish.set_shader_parameter("on", 1.0 if lit else 0.0)
			finish.set_shader_parameter("view", port.get_texture())
			var mark: Node3D = screen.get_parent().get_node_or_null("thermal__reticle0") # the clear sight's own mark
			if mark != null:
				mark.visible = not lit
	heat_picture.visible = kind == "full"
	if not lit:
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for mesh in heated:
			if is_instance_valid(mesh) and mesh.material_overlay == heat_body:
				mesh.material_overlay = null
		heated.clear()
		return
	var window: Vector2i = g.get_window().size
	var size := Vector2i(Vector2(window) * minf(1.0, 1080.0 / maxf(window.y, 1.0)) * 0.75).max(Vector2i(64, 64))
	if port.size != size:
		port.size = size
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	heat_cam.global_transform = g.cam.global_transform
	heat_cam.fov = fov
	if heated.is_empty():
		for body: Node in bodies:
			for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
				if mesh.material_overlay == null:
					mesh.material_overlay = heat_body
					heated.append(mesh)


func update_thermal() -> void:
	var idx: int = g.active_weapon
	var st: Dictionary = g.slot_stats[idx] if idx < g.slot_stats.size() else {}
	var kind := str(st.get("thermal", ""))
	if g.third or g.killcam_active or g.player_dead or g.ads_alpha < (0.9 if kind == "full" else 0.25):
		kind = ""
	show_thermal(kind, scope_fov(st), slots[idx].get("screens", []), g.bots.filter(func(b): return not g.perks.has(b, "ghost_pro")).map(func(b): return b.visual))


# A picture of a scope covers the view of a sniper rifle, unless its sight is one to look through.
func covered(idx: int) -> bool:
	var st: Dictionary = g.slot_stats[idx] if idx < g.slot_stats.size() else {}
	return (st.get("is_sniper", false) and not st.get("open_sight", false)) or str(st.get("thermal", "")) == "full"


# What a sniper scope shows, in degrees. The variable one glides between its steps.
var shown_zoom := 22.0

func sniper_fov(idx: int, delta: float) -> float:
	var steps: Array = g.slot_stats[idx].get("zoom_steps", [])
	if steps.is_empty():
		return 22.0
	var want := float(steps[int(slots[idx].get("zoom", 0))])
	shown_zoom = want if g.ads_alpha < 1.0 else lerpf(want, shown_zoom, exp(-delta * 22.0))
	return shown_zoom


# The closer the view, the slower the mouse.
func zoom_aim(idx: int) -> float:
	var steps: Array = g.slot_stats[idx].get("zoom_steps", []) if idx < g.slot_stats.size() else []
	return 1.0 if steps.is_empty() else float(steps[int(slots[idx].get("zoom", 0))]) / 22.0


func scope_fov(st: Dictionary) -> float:
	if st.get("is_sniper", false) and not st.get("open_sight", false):
		return float(st.get("lens_fov", 22.0)) # like every other sniper scope
	return float(st.get("lens_fov", 15.0)) * g.player_fov / g.HIP_FOV


func clear() -> void:
	stop_flame()
	show_thermal("", 0, [], [])
	for r in rounds:
		if is_instance_valid(r.node):
			r.node.queue_free()
	rounds.clear()
