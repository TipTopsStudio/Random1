extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	await physics_frame
	await physics_frame
	var a=g.actor
	var dir=Vector3(.258819,0,.965926)
	var axis=Vector3(dir.z,0,-dir.x)
	var base=Vector3(1.29,0,-14.35)
	var space=g.get_world_3d().direct_space_state
	# Clear air alongside the blue-house hedge, facing the sign and truck.
	for origin in [Vector3(-12.68,-0.04,-7.25),Vector3(-12.55,-0.05,-7.65),Vector3(-12.2,-0.10,-7.2)]:
		var forward: Vector3 = origin.direction_to(Vector3(-5.45,-1.55,-13.0))
		for offset in [-0.10,0.0,0.10]:
			var ray := PhysicsRayQueryParameters3D.create(origin,origin+(forward+Vector3.UP*offset)*4.0,1 | g.WINDOW_MASK | g.ENEMY_MASK)
			ray.exclude = g.player_clip_rids
			assert(space.intersect_ray(ray).is_empty())
	for sign in g.no_vault:
		var center=sign.global_position
		var fwd=sign.global_basis.z
		center.y=-.68
		for side in [-1.,1.]:
			a.position=center+fwd*.8*side-Vector3.UP*.85
			a.rotation.y=atan2(fwd.x*side,fwd.z*side)
			assert(g._crosses_no_vault(center+fwd*side,center-fwd*side))
			assert(g._find_mantle_target().is_empty())
		if "Bush" in sign.get_parent().name:
			var q=PhysicsRayQueryParameters3D.create(center+fwd*.52,center-fwd*.52,1)
			var wall=space.intersect_ray(q)
			assert(not wall.is_empty())
			q.exclude=g.player_clip_rids
			print("hedge after clip exclusion ",space.intersect_ray(q))
			assert(space.intersect_ray(q).is_empty())
	for side in [1.,-1.]:
		a.position=base-dir*2.5-Vector3.UP*1.4 if side>0 else base+dir*.65-Vector3.UP*.88
		for i in 70:
			a.velocity=Vector3.DOWN*2
			a.move_and_slide()
		var peak=0.
		var start_y=a.position.y
		for i in 175:
			var prev=a.position
			a.velocity=dir*5*side-Vector3.UP*.1
			g._move_with_step_up(a,1./240,true)
			peak=max(peak,abs(a.position.y-prev.y))
		print("ramp ",side," peak ",peak," from ",start_y," to ",a.position.y)
		assert(peak<.035 and (a.position.y-start_y)*side>.55)
	a.position=Vector3(3.2,-1,-9)
	g.stair_climb_grace=0.
	a.rotation.y=PI+.26
	var t=Time.get_ticks_usec()
	for i in 240: g._mantle_hint(1./240)
	print("cached truck hint us/tick ",(Time.get_ticks_usec()-t)/240)
	print("PASS map movement")
	quit()
