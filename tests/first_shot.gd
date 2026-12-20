extends SceneTree
func _initialize(): run.call_deferred()
func counts():
	var counters=PackedInt32Array()
	for metric in [Performance.PIPELINE_COMPILATIONS_MESH,Performance.PIPELINE_COMPILATIONS_SURFACE,Performance.PIPELINE_COMPILATIONS_DRAW,Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		counters.append(int(Performance.get_monitor(metric)))
	return counters
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.pitch=-0.55
	for i in 245: await RenderingServer.frame_post_draw
	for shot in 3:
		var prev=counts()
		var frames=[]
		var before=g.ammo
		var t=Time.get_ticks_usec()
		g._fire()
		var cost=Time.get_ticks_usec()-t
		assert(g.ammo==before-1)
		for i in 24:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			frames.append((now-t)/1000.0)
			t=now
		print("shot ",shot," cpu us ",cost," worst ms ",frames.max()," pipeline ",prev," -> ",counts()," holes ",g.bullet_holes.size())
		for i in 45: await RenderingServer.frame_post_draw
	quit()