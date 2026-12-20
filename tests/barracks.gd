extends SceneTree
const Profile = preload("res://sunset/player_profile.gd")
func _initialize(): run.call_deferred()
func run():
	Profile.path = "user://test_barracks_%d.cfg" % OS.get_process_id()
	var menu = preload("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	root.size = Vector2i(1152,648)
	menu.main_panel.buttons[4].pressed.emit()
	var b = menu.barracks
	assert(b.visible and b.input.has_focus())
	b.input.text = "  "
	b.input.text_changed.emit(b.input.text)
	assert(b.apply.disabled)
	assert(not Profile.valid("trick\nname") and not Profile.valid("12345678901234567"))
	b.input.text = "Night Shift"
	b.input.text_changed.emit(b.input.text)
	for i in 15:await RenderingServer.frame_post_draw
	if "--capture" in OS.get_cmdline_user_args():
		root.get_texture().get_image().save_png("res://build/barracks.png")
	b.input.text_submitted.emit(b.input.text)
	assert(menu.main_panel.visible and Profile.display()=="Night Shift")
	Profile.saved_name = ""
	Profile.read()
	assert(Profile.display()=="Night Shift")
	root.add_child(preload("res://sunset/lobby_relay.gd").new())
	var host = menu.find_panel
	host.endpoint = "ws://127.0.0.1:%d" % load("res://sunset/lobby_relay.gd").port()
	menu.main_panel.buttons[0].pressed.emit()
	menu.mode_panel.cards[0].pressed.emit()
	while not host.host: await process_frame
	Profile.saved_name = "Racer_2"
	var guest = preload("res://sunset/find_game.gd").new()
	root.add_child(guest)
	guest.endpoint = host.endpoint
	guest.search()
	while guest.count.text != "2 / 12" or host.count.text != "2 / 12": await process_frame
	assert("Night Shift" in guest.rows[0].text and "Racer_2" in host.rows[1].text)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	print("PASS saved player name, menu and two named clients")
	quit()
