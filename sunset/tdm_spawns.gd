extends RefCounted

# BO2 mp_nuketown_2020.d3dbsp, original xyz in inches and yaw in degrees.
const RESPAWNS := [
	Vector4(-1615.31, 1179.21, -24.0, 316.9),
	Vector4(-1140.3, 778.9, -24.0, 17.0),
	Vector4(-1952.4, 534.0, -24.0, 1.00179e-05),
	Vector4(-921.3, 683.8, -20.0, 290.0),
	Vector4(-728.6, 514.15, -20.0, 329.0),
	Vector4(-990.3, 84.6, -20.0, 25.0),
	Vector4(-951.0, 9.5, -20.0, 340.0),
	Vector4(1911.8, 681.7, -28.0, 220.0),
	Vector4(2070.6, 168.3, -28.0, 175.8),
	Vector4(1414.7, 1104.7, -20.0, 254.4),
	Vector4(1028.95, 445.65, -20.0, 235.0),
	Vector4(1058.1, 169.4, -20.0, 154.0),
	Vector4(791.52, 351.7, -20.0, 228.5),
	Vector4(-994.7, 494.8, -20.0, 340.0),
	Vector4(921.6, 796.8, -20.0, 149.2),
	Vector4(948.3, 742.1, -20.0, 230.0),
	Vector4(1684.6, 718.1, -28.0, 180.0),
	Vector4(-1682.0, 556.0, -24.0, 340.0),
	Vector4(-1761.3, 844.7, -24.0, 357.0),
	Vector4(-2037.3, 350.5, -24.0, 324.4),
	Vector4(-1051.7, 369.4, -20.0, 265.0),
	Vector4(-1394.8, 2.6, -20.0, 1.00179e-05),
	Vector4(-1771.73, 107.63, -24.0, 34.7),
	Vector4(-721.69, 348.76, -20.0, 14.4),
	Vector4(-920.2, 296.2, -20.0, 326.9),
	Vector4(-693.2, 239.2, -20.0, 326.9),
	Vector4(693.5, -198.2, -20.0, 132.0),
	Vector4(-711.1, -242.37, -20.0, 57.0),
	Vector4(796.0, -6.1, -28.0, 200.0),
	Vector4(1158.2, 90.2, -20.0, 221.2),
	Vector4(1439.4, 499.3, -20.0, 241.0),
	Vector4(599.48, 957.29, -26.5, 243.8),
	Vector4(-594.4, 884.3, -20.0, 300.0),
	Vector4(1014.78, 501.29, -20.0, 158.6),
]

const ALLIES := [
	Vector4(1669.4, 212.0, -28.0, 197.3),
	Vector4(1748.4, 360.7, -28.0, 214.3),
	Vector4(1600.3, 458.0, -28.0, 197.3),
	Vector4(1812.6, 180.0, -28.0, 197.3),
	Vector4(1819.7, 272.9, -28.0, 197.3),
	Vector4(1759.4, 468.0, -28.0, 197.3),
	Vector4(1974.0, 176.0, -28.0, 177.3),
	Vector4(1834.4, 609.4, -28.0, 217.3),
	Vector4(1688.0, 572.2, -28.0, 227.3),
]

const AXIS := [
	Vector4(-1818.0, 554.0, -24.0, 340.0),
	Vector4(-1868.4, 153.0, -24.0, 25.0),
	Vector4(-1930.0, 264.0, -24.0, 340.0),
	Vector4(-1812.0, 326.0, -24.0, 340.0),
	Vector4(-1520.0, 488.0, -24.0, 340.0),
	Vector4(-1712.0, 346.0, -24.0, 340.0),
	Vector4(-1656.0, 466.0, -24.0, 340.0),
	Vector4(-1766.3, 226.5, -24.0, 3.00001),
	Vector4(-1760.0, 448.0, -24.0, 340.0),
]


