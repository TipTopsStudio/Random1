extends RefCounted
# What the perks do during a match. An equipped perk gives its Standard effect, and its Pro effect once that is unlocked.

const Config = preload("res://sunset/loadout.gd")

# Values from the game each perk comes from, where its scripts name one.
const FLAK := 0.35 # BO1 perk_flakJacket: share of explosive damage that gets through
const BLAST_SHIELD := 0.45
const MASK_TIME := 0.1 # BO1 _flashgrenades / _weapons: share of the flash and stun time
const SHIELD_TIME := 0.5
const FLINCH := 0.5
const FLINCH_PRO := 0.25
const QUICKDRAW := 1.5 # MW3 perk_quickDrawSpeedScale
const VEHICLE := 1.4
const LIGHT := 1.07 # perk_speedMultiplier
const QUIET := -9.0 # decibels Ninja takes off footsteps; its Pro silences them

# Extra kinds of the online prop message, after those of weapon_drops.gd.
const STATE := 92
const UAV_HIT := 93
const THROWN_BACK := 94

const UAV_HEALTH := 700
const UAV_TIME := 30.0
const UAV_KILLS := 3
const FUSE := 3.5
const REACH := 2.1

var g
var peers := {} # bot slot -> array of perk keys, online only
var hurt := {} # bot slot -> damage by the player in its current life
var tools := {} # bot slot -> the weapon of the player that hit it last
var assists := 0
var sprint_ready := 0.0
var listen := 0.0
var told := 0.0
var last_state := []
var uavs := {} # bot slot -> {node, hp, left}
var pals := {} # the same for teammates: bot slot -> {node, left}
var uav_hp := UAV_HEALTH
var runs := {} # bot slot -> kills without dying
var sweep := 0.0
var marked := {} # explosive node -> its highlighted meshes and halo
var mark_wait := 0.0
var mark_paint: StandardMaterial3D
var halo: GradientTexture2D
var target = null
var target_label: Label
var back_label: Label


func _init(game) -> void:
	g = game


static func on(key: String) -> bool:
	return Config.has_perk(key)


static func pro(key: String) -> bool:
	return Config.has_pro(key)


# Computer players have the Standard perks of their class. Other people say which ones they have.
func has(bot, key: String) -> bool:
	return bot != null and (key in bot.kit.get("perks", []) or key in peers.get(bot.slot, []))


# How much of a flash or stun a computer player feels.
func numb(bot) -> float:
	return SHIELD_TIME if has(bot, "tactical_mask") else 1.0


# ---- Damage

# Explosive damage that reaches the player.
func blast(amount: float, direct := false) -> int:
	return _shielded(amount, on("flak_jacket") and not direct, on("blast_shield"))


# The same for somebody else. Their game cannot tell an explosion from a bullet, so it is worked out here.
func blast_on(bot, amount: float, direct := false) -> int:
	return _shielded(amount, has(bot, "flak_jacket") and not direct, has(bot, "blast_shield"))


func _shielded(amount: float, flak: bool, shield: bool) -> int:
	if amount <= 0.0:
		return 0
	return maxi(1, roundi(amount * (FLAK if flak else 1.0) * (BLAST_SHIELD if shield else 1.0)))


func daze() -> float:
	return MASK_TIME if pro("tactical_mask") else (SHIELD_TIME if pro("blast_shield") else 1.0)


func flinch() -> float:
	return FLINCH_PRO if pro("toughness") else (FLINCH if on("toughness") else 1.0)


func vehicle() -> float:
	return VEHICLE if pro("stopping_power") else 1.0


# A flash or stun of the player's reached this enemy.
func dazed(bot) -> void:
	g.tally.daze(bot)
	if pro("tactical_mask"):
		bot.radar_ping = maxf(bot.radar_ping, 3.2)
		bot.radar_ping_pos = bot.body.position


# ---- Assists (Hardline Pro)

func hit_by_player(bot, amount: int, gun := "") -> void:
	if g.Progress.is_weapon(gun) or gun in Config.Party.STREAKS: tools[bot.slot] = gun
	hurt[bot.slot] = int(hurt.get(bot.slot, 0)) + amount


