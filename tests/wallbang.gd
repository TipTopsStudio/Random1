extends "res://tests/attachment_effects.gd"
# Bullets through the walls of the map and through several people, for players, bots and the server.
const Path = preload("res://sunset/bullet_path.gd")
const Round = preload("res://sunset/online_round.gd")

func run():
	shots = DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 5
	C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g._begin_prematch()
	g.prematch_timer = 0.01
	await frames(60)
	g.set_physics_process(false)
	g.set_process(false)
	for b in g.bots: away(b)
	await physics_frame
	await map_walls()
	await people()
	await bots()
	server()
	print("PASS ALL WALLBANG")
	quit()

func away(b):
	b.body.position = Vector3(300 + b.slot * 5, 50, 300)

func put(b, at: Vector3):
	b.alive = true; b.hp = 100; b.veryhurt = false
	b.body.visible = true; b.visual.visible = true
	b.body.collision_layer = g.ENEMY_MASK
	b.body.position = at

# Walls that a person could stand on both sides of, by material.
func find_walls() -> Dictionary:
	var space = g.get_world_3d().direct_space_state
	var none: Array[RID] = g.player_clip_rids
	var mesh: Mesh = null
	for n in [g.get_node("Neighborhood")] + g.get_node("Neighborhood").find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D: mesh = n.mesh
	var out := {"house": [], "garage": [], "concrete": [], "brick": []}
	seed(7)
	for i in 6000:
		var a := Vector3(randf_range(-29, 29), randf_range(-0.6, 0.4), randf_range(-27, 8))
		var dir := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		var faces := []
		if not Path._next(space, a, dir, 30.0, none, faces) or not faces[0].front: continue
		var wall: Dictionary = faces[0].collider.shape_owner_get_shape(0, 0).get_meta("wall")
		if wall.ends.size() != mesh.get_surface_count(): continue
		var depth: float = Path._depth(space, a, dir, 30.0, none, faces, 0)
		var title := mesh.surface_get_material(wall.ends.bsearch(faces[0].face_index, false)).resource_name
		var kind := "house" if "vinylsiding" in title or "wallpaper" in title else "garage" if "garage_door" in title else "concrete" if "concrete_base" in title else "brick" if "brick_red" in title else ""
		if kind.is_empty() or dir.dot(-faces[0].normal) < 0.9 or faces[0].dist < 1.0: continue
		var far: Vector3 = faces[0].position + dir * (depth + 1.2)
		# room for a person behind it
		var room := PhysicsRayQueryParameters3D.create(faces[0].position + dir * (depth + 0.02), far + dir * 0.6, 1)
		if depth > 1.0 or (depth > 0.0 and not space.intersect_ray(room).is_empty()): continue
		out[kind].append({"from": faces[0].position - dir * 0.9, "dir": dir, "far": far, "depth": depth})
	return out

func shoot_at(b, w: Dictionary) -> int:
	put(b, w.far - Vector3.UP * 1.2)
	await physics_frame
	await physics_frame
	g._trace_bullet(w.from, w.dir)
	var lost: int = 100 - b.hp
	away(b)
	return lost

func map_walls():
	var walls := find_walls()
	for kind in walls: print(kind, " ", walls[kind].size())
	assert(walls.house.size() > 20 and walls.garage.size() > 3)
	var enemy = g.bots.filter(func(x): return x.team != 1)[0]
	for gun in ["an94", "ump45", "lsat", "dsr50", "r870"]:
		await equip(gun, [])
		var through := 0
		for w in walls.house.slice(0, 20):
			if await shoot_at(enemy, w) > 0: through += 1
		print(gun, " through ", through, " of 20 house walls")
		assert(through >= 17, gun)
	await equip("an94", [])
	for w in walls.garage.slice(0, 4): assert(await shoot_at(enemy, w) > 0, "garage door %s" % w)
	# Force: full in the open, less behind a wall, more with full metal jacket.
	var w: Dictionary = walls.house.filter(func(x): return x.depth > 0.15 and x.depth < 0.3)[0]
	var behind := await shoot_at(enemy, w)
	await equip("an94", ["fmj"])
	var jacket := await shoot_at(enemy, w)
	var open := await shoot_at(enemy, {"from": w.from + Vector3.UP * 60, "dir": w.dir, "far": w.far + Vector3.UP * 60})
	print("AN-94 damage: open ", open, " wall ", behind, " wall with FMJ ", jacket)
	assert(behind > 0 and behind < jacket and jacket < open)
	# The ground holds everything.
	await equip("dsr50", ["fmj"])
	var path := Path.follow(g.get_world_3d().direct_space_state, Vector3(0, 3, 6), Vector3.DOWN, 50.0, g.ENEMY_MASK, 0, g.player_clip_rids, [99.0, 1.0])
	assert(path.size() > 0 and path[-1].kind == "in", "ground %s" % [path])
	var stones: Array = walls.concrete + walls.brick
	await equip("ump45", [])
	var stopped := 0
	var thick: Array = stones.filter(func(x): return x.depth > 0.15)
	for s in thick.slice(0, 8): if await shoot_at(enemy, s) == 0: stopped += 1
	assert(stopped == mini(8, thick.size()), "an SMG stays in concrete: %d of %d" % [stopped, thick.size()])
	if shots:
		await equip("an94", [])
		g.cam.global_position = w.from
		g.cam.look_at(w.from + w.dir)
		g._trace_bullet(w.from, (w.dir + Vector3(0.08, 0.05, 0)).normalized())
		await picture("wall_in")
		g.cam.global_position = w.far
		g.cam.look_at(w.from)
		await picture("wall_out")
	print("PASS walls of the map")

