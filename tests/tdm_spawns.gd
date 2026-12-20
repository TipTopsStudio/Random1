extends SceneTree
const Config = preload("res://sunset/loadout.gd")

func _initialize():
	call_deferred("run")

func run():
	Config.bot_count = 10
	Config.game_mode = "tdm"
	var game = load("res://sunset/play.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in 5:
		await physics_frame
	var t = game.team_spawns
	print("valid starts and respawns ", t.starts[1].filter(func(s): return s.valid).size(), " ", t.starts[2].filter(func(s): return s.valid).size(), " ", t.points.filter(func(s): return s.valid).size())
	assert(game.bots.size() == 10)
	assert(game.actor.position.x > 35)
	var used = [game.actor.position]
	for bot in game.bots:
		assert(bot.body.position.x * (1 if bot.team == 1 else -1) > 35)
		assert(not used.any(func(p): return p.distance_to(bot.body.position) < 0.85))
		used.append(bot.body.position)
		if bot.team == 1:
			assert(bot.nametag.font_size == 48)
		var point = game._pick_respawn(-1, bot)
		assert(point.valid and point.idx >= 0 and point.idx < 34)
		assert(point.pos.x * (1 if bot.team == 1 else -1) > 0.0)
	game.reset_player(false)
	assert(game.player_last_spawn >= 0)
	assert(game.actor.position.x > 0)
	for bot in game.bots:
		bot.body.position.x *= -1
	game.reset_player(false)
	assert(game.actor.position.x < 0, "Respawns should follow changed map control")
	var moved := 0
	for point in t.points:
		assert(point.valid)
		var raw = t.RESPAWNS[point.idx]
		if Vector2(point.pos.x, point.pos.z).distance_to(Vector2(raw.x, -raw.y) * 0.0254) > 0.01:
			moved += 1
	print("PASS TDM including side swap, adjusted respawns ", moved)
	game.free()
	for mode in ["ffa", "dom"]:
		Config.game_mode = mode
		Config.bot_count = 2
		game = load("res://sunset/play.tscn").instantiate()
		root.add_child(game)
		for i in 5:
			await physics_frame
		if mode == "ffa":
			assert(game.ffa_spawns.size() == 32)
		else:
			assert(game.team_spawns.points.size() == 37)
			assert(game.team_spawns.points.all(func(point): return point.valid))
			assert(game.dom_flags.size() == 3)
			assert(game.actor.position.x > 30 and game.bots[0].body.position.x < -30)
			for flag in game.dom_flags:
				assert(flag.models.size() == 3 and flag.models[0].visible)
			assert(game.bots[0].objective == 0 and game.bots[1].objective == 2)
		game.reset_player(false)
		assert(game.player_last_spawn >= 0)
		game.free()
	print("PASS FFA and Domination")
	quit()
