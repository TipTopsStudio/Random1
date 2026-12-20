extends SceneTree
const Config=preload("res://sunset/loadout.gd")
const Online=preload("res://sunset/online_play.gd")
func _initialize():run.call_deferred()
func run():
	Config.game_mode="ffa"
	Config.bot_count=5
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	await physics_frame
	await physics_frame
	Config.perk2_equip="Quickdraw"
	g.prematch_active=false
	g._damage_bot(g.bots[0],500)
	g.player_melee_active=true
	g._damage_bot(g.bots[1],500,false,null,Vector3.ZERO,4.2,Vector3.ZERO,true)
	g.player_melee_active=false
	g._damage_bot(g.bots[2],500,false,null,Vector3.ZERO,4.2,Vector3.ZERO,false,"crossbow")
	assert(g.current_killstreak==3 and g.gun_killstreak==0 and g.streak_ready.uav)
	for i in 29:g._on_player_killstreak_progress(false,true)
	g._on_player_killstreak_progress(false,false)
	assert(not g.streak_ready.moab and not g.medal_queue.any(func(m):return m.title=="NUCLEAR"))
	g._damage_bot(g.bots[3],500,false,null,Vector3.ZERO,4.2,Vector3.ZERO,true)
	assert(g.streak_ready.moab and g.gun_killstreak==30)
	for title in ["BLOODTHIRSTY","MERCILESS","RUTHLESS","RELENTLESS","BRUTAL","NUCLEAR"]:
		assert(g.medal_queue.filter(func(m):return m.title==title).size()==1)
	print("PASS mixed streak and medals")
	assert(g.sounds["bo2_streaks_moab_keypad"].get_length()<.22)
	g._activate_killstreak("moab")
	var pulses=[]
	for i in 1200:
		g._update_killstreaks(1./60)
		if g.moab_active:break
		if g.moab_countdown>0:
			assert(g.moab_audio.stream==g.sounds["bo2_streaks_moab_pulse"])
			if not pulses.has(g.moab_last_sec):pulses.append(g.moab_last_sec)
	assert(pulses.size()==10 and g.moab_audio.stream==g.sounds["bo2_streaks_moab_detonation"])
	assert(g.gun_killstreak==30 and not g.streak_ready.moab and not g.bots[4].alive)
	print("PASS keypad, countdown ",pulses," blast ",g.moab_audio.stream.get_length())
	var net_setup=[0,["A","B"],"ffa",0,100]
	Online.pending=[WebSocketPeer.new(),net_setup]
	var client=Online.new(g)
	client.latest=[[[]],[[]]]
	g.online=client
	for key in ["rpg7","bknife","crossbow","equipment","an94"]:
		var source=client.weapons.find_custom(func(w):return w.key==key)
		client.event([2,0,1,0,false,source])
	g.online=null
	assert(g.gun_killstreak==31)
	g._start_player_death(null,"TEST",false)
	assert(g.gun_killstreak==0 and g.current_killstreak==0)
	print("PASS online attribution and death reset")
	quit()
