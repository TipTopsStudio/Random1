extends SceneTree
const Config = preload("res://sunset/loadout.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, reason: String):
	if not ok:
		failures += 1
		push_error(reason)

func run():
	for preset in [["tdm",5,6,75],["dom",5,6,175],["ffa",0,8,26],["tdm",0,4,33],["dom",3,0,80],["tdm",0,0,12]]:
		var menu = load("res://sunset/main_menu.tscn").instantiate()
		root.add_child(menu)
		current_scene = menu
		menu._show_screen(menu.Screen.CUSTOM_GAME)
		var lobby = menu.custom_panel
		lobby.tabs[0].pressed.emit()
		lobby.modes[lobby.MODES.find(preset[0])].pressed.emit()
		lobby.tabs[1].pressed.emit()
		lobby.fields.score.value = preset[3]
		lobby.fields.time.value = 7
		lobby.tabs[2].pressed.emit()
		check(lobby.team_row.visible == (preset[0] != "ffa"), "FFA opponent control")
		if preset[0] != "ffa":
			lobby.fields.team.value = preset[1]
		lobby.fields.enemy.value = preset[2]
		check(lobby.fields.enemy.max_value == (8 if preset[0] == "ffa" else 6), "Enemy limit")
		check(lobby.fields.team.max_value == 5, "Ally limit")
		menu._on_play_pressed()
		await scene_changed
		var game = current_scene
		for i in 28: await process_frame
		var allies = game.bots.filter(func(b):return b.team == 1).size()
		var opponents = game.bots.filter(func(b):return b.team != 1).size()
		print(game.game_mode," allies=",allies," opponents=",opponents," score=",game.score_limit," clock=",game.match_timer_label.text)
		check(game.game_mode == preset[0] and game.score_limit == preset[3], "Mode and score")
		check(allies == preset[1] and opponents == preset[2], "Spawned roster")
		check(game.match_time_left > 418 and game.match_time_left <= 420, "Match time")
		check(game.minimap_blips.size() >= game.bots.size(), "Radar capacity")
		check(game.bots_enabled == (game.bots.size() > 0), "Bots on/off")
		game.match_time_left = 0.01
		for i in 3: await process_frame
		check(not game.finale.is_empty(), "Time limit ends match")
		game.free()
	print("Lobby failures ",failures)
	quit(1 if failures else 0)
