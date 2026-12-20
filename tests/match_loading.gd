extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var cfg=preload("res://sunset/loadout.gd")
	cfg.team_bots=5
	cfg.enemy_bots=6
	cfg.bot_count=11
	cfg.bots_start_enabled=true
	var video=root.get_node("VideoConfig")
	for round_num in 2:
		var menu=load("res://sunset/main_menu.tscn").instantiate()
		root.add_child(menu)
		current_scene=menu
		menu._show_screen(menu.Screen.CUSTOM_GAME)
		await create_timer(1.0).timeout
		assert(not video.prefetched_map.is_empty())
		var t=Time.get_ticks_usec()
		menu._on_play_pressed()
		await scene_changed
		await RenderingServer.frame_post_draw
		var game=current_scene
		print("round ",round_num," start to draw ",(Time.get_ticks_usec()-t)/1000.0,"ms nav ",game.nav_region.navigation_mesh.get_polygon_count()," bots ",game.bots.size())
		assert(game.extra_body_clips.size()==45 and game.nav_region.navigation_mesh.get_polygon_count()==1001)
		game._begin_prematch()
		game._prepare_actions()
		game._pick_prematch_class(cfg.active_class_idx)
		await create_timer(2.0).timeout
		assert(game.pending_models.is_empty())
		game._queue_class(1 if round_num==0 else 0)
		await create_timer(1.0).timeout
		t=Time.get_ticks_usec()
		game.reset_player()
		print("respawn loadout ",game.slot_defs[0].key," ",(Time.get_ticks_usec()-t)/1000.0," ms")
		assert(game.slot_defs[0].key==("honeybadger" if round_num==0 else "an94"))
		game.queue_free()
		await process_frame
		await process_frame
	print("PASS repeated match and class change")
	quit()