extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	await physics_frame
	await physics_frame
	g.prematch_active=false
	g.third=false
	for key in ["uav","swarm","lightning","moab"]:
		g._ensure_streak_vm(key)
		var vm=g.streak_vm_nodes[key]
		var ap=g.streak_vm_anims[key]
		var skel=vm.find_child("Skeleton3D",true,false)
		g._begin_streak_raise(key)
		assert(vm.visible)
		for clip in ap.get_animation_list():
			ap.play(clip)
			for i in 11:
				ap.seek(ap.get_animation(clip).length*i/10.0,true)
				for side in ["le","ri"]:
					var bone=skel.find_bone("j_shoulder_"+side)
					assert(bone>=0)
					var masked=(key=="uav" and side=="le") or (key=="swarm" and side=="ri")
					assert((skel.get_bone_pose_scale(bone).length()<.001)==masked)
		g._cancel_streak_anim()
		assert(not vm.visible and (g.an94_node.visible or g.deagle_node.visible))
		print("PASS ",key," ",ap.get_animation_list())
	quit()
