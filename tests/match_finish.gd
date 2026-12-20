extends SceneTree
const Config = preload("res://sunset/loadout.gd")
func _initialize():
	call_deferred("run")

func run():
	Config.bot_count = 4
	Config.score_limit_tdm = 1
	Config.score_limit_ffa = 1
	Config.score_limit_dom = 1
	for mode in ["tdm","ffa","dom","tdm"]:
		Config.game_mode = mode
		var g = load("res://sunset/play.tscn").instantiate()
		if current_scene:
			current_scene.free()
		root.add_child(g)
		current_scene = g
		for i in 12: await process_frame
		if mode == "dom":
			g._damage_bot(g.bots[0],500)
			for i in 800:
				await process_frame
				if current_scene != g or not g.finale.is_empty(): break
		elif mode == "ffa":
			g._damage_bot(g.bots[1],500,false,g.bots[0])
		elif Config.bot_count == 4:
			g._damage_bot(g.bots[0],500)
			Config.bot_count = 6
		else:
			g._start_player_death(g.bots[0],"AN-94",false)
		for i in 3: await process_frame
		print(mode," winner=",g.match_winner," title=",g.board.final_title," name=",g.board.replay_name)
		if g.finale.is_empty() or (mode != "dom" and g.finale.frames.is_empty()):
			quit(1)
			return
		for i in 320:
			await process_frame
			if current_scene != null and current_scene != g: break
		if current_scene == null or current_scene.scene_file_path != "res://sunset/main_menu.tscn":
			quit(1)
			return
		print("PASS return to menu ",mode)
	quit()