func bot_died(bot, by_player: bool) -> void:
	var helped: bool = int(hurt.get(bot.slot, 0)) > 0
	var tool: String = tools.get(bot.slot, "")
	tools.erase(bot.slot)
	hurt.erase(bot.slot)
	runs.erase(bot.slot)
	if by_player or not helped or g.game_mode in Config.Party.MODES or g.player_dead:
		return
	var text := "ASSIST"
	g.tally.assisted(tool)
	if pro("hardline") and tool not in Config.Party.STREAKS:
		assists += 1
		text = "ASSIST   1 / 2"
		if assists >= 2:
			assists = 0
			text = "2 ASSISTS  =  1 KILL"
			g.current_killstreak += 1
			g._streak_rewards()
	if g.score_popup_label != null:
		g.score_popup_label.text = text
		g.score_popup_timer = 1.4


func player_died() -> void:
	assists = 0
	sprint_ready = 0.0


func reset() -> void:
	sprint_ready = 0.0
	uav_hp = UAV_HEALTH


# ---- Footsteps

# Volume to add to somebody's steps and how far they carry.
func step_gain(bot) -> Array:
	if has(bot, "ninja_pro"):
		return [-80.0, 0.0]
	var gain := [QUIET, 13.0] if has(bot, "ninja") else [0.0, 22.0]
	if g._are_enemies(1, bot.team) and (pro("ninja") or pro("sitrep")):
		return [gain[0] + 7.0, gain[1] + 12.0]
	return gain


# Another person's steps. The bots of this machine make theirs where they are moved.
func remote_steps(bot, sprinting: bool, grounded: bool) -> void:
	var here: Vector3 = bot.body.position
	var moved := Vector2(here.x - bot.prev_pos.x, here.z - bot.prev_pos.z).length()
	bot.prev_pos = here
	if not grounded or moved < 0.002 or moved > 2.0:
		return
	bot.step_dist += moved
	var stride := 1.85 if sprinting else (1.28 if bot.crouch else 1.55)
	if bot.step_dist < stride:
		return
	bot.step_dist = fmod(bot.step_dist, stride)
	var gain := step_gain(bot)
	if here.distance_to(g.actor.position) < gain[1]:
		g._play_sfx_3d("step_" + g._get_footstep_surface(here), here, (-9.5 if sprinting else (-17.5 if bot.crouch else -12.5)) + gain[0], gain[1], 4.2, 0.94, 1.06)


func thinks(bot) -> bool:
	return g.online == null or (g.online.is_bot_host() and g.online.is_bot_slot(bot.slot))


# Computer players turn towards footsteps close by. Ninja keeps them from hearing any.
func _be_heard(delta: float) -> void:
	listen -= delta
	if listen > 0.0:
		return
	listen = 0.35
	if pro("ninja") or not g.actor.is_on_floor() or g.stance != g.Stance.STAND:
		return
	var speed := Vector2(g.actor.velocity.x, g.actor.velocity.z).length()
	if speed < 2.0:
		return
	var reach := (9.0 if g.sprinting else 5.0) * (0.5 if on("ninja") else 1.0)
	for bot in g.bots:
		if bot.alive and thinks(bot) and g._are_enemies(1, bot.team) and bot.alert_timer <= 0.0 and bot.state != "engage" and bot.body.position.distance_to(g.actor.position) < reach:
			bot.alert_pos = g.actor.position
			bot.alert_timer = 1.1


# ---- Aircraft

# A computer player on a streak calls a spy plane. Its side then walks towards what it sees.
func bot_scored(bot) -> void:
	if g.online or g.game_mode in Config.Party.MODES or not g._are_enemies(1, bot.team):
		return
	runs[bot.slot] = int(runs.get(bot.slot, 0)) + 1
	if runs[bot.slot] % (UAV_KILLS - int(has(bot, "hardline"))) == 0 and uavs.is_empty():
		enemy_uav(bot.slot, UAV_TIME, UAV_HEALTH)


