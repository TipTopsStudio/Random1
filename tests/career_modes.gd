extends SceneTree
const Career=preload("res://sunset/career.gd")
const Config=preload("res://sunset/loadout.gd")
const Online=preload("res://sunset/online_play.gd")
func _initialize(): run.call_deferred()
func run():
	Career.path="user://test_modes_%d.cfg"%OS.get_process_id()
	Config.game_mode="ffa"
	Config.bot_count=1
	Config.bot_difficulty=3
	for mode in ["custom","private","solo","public","draw"]:
		if mode=="solo":root.get_node("VideoConfig").solo_find_game=true
		if mode in ["private","public","draw"]:
			Online.pending=[WebSocketPeer.new(),[0,["A","B"],"ffa",0,30,[1,2],1]]
			if mode!="private":Online.pending.append("find_game")
		var g=load("res://sunset/play.tscn").instantiate()
		root.add_child(g)
		current_scene=g
		g.set_physics_process(false)
		g.prematch_active=false
		var find_game=mode in ["solo","public","draw"]
		assert(g.bot_rank==(1 if find_game else 3) and Config.bot_difficulty==3)
		assert(not g.bots.is_empty())
		for bot in g.bots:
			if find_game:
				assert(g.bot_vm.get_field(bot.id,"reaction_min")==700)
				assert(g.bot_vm.get_field(bot.id,"reaction_max")==950)
		print(mode," difficulty ",g.DIFFICULTIES[g.bot_rank])
		if g.online:
			var rows=[[[0,0,0,0,0,0,0,0,155],100,0,0,0,0,0,true],[[],100,0,0,0,0,0,true]]
			var frame=["play",600000,rows,[0,0,0],[],[],0]
			g.online.apply_frame(frame)
			frame[1]=590000
			g.online.apply_frame(frame)
			frame[0]="end"
			frame[6]=0 if mode=="draw" else 1
			g.online.apply_frame(frame)
		else:
			g.score_limit=1
			g._damage_bot(g.bots[0],500,false,null,Vector3.ZERO,4.2,Vector3.ZERO,true)
			g._check_result(0.0)
		var cfg=Career.read()
		print(mode," ",cfg.get_value("career","matches",0)," wins ",cfg.get_value("career","wins",0))
		if mode in ["custom","private"]:assert(not FileAccess.file_exists(Career.path))
		if mode=="solo":assert(cfg.get_value("career","kills")==1)
		if mode=="draw":assert(cfg.get_value("career","wins")==2 and cfg.get_value("career","matches")==3)
		g.free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.path))
	print("PASS stats across modes")
	quit()
