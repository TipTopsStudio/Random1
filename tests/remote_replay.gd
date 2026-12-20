extends SceneTree
const Net = preload("res://sunset/online_play.gd")
const Config = preload("res://sunset/loadout.gd")

func _initialize(): run.call_deferred()

func run():
	Config.game_mode = "ffa"
	Config.bot_count = 1
	var original := Engine.max_physics_steps_per_frame
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(),[0,["Local","Remote"],"ffa",0,30]]
	var net := Net.new(g)
	g.online = net
	g.bots[0].bot_name = net.names[1]
	var pistol := net.weapons.find_custom(func(w):return w.key=="p99")
	var rifle := net.weapons.find_custom(func(w):return w.key=="honeybadger")
	var remote := [[100,50,100,0,0,0,0,rifle,156],100,0,0,0,0,0,true]
	var local := [[0,50,0,0,0,0,0,0,156],100,0,0,0,0,0,true]
	var frame := ["play",500000,[local,remote],[0,0,0],[],[],0]
	net.apply_frame(frame)
	for i in 400:
		g.record_time += 1.0/60
		g._record_killcam_frame()
		await process_frame
	remote[1]=0
	frame[5]=[[2,0,1,0,false,0]]
	net.apply_frame(frame)
	assert(g.current_killstreak==1 and Engine.time_scale==1 and g.finish_left<0 and g.finale.is_empty())
	assert(Engine.max_physics_steps_per_frame>=16)
	var start := Engine.get_physics_frames()
	var seconds := 0.0
	while seconds < 0.999:
		await process_frame
		seconds += g.get_process_delta_time()
	assert(Engine.get_physics_frames()-start>=239 and Engine.time_scale==1)
	print("PASS ordinary online kill, normal clock and ",Engine.get_physics_frames()-start," physics ticks")
	remote[1]=100
	remote[6]=1
	frame[5]=[]
	net.apply_frame(frame)
	g.kc_frames.clear()
	for i in 190:
		if i==100:
			remote[0][7]=pistol
			remote[0][6]=1 | (420 << 5)
			remote[0][4]=15*4000 # gold
			net.apply_frame(frame)
		g.record_time+=1.0/60
		g._record_killcam_frame()
	local[1]=0
	frame[5]=[[1,1],[2,1,0,0,false,pistol]]
	net.apply_frame(frame)
	g.record_time+=1.35
	g.death_timer=0.0
	g._begin_killcam()
	assert(g.kc_weapon_id==rifle)
	for i in 172:
		g._update_killcam(1.0/60)
		assert(is_equal_approx(g.kc_cursor,minf((i+1)/60.0,g._span(g.kc_play_frames))))
		assert(g.kc_vm_anim.speed_scale==1.0 and Engine.time_scale==1.0)
	assert(absf(g.cam.fov-42)<0.1)
	assert(g.kc_weapon_id==pistol and g.kc_camo==15 and g.kc_vm.visible and g.kc_vm_anim and g.kc_vm_fire_t>0)
	print("PASS remote death replay rifle to gold pistol ",g.kc_vm.name," ",g.kc_sound)
	g._end_killcam_and_respawn()
	g._update_player_death(0.05)
	assert(not g.killcam_active and g.player_dead)
	print("PASS 1x killcam and skip while awaiting server respawn")
	g.record_time = g.last_eliminations.Remote.when
	frame[0]="end"
	frame[5]=[]
	frame[6]=2
	net.apply_frame(frame)
	assert(net.tick(0.01) and Engine.time_scale==1 and g.finish_left>0)
	for i in 121:
		if g.finale.is_empty(): g._check_result(1.0/60)
	assert(Engine.time_scale==1 and not g.finale.is_empty())
	for i in 200: g._play_final(1.0/60)
	assert(g.kc_weapon_id==pistol and g.final_gun==g.kc_vm)
	print("PASS remote final weapon, live time unaffected")
	g.free()
	assert(Engine.max_physics_steps_per_frame==original)
	quit()
