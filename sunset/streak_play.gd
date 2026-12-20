extends RefCounted
# Lightning Strike, Swarm and M.O.A.B. in the world. Online the owner's game decides every hit and tells the
# others; they fly the same jets, bombs and drones from the same seed, without doing any damage.

const LIGHTNING := 101 # online prop kinds, after those of bot_gear.gd
const SWARM := 102
const DIVE := 103
const BLAST := 104
const MOAB := 105
const MOAB_BLAST := 106

const DRONES := 18
const SWARM_TIME := 45.0
const MOAB_TIME := 10.0
const TELL := 2.5
const FOE := Color(1.0, 0.42, 0.36)
const PAL := Color(0.42, 0.84, 1.0)
const ME := -1

var g
var jets := []
var bombs := []
var swarms := {} # bot slot of the owner, or ME: {seed, left, flown, next, wait, drones}
var moabs := {} # bot slot of another owner: {left, sec}
var told := 0.0
var scenes := {}


func _init(game) -> void:
	g = game


func _model(file: String, size: float) -> Node3D:
	if not scenes.has(file):
		var path := "res://sunset/cast/streaks/%s.glb" % file
		scenes[file] = load(path) if ResourceLoader.exists(path) else null
	var model: Node3D = scenes[file].instantiate() if scenes[file] else Node3D.new()
	model.scale = Vector3.ONE * size
	return model


func _light(parent: Node3D, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)
	return light


func _bot(slot: int):
	return null if slot == ME else g.bots[slot]


func _announce(slot: int, what: String) -> void:
	if slot == ME: return
	var bot = _bot(slot)
	var foe: bool = g._are_enemies(1, bot.team)
	g.score_popup_label.text = ("ENEMY " if foe else "FRIENDLY ") + what + " INBOUND"
	g.score_popup_timer = 2.8
	g._push_killfeed("%s   •   %s" % [bot.bot_name, what], FOE if foe else PAL)


# ---- Lightning Strike

func lightning(targets: Array, number: int, slot := ME) -> void:
	g._play_sound("bo2_streaks_lightning_start", -2.5, 1.0)
	_announce(slot, "LIGHTNING STRIKE")
	if slot == ME:
		var flat := []
		for at: Vector3 in targets: flat.append_array([roundi(at.x * 100), roundi(at.z * 100)])
		_send(number, LIGHTNING, flat)
	for i in targets.size():
		var at: Vector3 = targets[i]
		var angle := deg_to_rad(-35.0 + i * 18.0)
		var way := Vector3(cos(angle), 0.0, sin(angle))
		var jet := Node3D.new()
		var model := _model("bo2_fa38", 0.032)
		model.rotation.y = PI * 0.5
		jet.add_child(model)
		_light(jet, Color(1.0, 0.52, 0.16), 10.0, 14.0).position = Vector3(0.0, 0.0, 4.5)
		g.add_child(jet)
		var start := Vector3(at.x, 26.0, at.z) - way * 115.0
		jet.global_position = start
		jet.look_at(start + way * 20.0, Vector3.UP)
		jet.visible = false
		jets.append({"node": jet, "slot": slot, "seed": number, "index": i, "dir": way, "target": at,
			"delay": i * 0.85, "dropped": false, "heard": false, "life": 4.2})


# The ground under a point of the map. The same on every computer.
func ground(x: float, z: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 32.0, z), Vector3(x, -10.0, z), 1)
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(query)
	return Vector3(x, hit.position.y if hit else 0.2, z)


func _fly_jets(delta: float) -> void:
	for i in range(jets.size() - 1, -1, -1):
		var jet: Dictionary = jets[i]
		if jet.delay > 0.0:
			jet.delay -= delta
			continue
		var node: Node3D = jet.node
		node.visible = true
		node.global_position += jet.dir * 72.0 * delta
		jet.life -= delta
		var away := Vector2(node.global_position.x - jet.target.x, node.global_position.z - jet.target.z).length()
		if not jet.heard and away < 48.0:
			jet.heard = true
			g._play_sound("bo2_streaks_jet_flyby", -2.5, randf_range(0.95, 1.06))
		if not jet.dropped and away < 22.0:
			jet.dropped = true
			for n in 3: _drop(jet, n)
		if jet.life <= 0.0:
			node.queue_free()
			jets.remove_at(i)


