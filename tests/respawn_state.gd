extends SceneTree
const C=preload("res://sunset/loadout.gd")
const Net=preload("res://sunset/online_play.gd")

func _initialize(): run.call_deferred()

func run():
	C.game_mode="ffa"
	C.bot_count=2
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	for i in 100: await process_frame
	g.prematch_active=false
	C.perk1_equip="Scavenger"
	var victim=g.bots[1]
	victim.body.position=Vector3(31.0,-1.45,1.0)
	var arrow=Node3D.new()
	g.add_child(arrow)
	g._embed_bolt(arrow,victim.body.position+Vector3.UP,Vector3.FORWARD,victim)
	var point=arrow.global_position
	g._damage_bot(victim,200)
	assert(g.scav_packs.size()==1 and victim.ragdoll_active)
	var pack=g.scav_packs[0].node
	victim.ragdoll_vel=Vector3.ZERO
	for i in 120:
		g._update_bot_ragdoll(victim,1.0/60)
		await process_frame
	victim.respawn_timer=0
	g._update_bots(0.01)
	assert(victim.alive and victim.body.visible and not victim.ragdoll_active)
	var corpse=pack.get_node("FallenOperator")
	assert(corpse.global_position.distance_to(pack.global_position)<1)
	assert(corpse.global_position.distance_to(victim.body.position)>1)
	g._update_embedded_bolts(0.01)
	assert(g.embedded_bolts[0].target==null and arrow.global_position==point)
	print("positions ",pack.global_position,corpse.global_position)
	g.an94_node.hide()
	g.cam.global_position=pack.global_position+Vector3(-0.25,3.5,0.4)
	g.cam.look_at(pack.global_position+Vector3.UP*0.3)
	if DisplayServer.get_name()!="headless":
		for i in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/respawn-scav.png")
	g.actor.position=pack.global_position
	g._update_scavenger_packs(0.01)
	await process_frame
	assert(not is_instance_valid(corpse))
	print("PASS scavenger body, pickup cleanup, detached remote bolt")
	Net.pending=[WebSocketPeer.new(),[0,["You","A","B"],"ffa",0,30]]
	var net=Net.new(g)
	g.online=net
	var a=[[500,0,500,0,0,0,8,0,156],100,0,0,0,0,0,true]
	var b=[[900,0,500,0,0,0,8,0,156],100,0,0,0,0,0,true]
	var me=[[],100,0,0,0,0,0,true]
	var frame=["play",50000,[me,a,b],[0,0,0],[],[],0]
	net.apply_frame(frame)
	g.active_weapon=1
	g.view_anim=g.deagle_anim
	g.perspective(false)
	var bolt=Node3D.new()
	g.add_child(bolt)
	g._embed_bolt(bolt,g.actor.position+Vector3.UP,Vector3.FORWARD,null,null,true)
	var death_point=bolt.global_position
	for i in 90:
		g.record_time+=1.0/60
		g._record_killcam_frame()
	me[1]=0
	frame[5]=[[2,1,0,0,false,0]]
	net.apply_frame(frame)
	g._begin_killcam()
	frame[5]=[]
	b[0][0]=1900
	net.apply_frame(frame)
	g._update_killcam(0.02)
	assert(g.kc_models[1].visible and not victim.visual.visible)
	assert(victim.body.position.x==19 and g.kc_models[1].position.x==9)
	g._end_killcam_and_respawn()
	g._update_player_death(0.02)
	assert(g.waiting_after_replay and not g.cam.get_cull_mask_value(2) and g.cam.position.y-g.actor.position.y>1.2)
	assert(victim.body.position.x==19 and victim.visual.visible and not g.kc_models[1].visible)
	me[6]=1
	me[1]=100
	net.apply_frame(frame)
	g._update_embedded_bolts(0.01)
	assert(not g.player_dead and g.active_weapon==0 and g.view_anim==g.an94_anim)
	assert(g.an94_node.visible and not g.deagle_node.visible and g.ammo==g.weapon_ammo[0])
	assert(bolt.global_position==death_point and not g.embedded_bolts.back().on_player)
	print("PASS live positions through replay, skip camera, primary spawn, detached player bolt")
	net.ai=[2]
	b[1]=0
	frame[5]=[[2,1,2,0,false,0]]
	net.apply_frame(frame)
	frame[5]=[]
	victim.respawn_timer=0
	g._update_bots(0.02)
	assert(not victim.alive and victim.body.collision_layer==0)
	b[1]=100
	b[6]=1
	b[0]=[]
	net.apply_frame(frame)
	assert(victim.alive and victim.body.visible and victim.body.collision_layer==g.ENEMY_MASK)
	print("PASS host bot waits for server life")
	g.online=null
	g.active_weapon=1
	g.view_anim=g.deagle_anim
	g.perspective(false)
	g.player_hp=0
	g._start_player_death(g.bots[0],"Desert Eagle",false)
	g._end_killcam_and_respawn()
	assert(g.active_weapon==0 and not g.player_dead and g.actor.collision_layer==2)
	assert(g.cam.position.y>g.actor.position.y+1.3 and g.cam.get_cull_mask_value(2)==false)
	print("PASS offline primary and first person camera")
	g.free()
	quit()
