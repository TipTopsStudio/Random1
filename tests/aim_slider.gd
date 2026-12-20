extends SceneTree
const Config = preload("res://sunset/loadout.gd")
func _initialize():
	run.call_deferred()

func run():
	Config.tuning_path = "user://test_aim_%d.cfg" % OS.get_process_id()
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._show_screen(menu.Screen.SETTINGS)
	await process_frame
	assert(menu.sliders.aim_sensitivity.value == 1.0)
	menu.sliders.aim_sensitivity.value = 0.5
	menu.hide()
	Config.tuning_loaded = false
	Config.aim_sens = 1.0
	Config.load_tuning()
	assert(is_equal_approx(Config.aim_sens,0.5))
	menu.free()
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.picker.hide()
	g.pause_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	assert(is_equal_approx(g.sliders.aim_sensitivity.value,0.5))
	var event = InputEventMouseMotion.new()
	event.relative = Vector2(100,100)
	for mult in [0.5,1.0,2.0]:
		g.sliders.aim_sensitivity.value = mult
		for blend in [0.0,0.5,1.0]:
			g.ads_alpha = blend
			g.actor.rotation.y = 0.0
			g.pitch = 0.0
			g._unhandled_input(event)
			var expected := -lerpf(0.22,0.13*mult,blend)
			assert(is_equal_approx(g.actor.rotation.y,expected))
			assert(is_equal_approx(g.pitch,expected))
	g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.tuning_path))
	print("PASS aim slider, persistence, hip, transition and ADS")
	quit()
