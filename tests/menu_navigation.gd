extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	root.size=Vector2i(1152,648)
	for i in 8: await RenderingServer.frame_post_draw
	assert(g.main_panel.buttons.size() == 7)
	var home = g.main_panel
	home.buttons[1].grab_focus()
	await key(KEY_UP)
	assert(home.selected==0)
	await key(KEY_ENTER)
	assert(g.mode_panel.visible and g.mode_panel.cards[0].has_focus())
	await key(KEY_ENTER)
	var lobby = g.find_panel
	assert(lobby.visible and not lobby.ready_to_start and lobby.count.text == "1 / 12")
	assert(lobby.rows.filter(func(r): return r.visible).size() == 12 and lobby.status.text == "WAITING FOR 5 MORE PLAYERS")
	for i in range(1,12):
		assert(lobby.rows[i].text.contains("Searching"))
	var old_mode = lobby.mode
	assert(not lobby.skip.visible and lobby.mode == old_mode and lobby.preview.texture != null)
	var next_mode = lobby.mode
	for i in [0,1]:
		lobby.layout.rail.get_child(i).pressed.emit()
		await key(KEY_ESCAPE)
		assert(lobby.visible and lobby.mode == next_mode)
	g._on_play_pressed()
	assert(current_scene == g and lobby.visible)
	var peers = {1:"You",2:"A",3:"B",4:"C",5:"D"}
	lobby.update_roster(peers)
	assert(not lobby.ready_to_start)
	peers[6] = "E"
	lobby.update_roster(peers)
	assert(lobby.ready_to_start)
	for i in range(7,14):
		peers[i] = "Player %d" % i
		lobby.update_roster(peers)
	assert(lobby.count.text == "12 / 12" and lobby.rows[11].text.ends_with("Player 12"))
	lobby.update_roster({1:"You"})
	assert(not lobby.ready_to_start)
	await key(KEY_ESCAPE)
	assert(not g.find_panel.visible and g.mode_panel.visible)
	await key(KEY_ESCAPE)
	assert(not g.mode_panel.visible and home.buttons[0].has_focus())
	for i in [1,2,3,4,5]:
		await key(KEY_DOWN)
		assert(home.selected==i)
		await key(KEY_ENTER)
		assert(g.current_screen==[0,1,0,3,g.Screen.BARRACKS,2][i])
		await key(KEY_ESCAPE)
		assert(home.visible and home.buttons[i].has_focus())
	for res in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=res
		root.content_scale_factor=1.35 if res.x==1024 else 1.0
		for i in 6: await RenderingServer.frame_post_draw
		assert(g.get_rect().encloses(home.buttons[6].get_global_rect()))
		print("PASS layout ",res," ",g.size)
	var motion := InputEventMouseMotion.new()
	motion.position=home.buttons[1].get_global_rect().get_center()
	root.push_input(motion,true)
	await process_frame
	assert(home.selected==1)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=motion.position
		click.pressed=down
		root.push_input(click,true)
		await process_frame
	assert(g.custom_panel.visible)
	print("PASS menu navigation and mouse")
	quit()
func key(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame
