extends SceneTree
# Regression trace for gsc/custom only. Compare every supplied checkpoint.
func _initialize() -> void:
	var vm = ClassDB.instantiate("T6Runtime")
	if vm == null or vm.load_directory("res://gsc/custom") != 2 or not vm.compile_all() or not vm.link_all() or vm.execute("main", "main") <= 0:
		printerr("Fixture setup failed")
		quit(2)
		return
	var failed := false
	var trace := []
	for step in [[0.0, 36], [0.0, 36], [0.125, 36], [0.0, 42]]:
		vm.tick(step[0])
		var actual = vm.get_field(1, "score")
		var match_score: bool = actual == step[1]
		trace.append({"tick": trace.size(), "seconds": step[0], "expected": step[1], "actual": actual, "pass": match_score})
		if not match_score:
			failed = true
	print("FIXTURE_TRACE ", JSON.stringify(trace))
	quit(1 if failed else 0)
