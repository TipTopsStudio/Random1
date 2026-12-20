extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	await physics_frame
	await physics_frame
	var space=g.get_world_3d().direct_space_state
	for ci in g.cars_list.size():
		var c=g.cars_list[ci]
		if not c.wreck:continue
		var top=(c.wreck.global_transform*c.wreck.get_aabb()).end.y
		var starts=[]
		var high=-100
		for x in range(-6,7):
			for z in range(-6,7):
				var p=c.center+Vector3(.1*x,2,.1*z)
				var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP*2,1))
				if hit and g.car_body_map.get(hit.collider,-1)==ci and hit.position.y>top+.01:
					starts.append(p)
					high=max(high,hit.position.y)
		print(ci," high ",high," top ",top," rays ",starts.size())
		assert(not starts.is_empty())
		var roof=space.intersect_ray(PhysicsRayQueryParameters3D.create(starts[0],starts[0]-Vector3.UP*2,1))
		g._spawn_bullet_hole(roof.position,roof.normal,roof.collider)
		var hole=g.bullet_holes.back()
		g._explode_car(ci)
		assert(not g.bullet_holes.has(hole))
		await physics_frame
		var hits=0
		var ghost=0
		for p in starts:
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP*2,1))
			if hit and hit.position.y>top+.01:ghost+=1
			if hit and hit.collider==c.wreck_body:hits+=1
		var above=c.center
		above.y=top+.04
		for axis in [Vector3.RIGHT,Vector3.FORWARD]:
			var ray=PhysicsRayQueryParameters3D.create(above-axis*1.2,above+axis*1.2,1)
			assert(space.intersect_ray(ray).is_empty())
		assert(ghost==0 and hits==starts.size())
		print("ghost ",ghost," hits ",hits)
	quit()