const INCH := 0.0254
var starts := {1: [], 2: []}
var points: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
# Nuketown's starting ends are opposite along X. This state only changes
# respawn preference, never team membership, live positions or flag ownership.
var allies_end := 1
var pressure := [0.0, 0.0, 0.0]
var cooldown := 0.0
var armed := [false, true, true]

func home_flag(team: int) -> int:
	return 2 if (team == 1) == (allies_end > 0) else 0


# Custom thresholds on top of BO2 near-team weighting. Require a sustained
# majority of the roster, so one survivor cannot flip a six-player side.
# Team Deathmatch is content with half of it, but at least two where there are two.
func update_control(positions: Array, sizes: Array, flags: Array, delta: float) -> bool:
	cooldown = maxf(0.0, cooldown - delta)
	var dom := not flags.is_empty()
	var pushing := [false, false, false]
	for team in [1, 2]:
		var direction := -allies_end if team == 1 else allies_end
		var depth := 21.0
		if dom:
			var far_flag: Dictionary = flags[home_flag(3-team)]
			depth = absf(far_flag.pos.x) - (1.5 if far_flag.owner == 3-team else 6.0)
		var count := 0
		for pos: Vector3 in positions[team]:
			if direction * pos.x >= depth:
				count += 1
		pushing[team] = count * 2 > sizes[team] if dom else count * 2 >= sizes[team] and count >= mini(2, maxi(1, sizes[team]))
		if not pushing[team]:
			armed[team] = true
		if cooldown <= 0 and armed[team] and pushing[team]:
			pressure[team] += delta
		else:
			pressure[team] = 0.0
	# A complete exchange of territory can be recognized immediately in TDM.
	var exchanged: bool = not dom and pushing[1] and pushing[2] and armed[1] and armed[2]
	if cooldown > 0 or (not exchanged and maxf(pressure[1],pressure[2]) < (2.0 if dom else 0.8)):
		return false
	allies_end *= -1
	cooldown = 6.0 if dom else 4.0
	for team in [1,2]:
		pressure[team] = 0.0
		# Defenders still standing at the old home must regroup before
		# their presence there can count as another push.
		armed[team] = pushing[team]
	return true


const Dom = preload("res://sunset/dom_points.gd")

func _init(domination := false) -> void:
	for team in [1, 2]:
		var raw_starts := ALLIES if team == 1 else AXIS
		if domination:
			raw_starts = Dom.ALLIES if team == 1 else Dom.AXIS
		for raw in raw_starts:
			starts[team].append(_point(raw, -1))
		starts[team].shuffle()
	if domination:
		for zone in [0, 1, 2]:
			var pool: Array = [Dom.FLAG_A, Dom.SHARED, Dom.FLAG_C][zone]
			for raw in pool:
				var point := _point(raw, points.size())
				point.zone = zone
				points.append(point)
	else:
		for raw in RESPAWNS:
			points.append(_point(raw, points.size()))

# Where this many people of a team begin, never closer to each other than SPACE. The same list on every computer.
const SPACE := 1.1

func grid(team: int, people: int) -> Array:
	var order := func(a, b): return a.pos < b.pos
	var side := 1.0 if team == 1 else -1.0
	var first: Array = starts[team].filter(func(p): return p.valid)
	var more: Array = points.filter(func(p): return p.valid and p.pos.x * side > 21.0)
	first.sort_custom(order)
	more.sort_custom(order)
	var found := []
	for point in first + more:
		if found.size() < people and not found.any(func(p): return p.pos.distance_to(point.pos) < SPACE): found.append(point)
	return found


func _point(raw: Vector4, idx: int) -> Dictionary:
	return {"idx": idx, "pos": Vector3(raw.x, raw.z - 36.0, -raw.y) * INCH,
		"yaw": deg_to_rad(raw.w - 90.0), "valid": true}

