extends SceneTree
# Custom games: everything open, Pro perks, their own classes, and nothing counts. A new player with a save of its own.
const C = preload("res://sunset/loadout.gd")
const P = C.Progress
const Career = preload("res://sunset/career.gd")
func _initialize(): run.call_deferred()

func shot(called: String):
	if DisplayServer.get_name() == "headless": return
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/custom_%s.png" % called)

func run():
	var id := OS.get_process_id()
	P.path = "user://test_custom_%d.cfg" % id
	Career.path = "user://test_custom_stats_%d.cfg" % id
	P.open_all = false
	P.fetch()
	P.player.xp = P.RANKS[4] # past the basic classes
	C.custom_classes = C.DEFAULT_CLASSES.duplicate(true)
	C.custom_classes[0].merge({"primary": "M27", "primary_camo": "Default", "primary_attachments": []}, true)
	C.select_class(0)
	var public_gun: String = C.primary_weapon
	assert(not P.has_item("ninja") and not P.has_camo("ak47", "gold") and not P.has_pro("ninja") and P.player_level() == 5)
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	var S = menu.Screen
	assert(not P.custom)
	menu._show_screen(S.CUSTOM_GAME)
	assert(P.custom)
	for list in [C.PRIMARY_WEAPONS, C.SECONDARY_WEAPONS, C.PERK1_LIST, C.PERK2_LIST, C.PERK3_LIST, C.LETHAL_EQUIPMENT, C.TACTICAL_EQUIPMENT]:
		for def in list: assert(P.has_item(def.key), def.key)
	for def in C.PERK1_LIST + C.PERK2_LIST + C.PERK3_LIST: assert(P.has_pro(def.key))
	menu._open_lobby_class()
	assert(P.custom and menu.current_screen == S.CLASS_SELECT)
	C.primary_weapon = "AK-47"
	C.primary_camo = "Gold"
	C.primary_attachments = ["reflex", "silencer"]
	C.perk3_equip = "Ninja"
	C.save_active_class()
	menu._show_screen(S.CLASS_SELECT)
	await shot("class")
	# Back outside it is locked again, and the Find Game class is as it was.
	menu._show_screen(S.MAIN)
	assert(not P.custom and C.primary_weapon == public_gun and C.primary_camo == "Default" and C.perk3_equip != "Ninja")
	assert(C.custom_classes[0].primary == public_gun and not P.has_item("ninja"))
	menu._show_screen(S.CUSTOM_GAME)
	assert(C.primary_weapon == "AK-47" and C.primary_camo == "Gold" and C.primary_attachments.size() == 2 and C.perk3_equip == "Ninja")
	menu.free()
	# A match from there
	C.game_mode = "tdm"
	C.team_bots = 0
	C.enemy_bots = 4
	var before := [P.guns.duplicate(true), P.pro.duplicate(true), P.player.duplicate(true)]
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 12: await physics_frame
	assert(P.custom and g.slot_defs[0].key == "ak47" and g.attach.fitted(0).size() == 2 and C.has_pro("ninja") and not g.tally.counting and g.solo_career == null)
	for i in 3:
		var b = g.bots.filter(func(x): return x.alive and x.team == 2)[0]
		g._damage_bot(b, 200, true, null, Vector3.ZERO, 30.0, Vector3.ZERO, false)
		for k in 30: await physics_frame
	assert(g.player_kills >= 1)
	g.match_time_left = 0.0
	for i in 400: await physics_frame
	assert(g.match_winner != "")
	assert(str(before) == str([P.guns, P.pro, P.player]) and not FileAccess.file_exists(Career.path), "it counted")
	g.free()
	# Find Game, offline: locked, and it counts.
	root.get_node("VideoConfig").solo_find_game = true
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 12: await physics_frame
	assert(not P.custom and C.primary_weapon == public_gun and g.tally.counting and not C.has_pro("ninja"))
	# Both sets survive the settings file.
	var f := ConfigFile.new()
	var one: Array = C.custom_classes.duplicate(true)
	C._read_classes(f, "class_%d", one) # nothing in the file changes nothing
	assert(one == C.custom_classes)
	for field in C.sets.custom[0][0]: f.set_value("custom_class_0", field, C.sets.custom[0][0][field])
	var two: Array = C.DEFAULT_CLASSES.duplicate(true)
	C._read_classes(f, "custom_class_%d", two)
	assert(two[0].primary == "AK-47" and two[0].primary_camo == "Gold" and two[0].perk3 == "Ninja" and two[0].primary_attachments.size() == 2)
	# The real file, saved from a custom game and read at the next start.
	C.tuning_path = "user://test_custom_tuning_%d.cfg" % id
	var settings: String = C.account_path()
	assert(not FileAccess.file_exists(settings))
	C.loaded_path = settings
	C.tuning_loaded = true
	C.play_custom(true)
	C.save_tuning()
	P.custom = false
	C.kind = "usual"
	C.sets = {}
	C.custom_classes = C.DEFAULT_CLASSES.duplicate(true)
	C.tuning_loaded = false
	C.load_tuning()
	assert(C.custom_classes[0].primary == public_gun and C.primary_weapon == public_gun)
	C.play_custom(true)
	assert(C.primary_weapon == "AK-47" and C.primary_camo == "Gold" and C.perk3_equip == "Ninja")
	for file in [P.path, Career.path, settings]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS custom games open everything and count nothing")
	quit()
