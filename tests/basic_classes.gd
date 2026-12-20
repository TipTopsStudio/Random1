extends SceneTree
# The basic classes before level 4, class slots, and the unlock token of each prestige.
const C = preload("res://sunset/loadout.gd")
const P = C.Progress
func _initialize(): run.call_deferred()

func shot(called: String):
	if DisplayServer.get_name() == "headless": return
	for i in 10: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/basic_%s.png" % called)

func shown(menu) -> int:
	return menu.class_slot_btns.filter(func(e): return e.btn.visible).size()

func card(menu, title: String):
	var list: Array = C.PRIMARY_WEAPONS.filter(func(w): return w.cat == menu.weapon_active_cat)
	list.sort_custom(func(a, b): return P.unlock_level(a.key) < P.unlock_level(b.key))
	return menu.weapon_grid.get_child(list.find_custom(func(w): return w.name == title))

func play():
	var g = load("res://sunset/play.tscn").instantiate()
	root.get_node("VideoConfig").solo_find_game = true
	root.add_child(g)
	current_scene = g
	for i in 12: await physics_frame
	return g

func run():
	root.unfocusable = true
	root.size = Vector2i(1152, 648)
	P.path = "user://test_basic_%d.cfg" % OS.get_process_id()
	P.open_all = false
	P.fetch()
	var keys := {"primary": ["m27", "vector", "hk21", "as50"], "cat": ["ASSAULT RIFLE", "SUBMACHINE GUN", "LIGHT MACHINE GUN", "SNIPER RIFLE"]}
	for i in 4:
		var c: Dictionary = C.BASIC_CLASSES[i]
		var gun := C.get_weapon_def(c.primary)
		assert(gun.key == keys.primary[i] and gun.cat == keys.cat[i])
		for slot in ["primary", "secondary"]:
			var key: String = C.get_weapon_def(c[slot]).key
			assert(C.get_weapon_def(c[slot]).name == c[slot] and C.Attachments.clean(key, c[slot + "_attachments"], C.ATTACHMENT_LIMITS[slot], false) == c[slot + "_attachments"], c[slot])
		assert(C.get_lethal_def(c.lethal).name == c.lethal and C.get_tactical_def(c.tactical).name == c.tactical)
		for n in 3: assert([C.PERK1_LIST, C.PERK2_LIST, C.PERK3_LIST][n].any(func(p): return p.name == c["perk%d" % (n + 1)]))
	# A new player
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	var S = menu.Screen
	assert(C.basics() and C.class_count() == 4 and C.primary_weapon == "M27" and C.primary_attachments == ["reflex", "grip"])
	menu._show_screen(S.CLASS_SELECT)
	assert(shown(menu) == 4 and menu.cac_title.text == "BASIC CLASSES")
	await shot("new")
	for i in 4:
		menu.class_slot_btns[i].btn.pressed.emit()
		assert(C.primary_weapon == C.BASIC_CLASSES[i].primary and C.secondary_weapon == C.BASIC_CLASSES[i].secondary and C.primary_attachments == C.BASIC_CLASSES[i].primary_attachments)
		await shot("class%d" % i)
	menu._open_weapon_select("primary")
	menu._open_camo_for_slot("primary")
	menu._open_attachments("primary", 0)
	assert(menu.current_screen == S.CLASS_SELECT, "they cannot be changed")
	C.primary_weapon = "AN-94"
	C.save_active_class()
	C.select_class(3)
	assert(C.primary_weapon == "AS50")
	# Custom games keep their ten.
	menu._show_screen(S.CUSTOM_GAME)
	assert(C.class_count() == 10 and C.primary_weapon == "AN-94" and not C.basics())
	menu._show_screen(S.MAIN)
	assert(C.basics() and C.primary_weapon == "AS50" and C.active_class_idx == 3)
	menu.free()
	# A match, in which the level passes 4: the classes stay until it is over.
	C.game_mode = "tdm"
	C.bot_count = 4
	var g = await play()
	g.set_physics_process(false)
	assert(g.picker.buttons.size() == 4 and g.slot_defs[0].key == "as50" and g.attach.fitted(0).size() == 2 and g.slot_defs[1].key == "beretta393")
	g.picker.open(true)
	await shot("picker")
	var news: Array = P.add_player_xp(P.RANKS[3])
	assert(P.player_level() == 4 and news.any(func(n): return n.title == "5 CLASS SLOTS" and n.name == "Create a Class"), str(news))
	g._queue_class(0)
	g._equip_queued_class()
	assert(C.primary_weapon == "M27" and g.slot_defs[0].key == "m27" and C.basics())
	g.free()
	menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._show_screen(S.CLASS_SELECT)
	assert(not C.basics() and C.class_count() == 5 and shown(menu) == 5 and menu.cac_title.text == "CREATE A CLASS")
	await shot("five")
	C.select_class(9)
	assert(C.active_class_idx == 4)
	C.select_class(0)
	print("PASS basic classes and level 4")

	# Without a token the lock holds.
	menu._open_weapon_select("primary")
	menu.weapon_active_cat = "ASSAULT RIFLE"
	menu._refresh_weapon_categories()
	for i in 3: card(menu, "AN-94").pressed.emit()
	assert(not P.has_item("an94") and not P.use_token("an94"))
	# Prestige: one token, a sixth slot, the basic classes again.
	for round in range(1, 11):
		P.player.xp = P.PRESTIGE_XP
		var b = menu.barracks
		menu._show_screen(S.BARRACKS)
		b.rank_tab.pressed.emit()
		if round == 1: await shot("before")
		b.prestige_button.pressed.emit()
		b.prestige_button.pressed.emit()
		assert(P.player.prestige == round and P.class_slots() == 5 + mini(round, 5) and C.basics() and C.class_count() == 4)
		assert(P.tokens() == (1 if round == 1 else round - 1))
		if round == 1:
			await shot("after")
			P.player.xp = P.RANKS[3]
			menu._show_screen(S.MAIN)
			menu._show_screen(S.CLASS_SELECT)
			assert(shown(menu) == 6)
			await shot("token")
			menu._open_weapon_select("primary")
			menu.weapon_active_cat = "ASSAULT RIFLE"
			menu._refresh_weapon_categories()
			await shot("locked")
			card(menu, "AN-94").pressed.emit()
			assert(P.tokens() == 1 and menu.token_for == "an94")
			# The list stays where it was scrolled to.
			for i in 3: await process_frame
			var area: ScrollContainer = menu.weapon_grid.get_parent()
			area.scroll_vertical = 600
			await process_frame
			var down: int = area.scroll_vertical
			menu.token_for = ""
			card(menu, "AN-94").grab_focus()
			for i in 3: await process_frame
			down = area.scroll_vertical
			card(menu, "AN-94").pressed.emit()
			for i in 5: await process_frame
			assert(down > 300 and absi(area.scroll_vertical - down) < 5, "%d %d" % [down, area.scroll_vertical])
			await shot("sure")
			card(menu, "ACR 6.8").pressed.emit()
			assert(P.tokens() == 1 and menu.token_for == "acr", "another one starts over")
			card(menu, "AN-94").pressed.emit()
			card(menu, "AN-94").pressed.emit()
			assert(P.tokens() == 0 and P.has_item("an94") and not P.has_item("acr") and not P.use_token("acr"))
			card(menu, "AN-94").pressed.emit()
			assert(C.primary_weapon == "AN-94")
		assert(P.has_item("an94"), "through every prestige")
		assert(not P.opens_at(77).any(func(i): return i.def.name == "AN-94"))
	print("PASS tokens and slots")
	# An attachment, a perk, the save.
	P.player.xp = P.RANKS[3]
	menu._show_screen(S.MAIN)
	C.select_class(0)
	menu._show_screen(S.CLASS_SELECT)
	assert(shown(menu) == 10)
	C.primary_weapon = "AN-94"
	C.primary_attachments = []
	menu._open_attachments("primary", 0)
	var pick = menu.attachment_panel
	assert(not P.has_attachment("an94", "gl") and not pick.buttons.gl.disabled)
	pick.buttons.gl.pressed.emit()
	await shot("attachment")
	assert(P.tokens() == 9 and menu.current_screen == S.ATTACHMENT_SELECT)
	pick.buttons.gl.pressed.emit()
	assert(P.tokens() == 8 and P.has_attachment("an94", "gl") and C.primary_attachments.is_empty())
	pick.buttons.gl.pressed.emit()
	assert(C.primary_attachments == ["gl"] and P.use_token("ninja") and not P.use_token("nonsense") and not P.use_token("an94/nonsense"))
	P.loaded_from = ""
	assert(P.tokens() == 7 and P.has_item("ninja") and P.has_item("an94") and P.has_attachment("an94", "gl") and not P.has_attachment("acr", "xmags"), "saved at once")
	P.save()
	# Diamond and Dark Matter stay out of sight until they are earned.
	var seen := func(gun: String) -> Array:
		C.primary_weapon = C.get_weapon_def(gun).name
		menu._open_camo_for_slot("primary")
		return menu.camo_buttons.filter(func(e): return e.btn.visible).map(func(e): return e.key)
	var gold := func(gun: String):
		P.guns[gun] = {"basic": 250}
		for c in P.ADVANCED: P.guns[gun][c] = 150
	var rifles: Array = P.of_class("ASSAULT RIFLE")
	for gun in rifles.slice(1): gold.call(gun)
	assert(P.earned(rifles[1], "gold") and not P.earned(rifles[0], "gold"))
	for gun in [rifles[0], rifles[1], "mp5k"]: assert(seen.call(gun).size() == 16 and "diamond" not in seen.call(gun), gun)
	await shot("camos")
	assert(not P.shows_camo("rpg7", "diamond") and not P.shows_camo("rpg7", "dark_matter"))
	gold.call(rifles[0])
	assert("diamond" in seen.call("m4a1") and "dark_matter" not in seen.call("m4a1") and "diamond" not in seen.call("mp5k"))
	seen.call("m4a1")
	await shot("diamond")
	for cat in P.MAX_LEVEL:
		assert(not P.shows_camo("m4a1", "dark_matter"))
		for gun in P.of_class(cat): gold.call(gun)
	assert("dark_matter" in seen.call("mp5k") and "diamond" in seen.call("mp5k") and P.shows_camo("rpg7", "dark_matter"))
	P.guns = {}
	assert(seen.call("mp5k").size() == 16)
	P.custom = true
	assert(seen.call("mp5k").size() == 16 and P.has_camo("mp5k", "gold") and not P.has_camo("mp5k", "diamond") and C.open_camo("MP5K", "Dark Matter") == "Default", "custom games hide them too")
	for gun in P.of_class("SUBMACHINE GUN"): gold.call(gun)
	assert("diamond" in seen.call("mp5k") and "dark_matter" not in seen.call("mp5k"))
	P.guns = {}
	P.custom = false
	print("PASS secret camos")
	# A changed file gets no more than its prestiges gave.
	var f := ConfigFile.new()
	for pair in [["prestige", 1], ["xp", 0]]: f.set_value("player", pair[0], pair[1])
	for key in ["ninja", "an94", "acr", "nonsense"]: f.set_value("permanent", key, 1)
	f.save(P.path)
	P.loaded_from = ""
	assert(P.tokens() == 0 and P.permanent.size() == 1)
	menu.free()
	for file in [P.path, P.path + ".bak"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS ALL BASIC CLASSES")
	quit()
