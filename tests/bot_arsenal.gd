extends SceneTree
# A full match of bots using the whole weapon list. Reports what killed whom.
# godot --script tests/bot_arsenal.gd [-- tdm|ffa|dom seconds [pictures]]
const C = preload("res://sunset/loadout.gd")
var g

func _initialize(): run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args else "tdm"
	var seconds := float(args[1]) if args.size() > 1 else 60.0
	C.game_mode = mode
	C.bot_count = 11
	C.bots_start_enabled = true
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 30: await physics_frame
	g.prematch_class_picked = true
	g.prematch_active = false
	g.picker.hide()
	g.actor.position = Vector3(0, -30, 0)
	g.score_limit = 9999
	if g.bot_vm: g.bot_vm.set_field(g.mode_ent_id, "score_limit", 9999)
	var carried := {}
	var kills := {}
	var deaths := {}
	var most := 0
	var worst := 0
	var begun: float = g.record_time
	var seen := {}
	while g.record_time - begun < seconds and g.match_winner.is_empty():
		var from := Time.get_ticks_usec()
		await physics_frame
		worst = maxi(worst, Time.get_ticks_usec() - from)
		g.player_hp = 100
		g.actor.position = Vector3(40, 30, 40); g.actor.velocity = Vector3.ZERO
		most = maxi(most, g.drops.items.size())
		for b in g.bots:
			if b.alive: carried[g.REPLAY_WEAPONS[b.replay_gun].key] = true
		for entry in g.killfeed.rows:
			var id: int = entry.panel.get_instance_id()
			if seen.has(id): continue
			seen[id] = true
			var tag: String = entry.cause
			kills[tag] = kills.get(tag, 0) + 1
	var total := 0
	for b in g.bots: total += b.deaths
	var tags := kills.keys(); tags.sort_custom(func(a, b): return kills[a] > kills[b])
	print("MATCH ", mode, " deaths ", total, " weapons carried ", carried.size(), " most on the ground ", most, " worst frame ms ", worst / 1000, " winner '", g.match_winner, "'")
	print("KILLS ", tags.map(func(t): return "%s %d" % [t, kills[t]]))
	print("SCORES ", g.bots.map(func(b): return "%d/%d" % [b.kills, b.deaths]))
	print("MEMORY video ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576), " MB, ", g.warm_models.size(), " models")
	assert(total > 10 and carried.size() >= 9)
	assert(most <= 20)
	if "pictures" in args:
		var eye := Camera3D.new(); g.add_child(eye); eye.make_current(); eye.fov = 45
		for k in mini(4, g.drops.items.size()):
			var at: Vector3 = g.drops.items[-1 - k].node.position
			eye.look_at_from_position(at + Vector3(1.1, 1.0, 0.9), at)
			for i in 3: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/match/arsenal_%d.png" % k)
	print("PASS bot arsenal")
	quit()
