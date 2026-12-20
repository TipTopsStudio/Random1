extends RefCounted
# Flashbangs, stun grenades and claymores of the computer players, and shooting the equipment of enemies.
# Online the computer that moves the bots also runs their claymores and tells the others.

const Config = preload("res://sunset/loadout.gd")

# Kinds of the online prop message, after those of perk_play.gd.
const BROKEN := 95 # somebody shot a thing you put down
const PLANTED := 96
const GONE := 97
const SHOT := 98
const DAZED := 99
const STUCK := 100

const LIFE := 75.0
const LIMIT := 6
const REPEAT := 2.5
const SILENCE := 8.0 # a claymore nobody has mentioned for this long is gone
const REACH := 6.4
const PLANTABLE := ["claymore", "betty", "c4", "scrambler", "radar", "trophy"]
const GUARD := [9.0, 24.0] # seconds a bot lives before it guards its way with a claymore
const KINDS := ["frag", "flash", "concussion"]
const FUSES := {"frag": 3.5, "flash": 1.6, "concussion": 1.4}

var g
var mines := {} # number -> {node, slot, team, fwd, age, heard, pop}
var broken := {} # things shot here online, until their owner has heard of it
var next := 0
var waits := {} # bot slot -> [its deaths, when it puts down a claymore]
var clock := 0.0
var told := 0.0


func _init(game) -> void:
	g = game


func hosting() -> bool:
	return g.online == null or g.online.is_bot_host()


func _send(seat: int, kind: int, rest: Array) -> void:
	rest.resize(6)
	g.online.send([8, g.online.lives[g.online.me], seat, kind] + rest.map(func(n): return n if n != null else 0))


# What this bot throws next: the grenades of its class.
func pick(bot) -> String:
	var bag := [bot.kit.get("lethal", "frag"), bot.kit.get("tactical", "flash")].filter(func(kind): return kind in KINDS)
	return bag.pick_random()


# Whether a bot on its way puts a claymore down now. Once a life, and only one of each lies around.
func guards(bot) -> bool:
	if bot.kit.get("lethal", "") != "claymore": return false
	if waits.get(bot.slot, [-1])[0] != bot.deaths:
		waits[bot.slot] = [bot.deaths, clock + randf_range(GUARD[0], GUARD[1])]
	if clock < waits[bot.slot][1] or mines.size() >= LIMIT or mines.values().any(func(m): return m.slot == bot.slot):
		return false
	waits[bot.slot][1] = INF
	return true


# ---- Claymores

func plant(bot, toward: Vector3) -> void:
	var way: Vector3 = toward - bot.body.position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else -bot.body.global_basis.z
	var from: Vector3 = bot.body.position + way * 0.7 + Vector3.UP * 1.1
	var ground: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, 1))
	if ground.is_empty():
		return
	next += 1
	_place(next, bot, ground.position + Vector3.UP * 0.062, atan2(-way.x, -way.z))
	told = 0.0


func _place(id: int, bot, at: Vector3, turn: float) -> void:
	var node := Node3D.new()
	var glb: String = Config.get_lethal_def("claymore").wm_glb
	if ResourceLoader.exists(glb):
		var model: Node3D = load(glb).instantiate()
		model.rotation.y = PI * 0.5
		node.add_child(model)
	node.position = at
	node.rotation.y = turn
	g.add_child(node)
	if g._are_enemies(1, bot.team): target(node, Vector3(0.4, 0.42, 0.4), "enemy_mine", id)
	g._claymore_beams(node)
	g._play_destruction("mw3_equip_claymore_plant", at, -5.0, 16.0, 3.0)
	mines[id] = {"node": node, "slot": bot.slot, "team": bot.team, "fwd": -node.basis.z, "age": 0.0, "heard": 0.0, "pop": -1.0}


# Something bullets can hit.
func target(node: Node3D, extent: Vector3, tag: String, value) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = g.ENEMY_MASK
	body.collision_mask = 0
	body.set_meta(tag, value)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = extent
	shape.position.y = extent.y * 0.5
	body.add_child(shape)
	node.add_child(body)


func _trips(mine: Dictionary, at: Vector3) -> bool:
	var to: Vector3 = at - mine.node.position
	var rise := absf(to.y)
	to.y = 0.0
	return rise < 1.5 and to.length() < 2.35 and (to.length() < 0.35 or to.normalized().dot(mine.fwd) > 0.55)


