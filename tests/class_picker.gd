extends SceneTree
const Config=preload("res://sunset/loadout.gd")
func _initialize(): run.call_deferred()
func run():
	Config.game_mode="tdm"
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	root.size=Vector2i(1152,648)
	g._begin_prematch()
	var p=g.picker
	for i in 25: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/choose.png")
	await key(KEY_DOWN)
	assert(p.selected==1 and Config.active_class_idx==0)
	await key(KEY_ENTER)
	assert(Config.active_class_idx==1 and g.prematch_hud_box.visible and not p.visible)
	g._update_prematch(16)
	g._set_pause_open(true)
	g.change_button.pressed.emit()
	assert(p.visible and not g.pause_root.visible)
	await key(KEY_ESCAPE)
	assert(not p.visible and g.pause_root.visible and g.queued_class==-1)
	g.change_button.pressed.emit()
	for j in 10:
		p.buttons[j].grab_focus()
		assert(p.selected==j and p.pictures[0] and p.pictures[1])
	p.buttons[7].grab_focus()
	for i in 10: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/change.png")
	await key(KEY_ENTER)
	assert(not p.visible and not g.pause_open and g.queued_class==7 and Config.active_class_idx==1)
	g._set_pause_open(true)
	g._show_classes()
	assert(p.selected==7 and p.queued)
	g._dismiss_picker()
	g._set_pause_open(false)
	g._begin_prematch()
	g._update_prematch(16)
	assert(not p.visible and g.prematch_class_picked)
	root.size=Vector2i(1024,768)
	root.content_scale_factor=1.35
	g._set_pause_open(true)
	g._show_classes()
	for i in 5: await RenderingServer.frame_post_draw
	var motion := InputEventMouseMotion.new()
	motion.position=p.buttons[9].get_global_rect().get_center()
	root.push_input(motion,true)
	await process_frame
	assert(p.selected==9 and g.queued_class==-1)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=motion.position
		click.pressed=down
		root.push_input(click,true)
		await process_frame
	assert(g.queued_class==9 and not p.visible)
	print("PASS mouse at 135% UI scale")
	print("PASS picker preview, countdown, selection, back and queue")
	quit()
func key(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame
