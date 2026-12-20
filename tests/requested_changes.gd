extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var vm = ClassDB.instantiate("T6Runtime")
	assert(vm.load_directory("res://gsc/sunset") > 0)
	assert(vm.compile_all(), str(vm.report()))
	assert(vm.link_all(), str(vm.report()))
	var host = preload("res://addons/t6_runtime/entity_host.gd").new(vm)
	for rank in range(4):
		var node := Node3D.new()
		root.add_child(node)
		var id: int = host.register(node)
		vm.execute("bo2_bots", "setup", [0, rank], id)
		vm.tick(0.0)
		vm.execute("bo2_bots", "bot_combat_think", [Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -10), true, 100], id)
		vm.tick(0.0)
		assert(vm.get_field(id, "fire") == 0, "Fired immediately")
		var minimum: float = float(vm.get_field(id, "reaction_min")) / 1000.0
		vm.tick(minimum - 0.002)
		vm.execute("bo2_bots", "bot_combat_think", [Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -10), true, 100], id)
		vm.tick(0.0)
		assert(vm.get_field(id, "fire") == 0, "Fired before reaction window")
		vm.tick(0.6)
		vm.execute("bo2_bots", "bot_combat_think", [Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -10), true, 100], id)
		vm.tick(0.0)
		assert(vm.get_field(id, "fire") != 0, "Did not fire after reaction window")
		node.free()
	var weapon = load("res://sunset/cast/honeybadger_viewmodel.glb").instantiate()
	root.add_child(weapon)
	var ap: AnimationPlayer = weapon.find_child("AnimationPlayer", true, false)
	for clip in ["reload", "reload_empty"]:
		ap.play(clip)
		ap.advance(0.5)
		ap.play("idle")
		ap.advance(0.0)
		for sk in weapon.find_children("*", "Skeleton3D", true, false):
			var idx: int = sk.find_bone("magazine0_jnt")
			if idx >= 0:
				assert(sk.get_bone_pose_position(idx).distance_to(sk.get_bone_rest(idx).origin) < 0.001, "Magazine failed to reset")
	weapon.free()
	print("PASS requested changes: four reaction windows and magazine reset after both reloads")
	quit()
