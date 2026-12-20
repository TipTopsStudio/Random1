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
	# Upstairs street-facing Yellow House window. Normal points into the bedroom.
	var normal := Vector3(.965926,0,-.258819)
	var tangent := Vector3(-normal.z,0,normal.x)
	var sill := Vector3(15.09,2.95,-1.515)
	var count := 0
	for offset in [0,-.5,.5,-.85,.85]:
		for distance in [.44,.6,.85,1.05]:
			for angle in [0,-25,25]:
				a.global_position=sill+tangent*offset+normal*distance-Vector3.UP*.94
				a.rotation.y=atan2(normal.x,normal.z)+deg_to_rad(angle)
				var forward:Vector3=-a.basis.z
				var crossing:Vector3=a.global_position+forward*distance/(-forward.dot(normal))
				if absf((crossing-sill).dot(tangent))>1.2:
					continue # Aimed at the wall outside the opening.
				g._handle_jump()
				assert(g.mantling)
				for frame in 90:
					g._update_mantle(1.0/60)
					if not g.mantling: break
				assert(not g.mantling and (sill-a.global_position).dot(normal)>.48)
				# Angled exits can land directly on the narrow awning.
				if a.velocity.is_zero_approx():
					var down=PhysicsRayQueryParameters3D.create(a.position,a.position-Vector3.UP*.1,1)
					assert(not g.get_world_3d().direct_space_state.intersect_ray(down).is_empty())
				else:
					assert(a.velocity.dot(normal)<-2.0)
				count+=1
	assert(count==56)
	for offset in [-.6,0,.6]:
		a.global_position=sill+tangent*offset-normal*.5-Vector3.UP*.9
		a.rotation.y=atan2(-normal.x,-normal.z)
		g._handle_jump()
		assert(g.mantling)
		g._update_mantle(g.mantle_dur)
		assert((a.global_position-sill).dot(normal)>.48)
		count+=1
	for id in [3,4]:
		var bush=g.get_node("PlayerClips/TallBushClips/BushClip_t5_foliage_hedge_rounded01_"+str(id))
		var ray=PhysicsRayQueryParameters3D.create(bush.position+Vector3.UP*2,bush.position,1)
		assert(g.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")==bush)
	print("PASS Yellow House window ",count," vaults and both ground hedges")
	quit()