func enemy_uav(slot: int, left: float, health: int) -> void:
	if uavs.has(slot):
		uavs[slot].left = left
		uavs[slot].hp = health
		return
	var body := StaticBody3D.new()
	body.collision_layer = g.ENEMY_MASK
	body.collision_mask = 0
	body.set_meta("enemy_uav", slot)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(11.0, 3.5, 11.0)
	body.add_child(shape)
	_dress_uav(body, Color(1.0, 0.25, 0.2))
	uavs[slot] = {"node": body, "hp": health, "left": left}
	_fly(slot, uavs[slot])
	body.reset_physics_interpolation()
	sweep = 2.0
	g._play_sound("bo2_streaks_uav_start", -6.0, 0.92)
	g._push_killfeed("ENEMY UAV ONLINE" + ("   •   GHOST KEEPS YOU HIDDEN" if on("ghost") else ""), Color(1.0, 0.42, 0.36))


func _dress_uav(body: Node3D, color: Color) -> void:
	if g.streak_uav_scene == null:
		g.streak_uav_scene = load("res://sunset/cast/streaks/bo2_uav.glb")
	var model: Node3D = g.streak_uav_scene.instantiate()
	model.scale = Vector3.ONE * 0.025
	model.rotation.y = PI * 0.5
	body.add_child(model)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 3.2
	light.omni_range = 12.0
	body.add_child(light)
	g.add_child(body)
	if g.sounds.has("bo2_streaks_uav_engine"):
		var hum := AudioStreamPlayer3D.new()
		hum.stream = g.sounds["bo2_streaks_uav_engine"]
		hum.unit_size = 36.0
		hum.max_distance = 190.0
		hum.volume_db = -14.0
		body.add_child(hum)
		hum.play()


# A teammate's spy plane: it shows this player the enemies as well.
func friend_uav(slot: int, left: float) -> void:
	if pals.has(slot):
		pals[slot].left = left
		return
	var body := Node3D.new()
	_dress_uav(body, Color(0.35, 0.85, 1.0))
	pals[slot] = {"node": body, "left": left}
	_fly(slot, pals[slot])
	g._play_sound("bo2_streaks_uav_start", -6.0, 1.0)
	g._push_killfeed("%s   •   UAV" % g.bots[slot].bot_name, Color(0.42, 0.84, 1.0))
	g.score_popup_label.text = "FRIENDLY UAV ONLINE"
	g.score_popup_timer = 2.2


func friendly_uav() -> bool:
	return not pals.is_empty()


# Where the plane of somebody is follows from the seat and the time it has left, so everybody sees it in the same place.
func steer(node: Node3D, seat: int, left: float) -> void:
	var angle := seat * 1.9 + (UAV_TIME - left) * 0.2
	var at := Vector3(cos(angle) * 78.0, 52.0, sin(angle) * 78.0)
	node.global_position = at
	node.look_at(at + Vector3(-sin(angle), 0.0, cos(angle)) * 10.0, Vector3.UP)
	node.rotate_object_local(Vector3.FORWARD, -0.32)


func _fly(slot: int, uav: Dictionary) -> void:
	steer(uav.node, g.online.peers[slot] if g.online else slot, uav.left)


func hit_uav(slot: int, amount: float) -> void:
	if not uavs.has(slot):
		return
	var dealt := maxi(1, roundi(amount * vehicle()))
	uavs[slot].hp -= dealt
	g.hitmarker_max_t = 0.16
	g.hitmarker_timer = 0.16
	g.hitmarker.modulate = Color.WHITE
	g._play_sound("cod_hitmarker", -11.0, 1.0)
	if g.online:
		g.online.send([8, g.online.lives[g.online.me], g.online.peers[slot], UAV_HIT, dealt, 0, 0, 0, 0, 0])
	if uavs[slot].hp <= 0:
		_fall(slot)
		if g.score_popup_label != null:
			g.score_popup_label.text = "ENEMY UAV DESTROYED"
			g.score_popup_timer = 1.8


# A rocket or bolt that goes off beside one.
func blast_uavs(at: Vector3, amount: float) -> void:
	for slot in uavs.keys():
		if uavs[slot].node.global_position.distance_to(at) < 10.0:
			hit_uav(slot, amount)


func _fall(slot: int) -> void:
	_burst(uavs[slot].node.global_position)
	_land(slot)


