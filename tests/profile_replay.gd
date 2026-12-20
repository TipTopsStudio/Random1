extends SceneTree

const Config = preload("res://sunset/loadout.gd")

func _initialize():
	run.call_deferred()

func run():
	const Profile = preload("res://sunset/player_profile.gd")
	var prior_id := Profile.account_id
	var prior_name := Profile.saved_name
	Profile.account_id = "alpha-test"
	var first := Config.account_path()
	Profile.saved_name = "New Name"
	assert(first == Config.account_path())
	Profile.account_id = "beta-test"
	assert(first != Config.account_path())
	Profile.account_id = prior_id
	Profile.saved_name = prior_name
	Config.tuning_path = "user://settings_test_%d.cfg" % OS.get_process_id()
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._show_screen(menu.Screen.SETTINGS)
	menu.set_aim_btn.pressed.emit()
	menu.set_sprint_btn.pressed.emit()
	menu.set_fps_btn.pressed.emit()
	menu.set_replay_btn.pressed.emit()
	Config.select_class(6)
	Config.primary_weapon = "Honey Badger"
	Config.secondary_weapon = "P99"
	Config.primary_camo = "Gold"
	Config.perk1_equip = "Scavenger"
	Config.save_active_class()
	for i in 20: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/replay_settings.png")
	menu.free()
	var saved := Config.tuning_path
	Config.tuning_path += ".second"
	Config.load_tuning()
	assert(Config.active_class_idx == 0 and not Config.show_fps and not Config.sprint_toggle_mode)
	Config.tuning_path = saved
	Config.load_tuning()
	assert(Config.active_class_idx == 6 and Config.show_fps and Config.sprint_toggle_mode)
	assert(Config.primary_weapon == "Honey Badger" and Config.secondary_weapon == "P99")
	assert(Config.primary_camo == "Gold" and Config.perk1_equip == "Scavenger")
	assert(Config.replay_height == 1080)
	root.size = Vector2i(2560,1440)
	for i in 5: await RenderingServer.frame_post_draw
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	assert(g.sprint_toggle_mode)
	g.sprint_toggled = true
	g.pause_sprint_btn.pressed.emit()
	assert(not g.sprint_toggled and not g.sprint_toggle_mode and not Config.sprint_toggle_mode)
	g.pause_sprint_btn.pressed.emit()
	assert(g.sprint_toggle_mode and Config.sprint_toggle_mode)
	var rec = g.highlight
	rec.byte_budget = 2560 * 1024 * 1024
	rec._configure(rec._resolution())
	for height in [1080,1440]:
		assert(Config.replay_height == height)
		var scale_before := root.scaling_3d_scale
		g._set_replay_scale(true)
		assert(is_equal_approx(root.scaling_3d_scale * root.size.y,height))
		g._set_replay_scale(false)
		assert(root.scaling_3d_scale == scale_before)
		for i in 14:
			rec.advance(1.0/60.0,true)
			await RenderingServer.frame_post_draw
		rec.mark()
		assert(rec.clip.size() >= 5 and rec.clip[0].size == Vector2i(height*16/9,height))
		print("PASS recorded ",rec.frame_size," at budget cap ",1.0 / rec.interval)
		g.pause_replay_btn.pressed.emit()
	assert(Config.replay_height == 0)
	root.size = Vector2i(3840,2160)
	for i in 4: await RenderingServer.frame_post_draw
	for scale in [1.0,0.5]:
		root.scaling_3d_scale = scale
		var expected := Vector2i(2560,1440) if scale == 1.0 else Vector2i(1920,1080)
		assert(rec._resolution() == expected)
		g._set_replay_scale(true)
		assert(Vector2i((Vector2(root.size) * root.scaling_3d_scale).round()) == expected)
		g._set_replay_scale(false)
		assert(root.scaling_3d_scale == scale)
		print("PASS Auto recorded and 3D replay ",expected," restored ",scale)
	g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	print("PASS separate settings, class, sprint, FPS, replay settings and restoration")
	quit()
