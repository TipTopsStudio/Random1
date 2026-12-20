extends SceneTree
const Config = preload("res://sunset/loadout.gd")
var failures := 0
func check(ok: bool, reason: String):
	if not ok:
		failures += 1
		push_error(reason)

func _initialize():
	call_deferred("run")
func run():
	Config.bot_count = 0
	for key in ["Ballistic Knife","Crossbow","RPG-7"]:
		Config.secondary_weapon = key
		var game = load("res://sunset/play.tscn").instantiate()
		root.add_child(game)
		for i in 120: await process_frame
		if key == "Ballistic Knife":
			game.ammo = 1
			game._fire()
			for i in 260: await process_frame
			check(game.ammo == game._current_mag_size() and not game.reloading, "Primary auto-reload")
			print("primary reload ",game.ammo,"/",game.reserve)
		game.vm_loco = "idle"
		game._start_weapon_switch()
		for i in 110: await process_frame
		var k = game.slot_defs[1].key
		print(k, " ",game.ammo,"/",game.reserve," ",game.view_anim.current_animation)
		var reserve = game.reserve
		check(game.ammo == 1 and not game.reload_prompt_label.visible, key + " loaded HUD")
		var wall = StaticBody3D.new()
		var col = CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		col.shape.size = Vector3(5,5,0.1)
		wall.add_child(col)
		game.add_child(wall)
		wall.global_transform = game.cam.global_transform.translated_local(Vector3(0,0,-4))
		await physics_frame
		game._fire()
		for i in 10: await process_frame
		check(game.ammo == 0 and game.projectiles.is_empty(), key + " wall collision")
		if k == "rpg7":
			check(game.tracers.any(func(t):return t.node is OmniLight3D), "Impact flash")
		elif k == "crossbow":
			check(game.embedded_bolts.size() == 1, "Bolt on wall")
			for i in 65: await process_frame
			check(game.embedded_bolts.size() == 1, "No early blast")
			for i in 25: await process_frame
			check(game.embedded_bolts.is_empty() and game.tracers.any(func(t): return t.node is OmniLight3D), "Delayed blast")
		else:
			check(game.tracers.any(func(t):return t.ttl > 15), key + " embedded")
		print("stuck ", game.tracers.filter(func(t):return t.ttl > 15).size()," fx ",game.tracers.size())
		print("fired ",game.ammo," simulated ",game.projectiles.size())
		for i in (170 if k == "crossbow" else 260): await process_frame
		print("after ",game.ammo,"/",game.reserve," ",game.view_anim.current_animation," reload ",game.reloading)
		check(game.ammo == 1 and game.reserve == reserve - 1 and not game.reloading, key + " auto-reload")
		game.free()
	Config.bot_count = 1
	Config.secondary_weapon = "Crossbow"
	var arena = load("res://sunset/play.tscn").instantiate()
	root.add_child(arena)
	for i in 120: await process_frame
	arena.vm_loco = 'idle'
	arena._start_weapon_switch()
	for i in 110: await process_frame
	arena.set_physics_process(false)
	var enemy = arena.bots[0]
	enemy.body.global_position = arena.cam.global_position - arena.cam.global_basis.z * 3.0 - Vector3.UP * 1.1
	await physics_frame
	await physics_frame
	arena._fire()
	for i in 8: arena._update_projectiles(1.0 / 60.0)
	check(arena.embedded_bolts.size() == 1 and arena.embedded_bolts[0].target == enemy and enemy.alive, "Attach to living bot")
	if arena.embedded_bolts.size() == 1:
		var bolt = arena.embedded_bolts[0]
		var start = bolt.node.global_position
		for i in 60:
			enemy.body.position.x += 0.05
			arena._update_projectiles(1.0 / 60.0)
		check(bolt.bone >= 0 and abs(bolt.node.global_position.x - start.x - 3.0) < 0.01 and enemy.alive, "Track moving bone")
		for i in 33: arena._update_projectiles(1.0 / 60.0)
		check(not enemy.alive and arena.embedded_bolts.is_empty(), "Delayed bot detonation")
	for cue in ["bo1_crossbow_fire","bo1_crossbow_alert","bo1_crossbow_blast","mw3_rpg7_impact","mw3_rpg7_flight"]:
		check(arena.sounds.has(cue) and arena.sounds[cue].get_length() > 0, cue)
	arena.free()
	print("failures ",failures)
	quit(1 if failures else 0)


