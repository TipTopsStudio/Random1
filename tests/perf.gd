extends SceneTree
# Where the time of a physics tick and of a picture goes, in a full match.
const C = preload("res://sunset/loadout.gd")
func _initialize(): run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	C.game_mode = args[0] if args else "tdm"
	C.bot_count = C.Party.seats(C.game_mode) - 1
	Engine.max_fps = 0
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 5: await physics_frame
	g.prematch_active = false
	g.prematch_class_picked = true
	var stop := Time.get_ticks_msec() + 14000
	var frames := 0
	var ticks0 := Engine.get_physics_frames()
	var t0 := Time.get_ticks_usec()
	var tick := 0.0
	var proc := 0.0
	var draws := 0.0
	var gpu := 0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	while Time.get_ticks_msec() < stop:
		await process_frame
		frames += 1
		g.player_hp = 100
		tick += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var took := (Time.get_ticks_usec() - t0) / 1e6
	print("MEASURE %s fps %.0f ticks/s %.0f tick %.2f ms process %.2f ms draws %.0f gpu %.2f ms nodes %d" % [C.game_mode, frames / took, (Engine.get_physics_frames() - ticks0) / took, tick / frames * 1000, proc / frames * 1000, draws / frames, gpu / frames, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	g.set_physics_process(false)
	var d := 1.0 / 240
	var jobs := {}
	for f in ["_update_weapon_switch", "_update_ads", "_update_cues", "_update_tracers", "_update_fx_particles", "_update_cars", "_update_grenades", "_update_player_equipment", "_update_player_melee", "_update_killstreaks", "_update_scavenger_packs", "_update_bots", "_update_hud", "_update_stance", "_sync_stage"]:
		if g.has_method(f): jobs[f] = Callable(g, f).bind(d) if f != "_sync_stage" else Callable(g, f)
	jobs["perks"] = g.perks.update.bind(d)
	jobs["tally"] = g.tally.update.bind(d)
	jobs["gear"] = g.gear.update.bind(d)
	jobs["record"] = g._record_killcam_frame
	if g.get("hands"): jobs["hands"] = g.hands.record.bind(d)
	jobs["_process"] = g._process.bind(d)
	jobs["cool"] = g.attach.cool_down.bind(d)
	var sums := {}
	for i in 480:
		g.record_time += d
		for k in jobs:
			var t := Time.get_ticks_usec()
			jobs[k].call()
			sums[k] = sums.get(k, 0) + Time.get_ticks_usec() - t
		if i % 4 == 0: await physics_frame
	var keys := sums.keys()
	keys.sort_custom(func(a, b): return sums[a] > sums[b])
	for k in keys.slice(0, 14): print("MEASURE   %s %.0f us" % [k, sums[k] / 480.0])
	print("PASS PERF")
	quit()