# Somebody shot at the plane of somebody else.
func _hit_by_others(slot: int, dealt: int) -> void:
	if uavs.has(slot):
		uavs[slot].hp -= dealt
		if uavs[slot].hp <= 0: _fall(slot)
	elif pals.has(slot):
		pals[slot].hp = int(pals[slot].get("hp", UAV_HEALTH)) - dealt
		if pals[slot].hp <= 0:
			_burst(pals[slot].node.global_position)
			_land_friend(slot)


func _burst(at: Vector3) -> void:
	g._play_sound("bo2_streaks_jet_boom", -9.0, 1.1)
	for i in 9:
		g._spawn_fx_sprite("exp_fireball.png", at, Vector3(randf_range(-9, 9), randf_range(-6, 7), randf_range(-9, 9)), 5.0, 13.0, 0.9, true, 0.0, 1, Color(1.0, 0.62, 0.2, 0.95))
		g._spawn_fx_sprite("__soft_smoke__", at, Vector3(randf_range(-6, 6), randf_range(-9, 2), randf_range(-6, 6)), 5.0, 15.0, 2.4, false, 0.4, 1, Color(0.25, 0.24, 0.23, 0.6), true)


func _land_friend(slot: int) -> void:
	if pals.has(slot):
		pals[slot].node.queue_free()
		pals.erase(slot)


func _land(slot: int) -> void:
	uavs[slot].node.queue_free()
	uavs.erase(slot)


# The planes stay up while the player is dead.
func fly_on(delta: float) -> void:
	for slot in pals.keys():
		pals[slot].left -= delta
		if pals[slot].left <= 0.0: _land_friend(slot)
		else: _fly(slot, pals[slot])
	for slot in uavs.keys():
		uavs[slot].left -= delta
		if uavs[slot].left <= 0.0 or not g.match_winner.is_empty():
			_land(slot)
		else:
			_fly(slot, uavs[slot])


func _update_uavs(delta: float) -> void:
	fly_on(delta)
	sweep -= delta
	if g.online or uavs.is_empty() or sweep > 0.0:
		return
	sweep = 2.4
	if on("ghost") or g.player_dead or g.killcam_active:
		return
	var owner = g.bots[uavs.keys()[0]]
	for bot in g.bots:
		if bot.alive and (bot == owner or g._are_enemies(1, bot.team)) and bot.state != "engage" and g.game_mode != "dom":
			var away: Vector3 = g.actor.position - bot.body.position
			if away.length() < 34.0:
				bot.detour_point = NavigationServer3D.map_get_closest_point(g.get_world_3d().navigation_map, g.actor.position) if g.nav_ready else g.actor.position
				bot.detour_duration = maxf(bot.detour_duration, 2.4)


# ---- Throwing grenades back

# The nearest live frag of an enemy that can still be picked up.
func _loose_frag() -> Dictionary:
	var best := REACH
	var found := {}
	var feet: Vector3 = g.actor.position + Vector3.UP * 0.4
	for grenade in g.grenades:
		if is_instance_valid(grenade.node) and grenade.get("kind", "frag") == "frag" and g._are_enemies(int(grenade.get("team", 2)), 1) and grenade.fuse > 0.1:
			var gap: float = grenade.node.global_position.distance_to(feet)
			if gap < best:
				best = gap
				found = {"fuse": grenade.fuse, "grenade": grenade}
	if g.online:
		for key in g.online.props:
			var prop: Dictionary = g.online.props[key]
			if prop.get("kind", "") != "frag" or not g._are_enemies(1, g.online.peer(key.x).team):
				continue
			var gap: float = prop.node.global_position.distance_to(feet)
			if gap < best:
				best = gap
				found = {"fuse": maxf(0.35, FUSE - (Time.get_ticks_msec() - int(prop.born)) * 0.001), "prop": key}
	return found


func _can_throw() -> bool:
	return g.drops._free_hands() and not g.swapping


