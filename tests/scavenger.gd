extends SceneTree
const Config=preload("res://sunset/loadout.gd")
func _initialize(): run.call_deferred()
func run():
	Config.game_mode="ffa"
	Config.bot_count=1
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	for i in 150: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.prematch_active=false
	Config.perk1_equip="Scavenger"
	var victim=g.bots[0]
	victim.body.position=Vector3(16.5,2.02,-1.5)
	var pos:Vector3=victim.body.position
	g._damage_bot(victim,500)
	assert(g.scav_packs.size()==1)
	var pack=g.scav_packs[0].node
	assert(pack.find_children("*","Light3D",true,false).is_empty())
	var start=pack.global_transform
	g.actor.position=pos+Vector3.RIGHT*5
	for i in 120: g._update_scavenger_packs(1./60)
	assert(pack.global_transform==start)
	var model=pack.get_child(0)
	assert(is_equal_approx(model.rotation.x,PI/2))
	var bottom=INF
	var parts=pack.find_children("*","MeshInstance3D",true,false)
	assert(parts.size()==2)
	for part in parts:
		var bounds=part.global_transform*part.get_aabb()
		bottom=minf(bottom,(model.transform*part.transform*part.get_aabb()).position.y)
		print(part.name," size ",bounds.size)
		assert(bounds.size.length()<0.95 and bounds.size.length()>0.1)
		assert(bounds.end.y<pos.y+0.75)
	assert(absf(bottom)<.001)
	var floor_hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.9,pos-Vector3.UP*12,1))
	assert(pack.global_position.distance_to(floor_hit.position)<.001)
	victim.body.hide()
	g.cam.global_position=pack.global_position+Vector3(1.1,.7,.35)
	g.cam.fov=44
	g.cam.look_at(pack.global_position+Vector3.UP*.18)
	if DisplayServer.get_name()!="headless":
		for i in 10:await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.resize(768,432)
		img.save_png("res://build/scavenger.png")
	g.actor.global_position=pack.global_position
	g.reserve=0
	g.weapon_reserve[1]=0
	g.lethal_ammo=0
	g.tactical_ammo=0
	g._update_scavenger_packs(.016)
	assert(g.scav_packs.is_empty() and g.reserve>0 and g.weapon_reserve[1]>0)
	assert(g.lethal_ammo==1 and g.tactical_ammo==1)
	Config.perk1_equip="Marathon"
	g._spawn_scavenger_pack(pos)
	assert(g.scav_packs.is_empty())
	print("PASS drop, scale, ammo, equipment, perk gate")
	quit()