func _drop(jet: Dictionary, n: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([jet.seed, jet.index, n])
	var scatter := Vector3(dice.randf_range(-2.6, 2.6), 0.0, dice.randf_range(-2.6, 2.6))
	var bomb := Node3D.new()
	bomb.add_child(_model("bo2_bomb", 0.032))
	g.add_child(bomb)
	var start: Vector3 = jet.node.global_position + Vector3(0.0, -1.5, 0.0) + scatter * 0.4
	var end: Vector3 = jet.target + scatter
	bomb.global_position = start
	bomb.look_at(end, Vector3.UP)
	bombs.append({"node": bomb, "slot": jet.slot, "vel": (end - start).normalized() * 44.0, "floor": end.y})


func _fall_bombs(delta: float) -> void:
	for i in range(bombs.size() - 1, -1, -1):
		var bomb: Dictionary = bombs[i]
		var node: Node3D = bomb.node
		bomb.vel.y -= g.GRAVITY * 1.4 * delta
		var next: Vector3 = node.global_position + bomb.vel * delta
		var hit := _ray(node.global_position, next)
		if hit.is_empty() and next.y > bomb.floor:
			node.global_position = next
			continue
		node.queue_free()
		bombs.remove_at(i)
		if bomb.slot == ME: _explode(hit.position if hit else next, false, 0)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _explode(at: Vector3, small: bool, number: int) -> void:
	_send(number, BLAST, [roundi(at.x * 100), roundi(at.y * 100), roundi(at.z * 100), int(small)])
	if small: g._detonate_streak_explosion(at, 240.0, 80.0, 6.5, "SWARM")
	else: g._detonate_streak_explosion(at, 260.0, 90.0, 9.5, "LIGHTNING STRIKE")


# ---- Swarm

func swarm(number: int, slot := ME, left := SWARM_TIME, flown := 0.0, next := DRONES) -> void:
	if swarms.has(slot): _clear_swarm(slot)
	var flock := {"seed": number, "left": left, "flown": flown, "next": next - DRONES, "wait": 1.2, "drones": []}
	swarms[slot] = flock
	for i in DRONES: _add_drone(flock)
	g._play_sound("bo2_streaks_swarm_start", -7.0, 1.0)
	g._play_sound("bo2_streaks_hk_launch", -9.5, 1.0)
	_announce(slot, "SWARM")
	if slot == ME: _tell_swarm(flock)


func _tell_swarm(flock: Dictionary) -> void:
	_send(flock.seed, SWARM, [roundi(flock.left * 100), roundi(flock.flown * 100), flock.next])


# Drone number n of a swarm circles in the same place everywhere.
func _add_drone(flock: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([flock.seed, flock.next])
	var drone := Node3D.new()
	var model := _model("bo2_hk_drone", 0.020)
	model.rotation.y = PI * 0.5
	drone.add_child(model)
	_light(drone, Color(1.0, 0.24, 0.14), 2.6, 3.8)
	g.add_child(drone)
	var made := {"node": drone, "number": flock.next, "angle": dice.randf() * TAU, "radius": dice.randf_range(16.0, 38.0),
		"alt": dice.randf_range(17.0, 29.0), "speed": dice.randf_range(0.55, 0.95) * (1.0 if dice.randf() > 0.5 else -1.0),
		"prey": -2, "at": Vector3.ZERO, "trail": 0.0, "late": 0.0}
	flock.next += 1
	drone.global_position = _orbit(made, flock.flown)
	flock.drones.append(made)


func _orbit(drone: Dictionary, flown: float) -> Vector3:
	var a: float = drone.angle + drone.speed * flown
	return Vector3(cos(a) * drone.radius, drone.alt + sin(a * 2.0) * 1.4, sin(a) * drone.radius)


func _clear_swarm(slot: int) -> void:
	for drone in swarms[slot].drones: drone.node.queue_free()
	swarms.erase(slot)


# Where somebody's chest is. The slot of a bot, or ME.
func _chest(slot: int) -> Vector3:
	var body: Node3D = g.actor if slot == ME else g.bots[slot].body
	return body.position + Vector3.UP * 0.9


func _alive(slot: int) -> bool:
	return not g.player_dead and not g.killcam_active if slot == ME else g.bots[slot].alive


func _dive(flock: Dictionary, drone: Dictionary, prey: int) -> void:
	drone.prey = prey
	drone.at = _chest(prey)
	g._play_sound("bo2_streaks_swarm_dive", -10.0, randf_range(0.92, 1.10))
	if flock.left > 0.0: _add_drone(flock)


func _hunt(flock: Dictionary, delta: float) -> void:
	flock.wait -= delta
	if flock.wait > 0.0 or flock.left <= 0.0: return
	flock.wait = randf_range(1.4, 2.2)
	var prey: Array = g.bots.filter(func(b): return b.alive and g._are_enemies(1, b.team) and not g.perks.has(b, "ghost"))
	var idle: Array = flock.drones.filter(func(d): return d.prey == -2)
	if prey.is_empty() or idle.is_empty(): return
	var slot: int = prey.pick_random().slot
	_send(idle[0].number, DIVE, [g.online.peers[slot] if g.online else slot])
	_dive(flock, idle[0], slot)


func _fly_swarms(delta: float) -> void:
	for slot in swarms.keys():
		var flock: Dictionary = swarms[slot]
		flock.left = maxf(0.0, flock.left - delta)
		flock.flown += delta
		if slot == ME: _hunt(flock, delta)
		for drone in flock.drones.duplicate():
			var node: Node3D = drone.node
			if drone.prey != -2:
				_chase(flock, drone, slot, delta)
			elif flock.left <= 0.0:
				node.global_position.y += 18.0 * delta
				if node.global_position.y > 58.0: _remove(flock, drone)
			else:
				var next := _orbit(drone, flock.flown)
				if next.distance_squared_to(node.global_position) > 0.000001: node.look_at(next, Vector3.UP)
				node.global_position = next
		if flock.left <= 0.0 and flock.drones.is_empty(): swarms.erase(slot)


func _remove(flock: Dictionary, drone: Dictionary) -> void:
	drone.node.queue_free()
	flock.drones.erase(drone)


func _chase(flock: Dictionary, drone: Dictionary, slot: int, delta: float) -> void:
	var node: Node3D = drone.node
	if _alive(drone.prey): drone.at = _chest(drone.prey)
	var way: Vector3 = drone.at - node.global_position
	var away := way.length()
	var next: Vector3 = node.global_position + way / maxf(away, 0.001) * 29.0 * delta
	var hit := _ray(node.global_position, next)
	if away < 1.35 or hit:
		if slot == ME:
			var at: Vector3 = hit.position if hit and away >= 1.35 else node.global_position
			var number: int = drone.number
			_remove(flock, drone)
			_explode(at, true, number)
			return
		# Its owner says when it goes off.
		node.hide()
		drone.late += delta
		if drone.late > 1.5: _remove(flock, drone)
		return
	node.look_at(next + way, Vector3.UP)
	drone.trail -= delta
	if drone.trail <= 0.0:
		drone.trail = 0.045
		g._spawn_fx_sprite("__soft_smoke__", node.global_position, Vector3.ZERO, 0.16, 0.50, 0.30, false, 0.0, 1, Color(0.85, 0.86, 0.88, 0.32), true)
	node.global_position = next


# ---- M.O.A.B. of somebody else. The player's own is counted in walk.gd.

func moab_started() -> void:
	_send(0, MOAB, [roundi(g.moab_countdown * 100)])


func moab_blast() -> void:
	_send(0, MOAB_BLAST, [])


func _count_moabs(delta: float) -> void:
	for slot in moabs.keys():
		var bomb: Dictionary = moabs[slot]
		bomb.left -= delta
		if bomb.left < -2.0: # its owner is gone
			moabs.erase(slot)
			continue
		var sec := ceili(bomb.left)
		if sec != bomb.sec and sec >= 1:
			bomb.sec = sec
			if g.moab_countdown <= 0.0: g._moab_cue("bo2_streaks_moab_pulse", -9.0, 1.15 if sec <= 3 else 1.0)
	if g.moab_countdown > 0.0: return
	var left := INF
	for slot in moabs: left = minf(left, moabs[slot].left)
	g.moab_hud_box.visible = not moabs.is_empty() and g.match_winner.is_empty()
	if not moabs.is_empty(): g.moab_hud_num.text = "%.1f" % maxf(0.0, left)


# ---- Every tick, also while the player is dead

func update(delta: float) -> void:
	_fly_jets(delta)
	_fall_bombs(delta)
	_fly_swarms(delta)
	_count_moabs(delta)
	if g.online == null: return
	told -= delta
	if told > 0.0: return
	# Now and then again for players who came in later.
	told = TELL
	if swarms.has(ME) and swarms[ME].left > 0.0: _tell_swarm(swarms[ME])
	if g.moab_countdown > 0.0: moab_started()


# ---- Online

func _send(number: int, kind: int, values: Array) -> void:
	if g.online == null: return
	var text := [8, g.online.lives[g.online.me], number, kind]
	text.append_array(values)
	while text.size() < 10: text.append(0)
	g.online.send(text)


# Another player or bot sits there now.
func forget(slot: int) -> void:
	moabs.erase(slot)
	if swarms.has(slot): swarms[slot].left = 0.0


func receive(from: int, e: Array) -> void:
	var sender = g.online.peer(from)
	if sender == null: return
	var slot: int = sender.slot
	var number := int(e[2])
	match int(e[3]):
		LIGHTNING:
			if jets.size() < 24: lightning(range(3).map(func(i): return ground(e[4 + i * 2] * 0.01, e[5 + i * 2] * 0.01)), number, slot)
		SWARM:
			var left := clampf(e[4] * 0.01, 0.0, SWARM_TIME)
			if not swarms.has(slot) or swarms[slot].seed != number:
				swarm(number, slot, left, clampf(e[5] * 0.01, 0.0, SWARM_TIME), maxi(DRONES, int(e[6])))
			else:
				swarms[slot].left = left
		DIVE:
			if not swarms.has(slot): return
			var prey: int = ME if int(e[4]) == g.online.me else g.online.peers.find(int(e[4]))
			if prey == ME and int(e[4]) != g.online.me: return
			for drone in swarms[slot].drones:
				if drone.number == number and drone.prey == -2:
					_dive(swarms[slot], drone, prey)
					return
		BLAST:
			var at := Vector3(e[4], e[5], e[6]) * 0.01
			if int(e[7]) == 1 and swarms.has(slot):
				for drone in swarms[slot].drones.duplicate():
					if drone.number == number: _remove(swarms[slot], drone)
			elif int(e[7]) == 0:
				for bomb in bombs.duplicate():
					if bomb.slot == slot and bomb.node.global_position.distance_to(at) < 3.0:
						bomb.node.queue_free()
						bombs.erase(bomb)
						break
			if g._are_enemies(1, sender.team): g.tally.boom(at)
			g._streak_blast(at, int(e[7]) == 1)
		MOAB:
			var left := clampf(e[4] * 0.01, 0.0, MOAB_TIME)
			if not moabs.has(slot):
				moabs[slot] = {"left": left, "sec": ceili(left)}
				g._moab_cue("bo2_streaks_moab_pulse", -9.0)
				_announce(slot, "M.O.A.B.")
			elif absf(moabs[slot].left - left) > 0.25:
				moabs[slot].left = left
		MOAB_BLAST:
			moabs.erase(slot)
			g._moab_flash()