func throw_back() -> bool:
	if not _can_throw():
		return false
	var frag := _loose_frag()
	if frag.is_empty():
		return false
	if frag.has("grenade"):
		frag.grenade.node.queue_free()
		g.grenades.erase(frag.grenade)
	else:
		var key: Vector2i = frag.prop
		g.online.send([8, g.online.lives[g.online.me], key.x, THROWN_BACK, key.y, 0, 0, 0, 0, 0])
		g.online.props[key].node.queue_free()
		g.online.props.erase(key)
	if g.reloading:
		g._cancel_reload()
	g.sprinting = false
	var look: Vector3 = -g.cam.global_basis.z
	g._launch_frag(g.cam.global_position + look * 0.5 - g.cam.global_basis.y * 0.1, look * 17.5 + Vector3.UP * 2.6 + g.actor.velocity * 0.35, FUSE if pro("flak_jacket") else float(frag.fuse))
	g.swap_dip = 1.0
	g.shot_timer = maxf(g.shot_timer, 0.4)
	g._play_sound("mw3_equip_throw_whoosh", -4.5, 1.0)
	return true


# ---- Explosives seen through walls (SitRep)

func _mark_explosives(delta: float) -> void:
	mark_wait -= delta
	if mark_wait > 0.0:
		return
	mark_wait = 0.1
	var seen := {}
	if on("sitrep") and not g.killcam_active:
		for grenade in g.grenades:
			if is_instance_valid(grenade.node) and g._are_enemies(int(grenade.get("team", 2)), 1):
				seen[grenade.node] = true
		for mine in g.gear.mines.values():
			if g._are_enemies(1, mine.team): seen[mine.node] = true
		if g.online:
			for key in g.online.props:
				var prop: Dictionary = g.online.props[key]
				if prop.get("kind", "") in ["frag", "semtex", "c4", "claymore", "betty"] and g._are_enemies(1, g.online.peer(key.x).team):
					seen[prop.node] = true
	for node in marked.keys():
		if not is_instance_valid(node) or not seen.has(node):
			for part in marked[node]:
				if is_instance_valid(part):
					if part is Sprite3D: part.queue_free()
					else: part.material_overlay = null
			marked.erase(node)
	for node in seen:
		if not marked.has(node):
			marked[node] = _mark(node)


func _mark(node: Node3D) -> Array:
	if mark_paint == null:
		mark_paint = StandardMaterial3D.new()
		mark_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mark_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mark_paint.no_depth_test = true
		mark_paint.albedo_color = Color(1.0, 0.16, 0.1, 0.85)
		mark_paint.render_priority = 20
		var fade := Gradient.new()
		fade.colors = [Color(1.0, 0.2, 0.12, 0.95), Color(1.0, 0.12, 0.08, 0.22), Color(1.0, 0.1, 0.05, 0.0)]
		fade.offsets = [0.0, 0.45, 1.0]
		halo = GradientTexture2D.new()
		halo.gradient = fade
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5, 0.5)
		halo.fill_to = Vector2(1.0, 0.5)
	var parts: Array = []
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = mark_paint
		parts.append(mesh)
	var glow := Sprite3D.new()
	glow.texture = halo
	glow.pixel_size = 0.0013
	glow.fixed_size = true
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.no_depth_test = true
	glow.render_priority = 19
	node.add_child(glow)
	parts.append(glow)
	return parts


# ---- The red name and crosshair

func _update_target() -> void:
	target = null
	if not g.player_dead and not g.killcam_active and not g.pause_open and g.match_winner.is_empty() and g.bots_enabled:
		var from: Vector3 = g.cam.global_position
		var query := PhysicsRayQueryParameters3D.create(from, from - g.cam.global_basis.z * 70.0, 1 | g.ENEMY_MASK)
		query.exclude = g.player_clip_rids
		var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			for bot in g.bots:
				if hit.collider == bot.body:
					if bot.alive and g._are_enemies(1, bot.team) and not has(bot, "ghost_pro"):
						target = bot
					break
	var paint := Color(1.0, 0.2, 0.16) if target else Color.WHITE
	for tick in g.crosshair_ticks:
		tick.modulate = paint
	if target_label == null:
		if target == null:
			return
		target_label = g._make_label(g.reload_prompt_label.get_parent(), "", 15)
		target_label.add_theme_color_override("font_color", Color(1.0, 0.27, 0.22))
		target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		target_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		target_label.size = Vector2(300, 24)
		target_label.position = Vector2(-150, 24)
	target_label.visible = target != null
	if target:
		var shown: String = target.bot_name if not target.bot_name.is_empty() else "Bot %d" % (target.slot + 1)
		if g.online:
			shown = str(g.online.names[g.online.peers[target.slot]])
		target_label.text = shown