func people():
	var foes: Array = g.bots.filter(func(x): return x.team != 1)
	var friend = g.bots.filter(func(x): return x.team == 1)[0]
	var base := Vector3(0, 60, 0)
	var eye_at := base + Vector3.UP * 1.25
	g.actor.position = base + Vector3(0, 0, 3)
	g.tally.counting = false
	for gun in ["dsr50", "an94", "ump45", "deagle"]:
		if gun == "deagle": g.active_weapon = 1
		else: await equip(gun, [])
		put(friend, base + Vector3(0, 0, -2))
		for i in 2: put(foes[i], base + Vector3(0, 0, -4 - i * 2))
		await physics_frame
		await physics_frame
		g.medal_queue.clear()
		g._trace_bullet(eye_at, Vector3.FORWARD)
		print(gun, " lost ", foes.slice(0, 2).map(func(b): return 100 - b.hp))
		assert(foes[0].hp < 100 and foes[1].hp < 100, gun)
		assert(friend.hp == 100, "friends are not hurt")
		if gun == "dsr50":
			assert(not foes[0].alive and not foes[1].alive)
			assert(g.medal_queue.filter(func(m): return m.title == "COLLATERAL").size() == 1, str(g.medal_queue))
		else: assert(foes[1].hp >= foes[0].hp, "weaker behind somebody")
		assert(gun == "dsr50" or not g.medal_queue.any(func(m): return m.title == "COLLATERAL"))
	g.active_weapon = 0
	# Two bullets for two kills are no collateral.
	await equip("dsr50", [])
	away(friend)
	g.medal_queue.clear()
	for i in 2:
		g.tally.clock += 1.0
		put(foes[0], base + Vector3(0, 0, -4))
		put(foes[1], base + Vector3(20, 0, -4))
		await physics_frame
		await physics_frame
		g._trace_bullet(eye_at, Vector3.FORWARD)
		assert(not foes[0].alive)
	assert(not g.medal_queue.any(func(m): return m.title == "COLLATERAL"))
	# One bullet breaks every pane on its way.
	var panes: Array = g.windows_list.filter(func(p): return not p.broken)
	var space = g.get_world_3d().direct_space_state
	var broke := 0
	for p in panes.slice(0, 6):
		for dir in [Vector3.RIGHT, Vector3.BACK]:
			g._trace_bullet(p.center - dir * 0.4, dir)
		if p.broken: broke += 1
	assert(broke >= 5, "panes %d" % broke)
	for b in g.bots: away(b)
	print("PASS one bullet through several people")

func bots():
	var foes: Array = g.bots.filter(func(x): return x.team != 1)
	var friends: Array = g.bots.filter(func(x): return x.team == 1)
	var shooter = foes[0]
	var base := Vector3(0, 80, 0)
	shooter.weapon = "dsr50"
	shooter.spread_deg = 0.0
	for i in 2:
		put(shooter, base)
		put(friends[0], base + Vector3(0, 0, -5))
		put(friends[1], base + Vector3(0, 0, -7))
		g.actor.position = base + Vector3(0, 0, -9) if i == 0 else Vector3(0, 200, 0)
		g.player_dead = false
		g.player_hp = 100
		shooter.target_bot = friends[0]
		await physics_frame
		await physics_frame
		g._bot_fire_raycast(shooter, 30)
		assert(friends[0].hp < 100 and friends[1].hp < 100, "a bot's bullet goes on: %d %d" % [friends[0].hp, friends[1].hp])
		assert((g.player_hp < 100) == (i == 0), "and reaches the player %d" % g.player_hp)
	print("PASS bots")

func server():
	var clients := {}
	for i in range(1, 5): clients[i] = {"nickname": "P%d" % i, "ws": WebSocketPeer.new()}
	var r = Round.new({"ids": [1, 2, 3, 4], "mode": "ffa", "level": 0}, clients, 0)
	r.phase = "play"
	r.loaded[1] = true
	r.receive(1, "[1,0]", 1000)
	for v in [1, 2, 3]: r.receive(1, JSON.stringify([2, 0, v, 0, 120, 0, 0]), 1002)
	assert(r.rows[0][2] == 3, "three kills with one shot: %s" % [r.rows])
	r = Round.new({"ids": [1, 2, 3, 4], "mode": "chamber", "private": true, "level": 0}, clients, 0)
	r.phase = "play"
	r.loaded[1] = true
	r.rows[0][8] = 1
	r.receive(1, "[1,0]", 1000)
	for v in [1, 2]: r.receive(1, JSON.stringify([2, 0, v, 0, 100, 0, 0]), 1002)
	assert(r.rows[0][2] == 2, "one bullet, two kills: %s" % [r.rows])
	print("PASS server")
