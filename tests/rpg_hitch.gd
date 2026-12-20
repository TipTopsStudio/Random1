extends SceneTree
# The first rocket of a match must not hold up the picture.
const C = preload("res://sunset/loadout.gd")
func _initialize(): run.call_deferred()
func run():
	C.game_mode = "tdm"
	C.bot_count = 11
	Engine.max_fps = 240
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 5: await physics_frame
	g.prematch_active = false
	g.prematch_class_picked = true
	g.bots_enabled = false
	for i in 700: await process_frame
	var calm := 0.0
	for i in 200:
		var t := Time.get_ticks_usec()
		await process_frame
		calm = maxf(calm, (Time.get_ticks_usec() - t) / 1000.0)
	var bot = g.bots[0]
	var result := []
	for shot in 3:
		var from: Vector3 = g.cam.global_position - g.cam.global_basis.z * 2.0
		var t0 := Time.get_ticks_usec()
		g._spawn_special_projectile("rpg7", bot, from, -g.cam.global_basis.z)
		var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
		var worst := 0.0
		for i in 400:
			var t := Time.get_ticks_usec()
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
			g.player_hp = 100
		result.append([call_ms, worst])
	print("MEASURE calm %.1f ms, then [spawn, longest picture] %s" % [calm, result])
	assert(result[0][0] < 6.0 and result[0][1] < maxf(22.0, calm * 2.0), "the first rocket holds up the game")
	print("PASS RPG HITCH")
	quit()