func _update_prompt() -> void:
	var near := _can_throw() and not _loose_frag().is_empty()
	if back_label == null:
		if not near:
			return
		back_label = g._make_label(g.knife_pickup_label.get_parent(), "", 18)
		back_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		back_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		back_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		back_label.offset_left = -260
		back_label.offset_right = 260
		back_label.offset_top = -232
		back_label.offset_bottom = -204
	back_label.visible = near
	if near:
		back_label.text = "PRESS [%s] TO THROW BACK GRENADE" % Config.get_bind_label("interact")


# ---- Every tick

func update(delta: float) -> void:
	sprint_ready = maxf(0.0, sprint_ready - delta)
	_update_uavs(delta)
	_mark_explosives(delta)
	_update_target()
	_update_prompt()
	if not (g.player_dead or g.killcam_active or g.prematch_active):
		_be_heard(delta)
	if g.online:
		_tell(delta)


# ---- Online

static func pack() -> int:
	var code := 0
	var place := 1
	for tier in [[Config.PERK1_LIST, Config.perk1_equip], [Config.PERK2_LIST, Config.perk2_equip], [Config.PERK3_LIST, Config.perk3_equip]]:
		code += (tier[0].find_custom(func(p): return p.name == tier[1]) + 1) * place
		place *= 6
	for name in [Config.perk1_equip, Config.perk2_equip, Config.perk3_equip]:
		if Config.has_pro(Config.get_perk_def(name).key): code += place
		place *= 2
	return code


static func unpack(code: int) -> Array:
	var keys := []
	var stars := code / 216
	for list in [Config.PERK1_LIST, Config.PERK2_LIST, Config.PERK3_LIST]:
		var index := code % 6
		code /= 6
		if index in range(1, list.size() + 1):
			keys.append(list[index - 1].key)
			if stars % 2 == 1: keys.append(list[index - 1].key + "_pro")
		stars /= 2
	return keys


# Everyone hears about a change at once, and again now and then for those who missed it.
func _tell(delta: float) -> void:
	told -= delta
	var left: float = g.uav_active_timer
	var state := [pack(), left > 0.0, uav_hp]
	if told > 0.0 and state == last_state:
		return
	if g.player_dead or g.online.phase != "play" or g.online.applying:
		return
	told = 2.5
	last_state = state
	g.online.send([8, g.online.lives[g.online.me], 0, STATE, state[0], roundi(left * 10.0), uav_hp, 0, 0, 0])


# Another player or bot sits there now.
func forget(slot: int) -> void:
	peers.erase(slot)
	if uavs.has(slot): _land(slot)
	_land_friend(slot)


func receive(from: int, e: Array) -> void:
	var sender = g.online.peer(from)
	if sender == null:
		return
	match int(e[3]):
		STATE:
			peers[sender.slot] = unpack(clampi(int(e[4]), 0, 1727))
			var left := clampf(float(e[5]) * 0.1, 0.0, UAV_TIME)
			if left > 0.0 and int(e[6]) > 0 and g._are_enemies(1, sender.team):
				enemy_uav(sender.slot, left, clampi(int(e[6]), 1, UAV_HEALTH))
			elif left > 0.0 and int(e[6]) > 0:
				friend_uav(sender.slot, left)
			else:
				if uavs.has(sender.slot): _land(sender.slot)
				_land_friend(sender.slot)
		UAV_HIT:
			if int(e[2]) == g.online.me and g.uav_active_timer > 0.0 and g._are_enemies(1, sender.team):
				uav_hp -= clampi(int(e[4]), 1, 400)
				if uav_hp <= 0:
					if g.uav_node: _burst(g.uav_node.global_position)
					g._end_uav()
					g._push_killfeed("YOUR UAV WAS SHOT DOWN", Color(1.0, 0.42, 0.36))
			elif int(e[2]) != g.online.me:
				_hit_by_others(g.online.peers.find(int(e[2])), clampi(int(e[4]), 1, 400))
		THROWN_BACK:
			if int(e[2]) == g.online.me:
				for item in g.active_equipment:
					if item.get("online_id", -1) == int(e[4]) and item.key == "frag":
						item.node.queue_free()
						g.active_equipment.erase(item)
						return
