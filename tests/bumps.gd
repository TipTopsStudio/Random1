extends SceneTree
# Pushing at an angle into walls and bumps that used to hold the player still.
var g
func _initialize(): run.call_deferred()
func run():
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	g.set_process(false)
	for i in 10: await physics_frame
	for b in g.bots:
		b.body.collision_layer = 0
		b.body.global_position.y = -200
	await physics_frame
	await physics_frame
	# place, direction
	for spot in [[Vector3(22.31,-1.46,-5.35), PI/2], [Vector3(-16.2,-1.63,-21.89), PI], [Vector3(35.65,-1.48,-28.73), PI], [Vector3(12.07,-1.36,-16.62), 0.0], [Vector3(-44.25,-1.63,-12.04), -PI/2], [Vector3(8.59,-1.62,-24.87), PI]]:
		for speed in [2.0, 4.8, 7.2]:
			var went := push(spot[0], Vector3(sin(spot[1]), 0, cos(spot[1])) * speed, 0.5)
			print(spot[0], " at ", speed, " went ", snappedf(went, 0.01))
			assert(went > 0.1 * speed * 0.5, "held at %s" % spot[0])
	# The sloped lip beside the yellow house.
	for way in [[Vector3(-20.17,-1.0,-8.95), Vector3(-0.87,0,-0.49)], [Vector3(-18.98,-1.02,-8.73), Vector3(0.74,0,0.67)]]:
		for speed in [1.0, 2.0, 4.8]:
			var went := push(way[0], way[1].normalized() * speed, 0.5)
			print("lip at ", speed, " went ", snappedf(went, 0.01))
			assert(went > 0.2 * speed * 0.5, "held at the lip")
	print("PASS bumps")
	quit()
func push(at: Vector3, want: Vector3, time: float) -> float:
	g.actor.global_position = at
	g.actor.velocity = Vector3.ZERO
	g.step_up_debt = 0.0
	g.step_probe_wait = 0.0
	for i in int(time * 240):
		g.floor_grace = 0.18 if g.actor.is_on_floor() else maxf(0.0, g.floor_grace - 1.0 / 240)
		g._walk(want, 1.0 / 240)
	var gone: Vector3 = g.actor.global_position - at
	return Vector2(gone.x, gone.z).length()
