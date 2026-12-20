extends SceneTree
# Everything somebody can do for the first time in a match. None of it may hold up the picture.
# Run it with an empty APPDATA folder to see what a new computer sees.
const C = preload("res://sunset/loadout.gd")
const LIMIT := 34.0 # ms above the calm match
var g
var calm := 0.0
var bad := []

func _initialize(): run.call_deferred()

var log_all := false

func longest(n: int) -> float:
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		if log_all and Time.get_ticks_usec() - t > 40000: print("MEASURE countdown picture %d %.0f ms, %s %s" % [i, (Time.get_ticks_usec() - t) / 1000.0, g.warm_models.keys().slice(-2), g.pending_models])
		if not g.player_dead: g.player_hp = 100
	return worst

func does(called: String, act: Callable, frames := 40):
	var t := Time.get_ticks_usec()
	act.call()
	var own := (Time.get_ticks_usec() - t) / 1000.0
	var worst := await longest(frames)
	if maxf(own, worst) > 12.0: print("MEASURE %-28s call %.1f ms, longest picture %.1f ms" % [called, own, worst])
	if maxf(own, worst) > calm + LIMIT: bad.append(called)

func enemy(i := 0):
	return g.bots.filter(func(b): return b.alive and g._are_enemies(1, b.team))[i]

func run():
	C.game_mode = "tdm"
	C.bot_count = 11
	Engine.max_fps = 240
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 5: await physics_frame
	var start := await longest(60)
	g._begin_prematch()
	g.prematch_timer = 5.0
	g._prepare_actions()
	log_all = true
	var count := await longest(700)
	log_all = false
	g.prematch_active = false
	g.prematch_class_picked = true
	g._dismiss_picker()
	while not g.pending_models.is_empty(): await process_frame
	await longest(240)
	calm = await longest(200)
	print("MEASURE first pictures %.1f, countdown %.1f, calm %.1f ms" % [start, count, calm])
	var away: Vector3 = g.cam.global_position - g.cam.global_basis.z * 7.0
	for key in ["rpg7", "crossbow", "bknife"]:
		await does("fly " + key, func(): g._spawn_special_projectile(key, enemy(), g.cam.global_position - g.cam.global_basis.z, -g.cam.global_basis.z), 120)
	for kind in ["grenade", "rpg7", "crossbow"]: await does("blast " + kind, func(): g._blast_visual(away, kind))
	await does("emp", func(): g._spawn_emp_blast(away))
	await does("streak blast", func(): g._streak_blast(away, false))
	for kind in ["frag", "flash", "concussion"]: await does("bot throws " + kind, func(): g._spawn_bot_grenade(g.cam.global_position, away, enemy(), kind))
	await does("bot claymore", func(): g.gear.plant(enemy(), away))
	await does("fire", func(): g._fire())
	await does("reload", func(): g._start_reload(), 120)
	await does("swap", func(): g._start_weapon_switch(), 160)
	for slot in ["lethal", "tactical"]: await does("use " + slot, func(): g._start_equip_use(slot), 200)
	await does("knife", func(): g._start_player_melee(), 160)
	await does("window", func(): g._shatter_window(0))
	await does("car", func(): g._explode_car(0), 80)
	await does("blood", func(): g._spawn_blood_burst(away, Vector3.UP, true, true))
	for wanted in ["kill", "second kill"]: await does(wanted, func(): g._damage_bot(enemy(), 999, true, null, Vector3.FORWARD, 4.0, g.actor.position, true), 90)
	await does("kill by explosion", func(): g._damage_bot(enemy(), 999, false, null, Vector3.UP, 9.0, away, false, "frag"), 90)
	await does("bot knife", func(): g._bot_swing(enemy()))
	for key in ["uav", "lightning", "swarm", "moab"]:
		g.streak_ready[key] = true
		await does("device " + key, func(): g._activate_killstreak(key), 420 if key != "lightning" else 300)
		if key == "lightning":
			await does("strike", func():
				g.ls_targets.assign([away, away + Vector3(3, 0, 0), away + Vector3(6, 0, 0)])
				g._close_lightning_tablet(true), 800)
	await does("moab blast", func(): g._detonate_moab(), 120)
	while g.bots.all(func(b): return not b.alive or not g._are_enemies(1, b.team)): await process_frame
	await does("enemy plane", func(): g.perks.uav_up(enemy()) if g.perks.has_method("uav_up") else g.perks.bot_scored(enemy()))
	await does("pause", func(): g._set_pause_open(true))
	await does("resume", func(): g._set_pause_open(false))
	await does("board", func(): g.board.show())
	g.board.hide()
	for gun in ["RPG-7", "Barrett .50cal", "AK-47", "Striker"]:
		g.drops.spawn(g._held_gun(0).merged({"key": C.get_weapon_def(gun).key}, true), g.actor.position)
		await does("lies there " + gun, func(): pass, 60)
	await longest(600)
	for dead in 2:
		while g.bots.all(func(b): return not b.alive or not g._are_enemies(1, b.team)): await process_frame
		var killer = enemy(dead)
		await does("death %d" % dead, func(): g._start_player_death(killer, "AK-47", false), 60)
		await does("killcam %d" % dead, func(): pass, 500)
		await does("respawn %d" % dead, func(): if g.killcam_active: g._end_killcam_and_respawn(), 60)
		await longest(300)
	print("MEASURE too long: ", bad)
	assert(bad.is_empty(), "something holds up the picture")
	print("PASS NO HITCHES")
	quit()
