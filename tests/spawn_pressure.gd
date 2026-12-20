extends SceneTree
const Config = preload("res://sunset/loadout.gd")
var failures := 0
func _initialize():
	call_deferred("run")

func check(ok: bool, why: String):
	if not ok:
		failures += 1
		if failures < 6: push_error(why)

func arena(mode):
	Config.game_mode = mode
	Config.bot_count = 11
	var game = load("res://sunset/play.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in 5: await physics_frame
	return game

func gap(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x-q.x,p.z-q.z).length()

func run():
	var game = await arena("ffa")
	check(game.bots.size() == 8 and Config.bot_count == 8, "FFA cap")
	var minimum := INF
	var worst_respawn := INF
	for trial in 60:
		game._place_ffa_starts()
		var bodies = [game.actor]
		for b in game.bots:
			for other in bodies:
				minimum = minf(minimum,gap(b.body.position,other.position))
			bodies.append(b.body)
		for b in game.bots:
			var selected = game._pick_respawn(b.last_spawn,b)
			var max_gap := 0.0
			for pt in game.ffa_spawns:
				if not pt.valid: continue
				var near := INF
				for other in bodies:
					if other != b.body:
						near = minf(near,gap(pt.pos,other.position))
				max_gap = maxf(near,max_gap)
			for other in bodies:
				if other != b.body:
					var dist = gap(selected.pos,other.position)
					worst_respawn = minf(worst_respawn,dist)
					check(dist >= minf(14.0,max_gap)-0.001,"Crowded respawn")
			b.body.position = selected.pos
			b.last_spawn = selected.idx
	print("60 starts minimum ",minimum," 480 respawns minimum ",worst_respawn)
	check(minimum > 10.0,"Spawn separation")
	game.free()
	for mode in ["tdm","dom"]:
		game = await arena(mode)
		var sides = game.team_spawns
		var friends = [game.actor]
		var foes = []
		for b in game.bots:
			if b.team == 1: friends.append(b.body)
			else: foes.append(b.body)
		if mode == "dom":
			game.dom_flags[0].owner = 2
			game.dom_flags[2].owner = 1
		for i in 6:
			foes[i].position = Vector3(-46,-1.6,-i*4)
			friends[i].position = Vector3(40,-1.6,-i*4)
		friends[0].position.x = -43
		for i in 30: game._update_spawn_control(0.1)
		check(sides.allies_end == 1,"Lone rusher")
		for i in 4: friends[i].position.x = -26
		for i in 12: game._update_spawn_control(0.1)
		if mode == "dom":
			check(sides.allies_end == 1,"Dom midfield pressure")
			for i in 4: friends[i].position.x = -40
			for i in 23: game._update_spawn_control(0.1)
		check(sides.allies_end == -1,"First flip "+mode)
		for i in 90: game._update_spawn_control(0.1)
		check(sides.allies_end == -1,"No oscillation "+mode)
		var moved = game._pick_respawn(-1,game.bots[0])
		print(mode," displaced team spawn ",moved.pos," new home ",sides.home_flag(2))
		check(moved.pos.x > 0,"Displaced team moved "+mode)
		for i in 6:
			foes[i].position.x = 42
			friends[i].position.x = -45
		for i in 15: game._update_spawn_control(0.1)
		for i in 4: foes[i].position.x = -42
		for i in 25: game._update_spawn_control(0.1)
		check(sides.allies_end == 1,"Flip back "+mode)
		var back = game._pick_respawn(-1,null)
		print(mode," reverse spawn ",back.pos)
		check(back.pos.x > 0, "Reverse location "+mode)
		game.free()
	print("Spawn failures ",failures)
	quit(1 if failures else 0)