func _explode(id: int) -> void:
	var mine: Dictionary = mines[id]
	var at: Vector3 = mine.node.position
	var owner = g.bots[mine.slot]
	_remove(id, true)
	for bot in g.bots:
		if bot.alive and bot.slot != mine.slot and g._are_enemies(mine.team, bot.team):
			var gap: float = at.distance_to(bot.body.position + Vector3.UP * 0.9)
			if gap <= REACH and g._has_blast_los(at, bot.body.position):
				g._damage_bot(bot, g.perks.blast_on(bot, lerpf(225.0, 65.0, gap / REACH)), false, owner, (bot.body.position - at).normalized(), 8.5, at, false, "claymore")
	var d: float = at.distance_to(g.actor.position + Vector3.UP * 0.9)
	if d <= REACH and g._are_enemies(mine.team, 1) and not g.player_dead and not g.killcam_active and g._has_blast_los(at, g.actor.position):
		g._bot_blast_hit(owner, g.perks.blast(lerpf(225.0, 65.0, d / REACH)), at, "CLAYMORE")


# Takes it away here and tells the others.
func _remove(id: int, boom: bool) -> void:
	if g.online and hosting():
		_send(g.online.peers[mines[id].slot], GONE, [id, int(boom)])
	_go(id, boom)


func _go(id: int, boom: bool) -> void:
	var at: Vector3 = mines[id].node.position
	if boom:
		g._play_destruction("mw3_equip_explode", at, -4.0, 60.0, 7.0)
		g._blast_visual(at, "grenade")
	mines[id].node.queue_free()
	mines.erase(id)


func update(delta: float) -> void:
	clock += delta
	for id in mines.keys():
		var mine: Dictionary = mines[id]
		mine.age += delta
		mine.heard += delta
		if not hosting():
			if mine.heard > SILENCE: _go(id, false)
		elif mine.pop >= 0.0:
			mine.pop -= delta
			if mine.pop < 0.0: _explode(id)
		elif mine.age > LIFE:
			_remove(id, false)
		elif mine.age > 1.0 and g.match_winner.is_empty() and _anyone(mine):
			mine.pop = 0.3
			g._play_destruction("mw3_equip_claymore_alert", mine.node.position, 0.0, 22.0, 4.0)
	if g.online == null or not hosting() or mines.is_empty():
		return
	told -= delta
	if told <= 0.0:
		told = REPEAT
		for id in mines:
			var at: Vector3 = mines[id].node.position * 100.0
			_send(g.online.peers[mines[id].slot], PLANTED, [id, roundi(at.x), roundi(at.y), roundi(at.z), roundi(mines[id].node.rotation.y * 1000.0)])


func _anyone(mine: Dictionary) -> bool:
	if g._are_enemies(mine.team, 1) and not g.player_dead and not g.killcam_active and _trips(mine, g.actor.position):
		return true
	return g.bots.any(func(bot): return bot.alive and bot.slot != mine.slot and g._are_enemies(mine.team, bot.team) and _trips(mine, bot.body.position))


# ---- Shooting equipment

# True when the thing a bullet met was enemy equipment.
func shot(body: Node) -> bool:
	if body.has_meta("enemy_mine"):
		_destroyed(body.get_meta("enemy_mine"))
		return true
	if body.has_meta("enemy_prop"):
		_break_prop(body.get_meta("enemy_prop"))
		return true
	return false


# Explosions of the player take enemy equipment with them.
func blast(at: Vector3, reach: float) -> void:
	for id in mines.keys():
		if g._are_enemies(1, mines[id].team) and mines[id].node.position.distance_to(at) < reach: _destroyed(id)
	if g.online:
		for key in g.online.props.keys():
			var prop: Dictionary = g.online.props[key]
			if prop.get("kind", "") in PLANTABLE and g._are_enemies(1, g.online.peer(key.x).team) and prop.node.position.distance_to(at) < reach:
				_break_prop(key)


func _destroyed(id: int) -> void:
	if not mines.has(id):
		return
	if hosting():
		_remove(id, true)
	else:
		_send(0, SHOT, [id])
		_go(id, true)
		broken[id] = Time.get_ticks_msec() + 1500
	_credit()


func _break_prop(key: Vector2i) -> void:
	if not g.online or not g.online.props.has(key):
		return
	var prop: Dictionary = g.online.props[key]
	g._play_destruction("mw3_equip_trophy_zap", prop.node.position, -4.0, 25.0, 3.0)
	prop.node.queue_free()
	g.online.props.erase(key)
	broken[key] = Time.get_ticks_msec() + 1500
	_send(key.x, BROKEN, [key.y])
	_credit()


# Whether the owner may still be reporting a thing that was shot here.
func is_broken(key) -> bool:
	if not broken.has(key):
		return false
	if broken[key] > Time.get_ticks_msec():
		return true
	broken.erase(key)
	return false


func _credit() -> void:
	g.hitmarker_max_t = 0.18
	g.hitmarker_timer = 0.18
	g.hitmarker.modulate = Color.WHITE
	g._play_sound("cod_hitmarker", -11.0, 1.05)
	g._push_killfeed("ENEMY EQUIPMENT DESTROYED", Color("ffda89"))
	g.tally.perk("sitrep")


