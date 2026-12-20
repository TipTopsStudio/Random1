extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	root.size=Vector2i(1152,648)
	for i in 18: await process_frame
	g._set_pause_open(true)
	await process_frame
	g._show_pause_settings(true)
	await process_frame
	if DisplayServer.get_name() != "headless":
		g.pause_settings_box.rail.get_child(1).pressed.emit()
		await process_frame
		assert(g.display_page.visible)
		g.display_page.back()
		assert(g.pause_settings_box.visible)
	g._show_pause_settings(false)
	g._set_pause_open(false)
	assert(not g.pause_root.visible)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab,true)
	assert(g.board.visible and not g.match_hud.visible)
	await process_frame
	tab.pressed = false
	root.push_input(tab,true)
	assert(g.match_hud.visible and not g.board.visible)
	print("PASS pause controls and Tab HUD restoration")
	quit()
