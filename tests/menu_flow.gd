extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	for dimensions in [Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=dimensions
		root.content_scale_factor=1.25 if dimensions.x==1024 else 1.0
		menu._show_screen(menu.Screen.SETTINGS)
		await process_frame
		var settings=menu.settings_panel.get_child(0)
		settings.rail.get_child(1).pressed.emit()
		await process_frame
		assert(menu.display_page.visible and menu.display_page.mode.has_focus())
		await key(KEY_ESCAPE)
		assert(settings.visible and not menu.display_page.visible)
		menu._show_screen(menu.Screen.CUSTOM_GAME)
		menu._open_lobby_class()
		await process_frame
		assert(menu.get_rect().encloses(menu.class_slot_btns[9].btn.get_global_rect()))
		menu.primary_card.grab_focus()
		await key(KEY_ENTER)
		assert(menu.weapon_panel.visible)
		for slot in ["primary","secondary","lethal","tactical"]:
			menu._open_weapon_select(slot)
			for i in menu.weapon_cat_tabs.get_child_count():
				menu.weapon_cat_tabs.get_child(i).pressed.emit()
				await process_frame
				assert(menu.weapon_grid.get_child_count()>0)
		await key(KEY_ESCAPE)
		menu.secondary_card.grab_focus()
		await key(KEY_C)
		assert(menu.camo_panel.visible)
		await key(KEY_ESCAPE)
		await key(KEY_ESCAPE)
		assert(menu.custom_panel.visible)
		print("PASS settings, editor, all categories and back navigation ",dimensions)
	quit()
func key(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame
