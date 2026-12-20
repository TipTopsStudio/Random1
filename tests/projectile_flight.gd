extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game=load("res://sunset/play.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	game.cam.global_transform=Transform3D(Basis.IDENTITY,Vector3.UP*60)
	for key in ["crossbow","bknife","rpg7"]:
		game._spawn_special_projectile(key)
		var shot=game.projectiles[0]
		var origin: Vector3=shot.pos
		var speed: float={"crossbow":76.0,"bknife":48.0,"rpg7":36.0}[key]
		var gravity: float={"crossbow":5.0,"bknife":3.6,"rpg7":1.6}[key]
		assert(is_equal_approx(shot.vel.length(),speed))
		for distance in [10,20,30]:
			while origin.z-shot.pos.z < distance:
				game._update_projectiles(1.0/60)
				assert(game.projectiles.size()==1)
			var drop: float=origin.y-shot.pos.y
			var t: float=distance/speed
			assert(drop>0 and abs(drop-0.5*gravity*t*t)<0.1)
			print(key," ",distance,"m drop ",snappedf(drop,0.001))
		shot.node.queue_free()
		game.projectiles.clear()
	print("PASS projectile flight")
	quit()