# ---- Flashbangs and stun grenades

# The end of a bot's tactical grenade, on the computer that moves it.
func pop(kind: String, at: Vector3, thrower, team: int) -> void:
	for bot in g.bots:
		if bot.alive and bot != thrower and g._are_enemies(team, bot.team) and at.distance_to(bot.body.position) < 10.0 and g._has_blast_los(at, bot.body.position):
			bot.flinch_timer = maxf(bot.flinch_timer, 2.6 * g.perks.numb(bot))
			bot.burst_left = 0
	if g.online and thrower:
		_send(g.online.peers[thrower.slot], DAZED, [7 if kind == "flash" else 11, roundi(at.x * 100), roundi(at.y * 100), roundi(at.z * 100)])
	daze_player(kind, at, team)


# One from anybody else going off. The player's own are in walk.gd.
func daze_player(kind: String, at: Vector3, team: int) -> void:
	var flash := kind == "flash"
	g._play_destruction("mw3_equip_flash_explode" if flash else "mw3_equip_stun_explode", at, -4.0, 35.0, 4.0)
	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.97, 1.0)
	light.light_energy = 26.0 if flash else 14.0
	light.omni_range = 16.0
	g.add_child(light)
	light.global_position = at + Vector3.UP * 0.3
	g.tracers.append({"node": light, "ttl": 0.22})
	var d: float = g.actor.position.distance_to(at)
	if not g._are_enemies(1, team) or d > (12.5 if flash else 11.5) or g.player_dead or g.killcam_active or not g._has_blast_los(at, g.actor.position):
		return
	if flash:
		g.flash_blind_timer = maxf(g.flash_blind_timer, lerpf(3.6, 1.1, d / 12.5) * g.perks.daze())
		g._play_sound("mw3_equip_shellshock_ring", lerpf(-12.0, -5.0, clampf(1.0 - d / 12.5, 0.1, 1.0)), 1.0)
	else:
		var f := clampf(1.0 - d / 11.5, 0.18, 1.0)
		g.concuss_timer = maxf(g.concuss_timer, lerpf(1.6, 4.4, f) * g.perks.daze())
		g.concuss_flash_timer = maxf(g.concuss_flash_timer, lerpf(0.28, 0.52, f) * g.perks.daze())
		g._play_sound("mw3_equip_shellshock_ring", lerpf(-13.0, -5.0, f), 1.0)
	g.tally.dazed_by_enemy()


# ---- A bolt or semtex on somebody

# Thrown or shot here, by the player (by = null) or a bot. Whoever it hangs on reads it on the screen.
func stuck(on, by = null, on_player := false) -> void:
	var side: int = by.team if by else 1
	if on_player:
		if g._are_enemies(side, 1): g._show_stuck()
	elif on and g.online and on.alive and g._are_enemies(side, on.team):
		var seat: int = g.online.peers[on.slot]
		if not g.online.ai.has(seat): _send(seat, STUCK, [g.online.peers[by.slot] if by else g.online.me])


# ---- Online

func receive(from: int, e: Array) -> void:
	var sender = g.online.peer(from)
	if sender == null:
		return
	var id := int(e[4])
	match int(e[3]):
		BROKEN:
			if int(e[2]) == g.online.me and g._are_enemies(1, sender.team):
				for item in g.active_equipment:
					if item.get("online_id", -1) == id and item.key in PLANTABLE:
						g._destroy_equipment_by_node(item.node)
						return
			return
		STUCK:
			# The computer that moves the bots speaks for them too.
			var by = g.online.peer(id) if id == from or (from == g.online.driver and g.online.ai.has(id)) else null
			if int(e[2]) == g.online.me and by and g._are_enemies(1, by.team): g._show_stuck()
			return
		SHOT:
			if hosting() and mines.has(id) and g._are_enemies(sender.team, mines[id].team): _remove(id, true)
			return
	# The rest is about a bot, and only the computer that moves it may say so.
	var seat := int(e[2])
	if from != g.online.driver or seat == g.online.me or not g.online.ai.has(seat):
		return
	var bot = g.online.peer(seat)
	match int(e[3]):
		PLANTED:
			if mines.has(id):
				mines[id].heard = 0.0
			elif mines.size() < LIMIT * 2 and not is_broken(id):
				_place(id, bot, Vector3(e[5], e[6], e[7]) * 0.01, float(e[8]) * 0.001)
		GONE:
			if mines.has(id): _go(id, int(e[5]) == 1)
		DAZED:
			if id in [7, 11]: daze_player("flash" if id == 7 else "concussion", Vector3(e[5], e[6], e[7]) * 0.01, bot.team)


# Another player or bot sits there now.
func forget(slot: int) -> void:
	for id in mines.keys():
		if mines[id].slot == slot: _go(id, false)
