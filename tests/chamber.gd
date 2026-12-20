extends SceneTree
const C = preload("res://sunset/loadout.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const POV = preload("res://sunset/chamber_view.gd")
func _initialize(): run.call_deferred()

func run():
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	menu._show_screen(menu.Screen.CUSTOM_GAME)
	var lobby=menu.custom_panel
	lobby.tabs[0].pressed.emit()
	lobby.modes[5].pressed.emit()
	assert(C.game_mode=="chamber" and not lobby.fields.time.get_parent().visible)
	if DisplayServer.get_name()!="headless":
		for i in 12: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/chamber-menu.png")
	menu.free()
	C.bot_count=3
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g._begin_prematch()
	g.prematch_timer=0.01
	for i in 80: await process_frame
	g.set_physics_process(false)
	assert(g.slot_defs[0].key=="deagle" and g.ammo==1 and g.reserve==0 and g.lethal_ammo==0 and g.tactical_ammo==0)
	assert(g.bots.size()==3 and g.team_spawns==null and g.bots[0].ammo==1)
	var sample=POV.sample(g,0)
	var origin=g.cam.global_position
	g.cam.global_position=Vector3.UP*80
	g._fire()
	g._start_reload()
	assert(g.ammo==0 and not g.reloading)
	g.player_melee_active=true
	g._damage_bot(g.bots[2],150,false,null,Vector3.ZERO,4.2,Vector3.ZERO,true)
	g.player_melee_active=false
	assert(g.ammo==1 and g.player_score==10)
	g.shot_timer=0
	g._fire()
	g._damage_bot(g.bots[1],1,false,null,Vector3.ZERO,4.2,Vector3.ZERO,true)
	assert(g.ammo==1 and g.player_score==20 and g.current_killstreak==0)
	g.match_time_left=0
	g._check_result(0.01)
	assert(g.match_winner=="")
	g.bots[1].alive=true
	g.bots[1].hp=100
	g.player_deaths=2
	g._start_player_death(g.bots[0],"Desert Eagle",false)
	g._physics_process(0.01)
	assert(g.spectator.target==g.bots[0] and not g.bots[0].body.visible)
	g.spectator.cycle(g,1)
	g._physics_process(0.01)
	assert(g.spectator.target==g.bots[1] and g.bots[0].body.visible)
	g._end_killcam_and_respawn()
	g._fire()
	assert(g.player_dead and g.ammo==1 and g.actor.collision_layer==0)
	if DisplayServer.get_name()!="headless":
		for i in 6: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/chamber-watch.png")
	print("PASS local ammo, knife, one hit, lives and spectator controls")
	var clients={}
	for i in [1,2,3,4]: clients[i]={"ws":WebSocketPeer.new(),"nickname":str(i)}
	var r=Round.new({"ids":[1,2,3,4],"mode":"chamber","private":true,"level":0},clients,0)
	r.phase="play"
	for i in clients: r.receive(i,"loaded",0)
	r.receive(2,JSON.stringify(sample),50)
	assert(r.rows[1][9].size()==19)
	r.receive(1,"[1,0]",100)
	r.receive(1,"[2,0,2,0,1,0,0]",102)
	assert(r.rows[0][8]==1 and r.rows[0][4]==10 and r.rows[2][1]==0)
	r.receive(1,"[1,0]",200)
	r.receive(1,"[1,0]",1000)
	r.receive(1,"[2,0,1,0,40,0,0]",1001)
	assert(r.rows[1][1]==100 and r.rows[0][8]==0)
	r.receive(1,"[2,0,1,0,150,0,-1]",1100)
	assert(r.rows[0][8]==1 and r.rows[0][4]==20)
	r.tick(6000)
	assert(r.rows[1][8]==1 and r.rows[1][6]==1 and r.phase=="play")
	r.rows[0][3]=2
	r.hit(2,0,100,false,6100,-3)
	r.tick(12000)
	r.receive(1,"[2,0,1,1,150,0,-1]",12001)
	assert(r.rows[0][1]==0 and r.rows[1][1]==100)
	Net.pending=[WebSocketPeer.new(),[0,["Local","A","B","C"],"chamber",0,0]]
	g.online=Net.new(g)
	r.rows[1][9]=sample.slice(2)
	r.rows[1][0]=[0,0,0,0,0,0,0,0,156]
	g.online.apply_frame(["play",0,r.rows,[0,0,0],[],[],0])
	g.spectator.cycle(g,-1)
	g.spectator.follow(g,0.01)
	assert(g.cam.global_position.distance_to(origin)<0.002)
	r.rows[1][3]=3
	r.rows[2][3]=3
	r.tick(13000)
	assert(r.winner==1 and r.phase=="end")
	print("PASS relay ammo, lives, read-only POV and eliminated points winner")
	g.online=null
	g.free()
	quit()