func verify(space: PhysicsDirectSpaceState3D) -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = cap
	query.collision_mask = 1
	for point in points + starts[1] + starts[2]:
		var origin: Vector3 = point.pos
		point.valid = false
		# Keep original XY unless a prop or wall blocks the standing capsule.
		for attempt in 33:
			var ring := ceili(attempt / 8.0)
			var angle := float(point.yaw) + (attempt - 1) * PI / 4.0
			var p := origin + Vector3.FORWARD.rotated(Vector3.UP, angle) * ring * 0.5
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 1.5, 1)
			var floor_hit := space.intersect_ray(ray)
			if floor_hit.is_empty() or floor_hit.normal.y < 0.75:
				continue
			var foot: Vector3 = floor_hit.position + Vector3.UP * 0.04
			query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.91)
			if space.intersect_shape(query, 1).is_empty():
				point.pos = foot
				point.valid = true
				break

func record_death(team: int, pos: Vector3, now: float) -> void:
	deaths.push_front({"team": team, "pos": pos, "time": now})
	if deaths.size() > 7:
		deaths.pop_back()

# BO2 _spawnlogic::getspawnpoint_nearteam, with Nuketown's local influence radii.
func choose(team: int, last: int, who: Node3D, friends: Array[Node3D], enemies: Array[Node3D],
		grenades: Array, now: float, flags: Array = []) -> Dictionary:
	var space := who.get_world_3d().direct_space_state
	var tied: Array[Dictionary] = []
	var top := -INF
	for point in points:
		if not point.valid:
			continue
		var pos: Vector3 = point.pos
		var total := 0.0
		var score := -50000.0 if point.idx == last else 0.0
		var side := allies_end if team == 1 else -allies_end
		var owned_end := pos.x * side > 0.0
		if flags.is_empty():
			if owned_end:
				score += 5200.0
		else:
			# Shared locations can take over if the preferred flag pool is exposed.
			var zone: int = point.zone
			if owned_end:
				score += 6500.0
			if zone == home_flag(team):
				score += 1800.0
			if zone != 1:
				var flag: Dictionary = flags[zone]
				if flag.owner == team:
					score += 600.0 if flag.contested or flag.progress > 0.0 else 2500.0
				elif flag.owner != 0:
					score -= 2500.0
		var exposed := false
		for other in friends + enemies:
			var diff: Vector3 = other.global_position - pos
			diff.y = 0.0
			var dist := diff.length() / INCH
			if dist < 36.0:
				score -= 1000000.0
			if other in friends:
				total -= 2.0 * dist
				score += 20.0 * maxf(0.0, 1.0 - dist / 700.0)
				continue
			# Safety outranks the preferred end or an owned objective.
			if dist * INCH < 8.0:
				score -= 200000.0
			total += dist
			score -= 150.0 * maxf(0.0, 1.0 - dist / 1600.0)
			if point.get("previous") == other:
				var age: float = now - point.time
				score -= 5000.0 * maxf(0.0, 1.0 - age / 10.0) * maxf(0.0, 1.0 - dist * dist / 1048576.0)
			if exposed:
				continue
			var eye := Vector3.UP * 1.27
			var ray := PhysicsRayQueryParameters3D.create(other.global_position + eye, pos + eye, 1)
			if space.intersect_ray(ray).is_empty():
				exposed = true
				score -= 100000.0
		score += total / maxi(1, friends.size() + enemies.size())
		for death in deaths:
			if death.team == team and now - death.time < 8.0:
				score -= 100.0 * pow(maxf(0.0, 1.0 - pos.distance_to(death.pos) / (1300.0 * INCH)), 2)
		for grenade in grenades:
			var node: Node3D = grenade.node
			if is_instance_valid(node) and pos.distance_to(node.global_position) < 250.0 * INCH:
				score -= 100000.0
		if score > top:
			tied.clear()
			top = score
		if score == top:
			tied.append(point)
	if tied.is_empty():
		return {}
	var best: Dictionary = tied.pick_random()
	best.previous = who
	best.time = now
	return best
