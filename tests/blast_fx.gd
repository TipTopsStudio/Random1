extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	for one in g.bots: one.kit.perks = [] # random ones would change the numbers
	current_scene=g
	for i in 155: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	var orig=g.slot_stats[g.active_weapon]
	g.slot_stats[g.active_weapon]={"key":"bknife"}
	g._update_crosshair(.016,0)
	assert(g.knife_reticle.visible)
	for tick in g.crosshair_ticks: assert(not tick.visible)
	var center=g.cam.global_position-g.cam.global_basis.z*6-Vector3.UP*1.3
	for kind in ["rpg7","crossbow","grenade"]:
		g._blast_visual(center,kind)
		for i in 190:
			g._update_fx_particles(1./60)
			g._update_tracers(1./60)
			if i in [9,32,67] and DisplayServer.get_name()!="headless":
				for j in 4:await RenderingServer.frame_post_draw
				var img=root.get_texture().get_image()
				img.resize(768,432)
				img.save_png("res://build/"+kind+str(i)+".png")
		assert(g.fx_particles.is_empty())
		print("PASS ",kind)
	g.slot_stats[g.active_weapon]=orig
	g._update_crosshair(.016,0)
	assert(not g.knife_reticle.visible)
	for tick in g.crosshair_ticks: assert(tick.visible)
	g._spawn_special_projectile("rpg7")
	for i in 12:
		g._update_tracers(1./60)
		g._update_fx_particles(1./60)
	if DisplayServer.get_name()!="headless":
		for j in 3:await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.resize(768,432)
		img.save_png("res://build/smoke_test.png")
		g.cam.position += g.cam.global_basis.x*2.8
		g.cam.rotate_y(0.55)
		for j in 3:await RenderingServer.frame_post_draw
		img=root.get_texture().get_image()
		img.resize(768,432)
		img.save_png("res://build/smoke_side.png")
	assert(g.fx_particles.size()>5)
	for i in 540:
		g._update_tracers(1./60)
		g._update_fx_particles(1./60)
	assert(g.projectiles.is_empty() and g.fx_particles.is_empty())
	print("PASS reticle switch and live RPG cleanup")
	var net=preload("res://sunset/online_play.gd")
	net.pending=[WebSocketPeer.new(),[0,["local","remote"],"tdm",0,100]]
	var client=net.new(g)
	for tag in [[0,100,24],[100,0,16],[0,0,19]]:
		client.event([5,1,0,100,0,tag[0],tag[1],0])
		assert(g.fx_particles.filter(func(f):return f.has("ember")).size()==tag[2])
		g._update_fx_particles(4.0)
	print("PASS remote RPG, bolt and grenade events")
	quit()
