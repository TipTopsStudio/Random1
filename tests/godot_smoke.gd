extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var vm = ClassDB.instantiate("T6Runtime")
	if vm == null:
		_fail("Native class registration")
		return
	if vm.load_directory("res://gsc/custom") != 2 or not vm.compile_all() or not vm.link_all():
		_fail(str(vm.report()))
		return
	if vm.execute("main", "main") <= 0:
		_fail(str(vm.report()))
		return
	vm.tick(0)
	if vm.get_field(1, "score") != 36 or vm.report().outcomes[0].result != 36:
		_fail("Native result")
		return
	vm.tick(0)
	if vm.report().active_threads != 2:
		_fail("Suspended threads")
		return
	var threads: Array = vm.inspect_threads()
	if threads.size() != 2 or threads[0].frames.is_empty():
		_fail("Debugger thread inspection")
		return
	vm.tick(0.125)
	if vm.get_field(1, "score") != 36:
		_fail("Event ordering")
		return
	vm.tick(0)
	if vm.get_field(1, "score") != 42:
		_fail("Event resumption")
		return
	var node := Node3D.new()
	root.add_child(node)
	var host := preload("res://addons/t6_runtime/entity_host.gd").new(vm)
	var id: int = host.register(node)
	vm.execute("main", "mark_target", [], id)
	vm.tick(0)
	if id <= 2 or vm.get_field(id, "activated") != 1:
		_fail("Node3D-backed script entity")
		return
	node.free()
	if vm.execute("main", "mark_target", [], id) != 0:
		_fail("Node3D lifecycle")
		return
	if vm.append_directory("res://gsc/arena") != 4 or not vm.compile_all() or not vm.link_all():
		_fail("Multiple source libraries did not compile and link")
		return
	if vm.append_directory("res://gsc/custom") != 4 or vm.compile_all():
		_fail("Duplicate imported script paths should be reported")
		return
	if not vm.set_dvar("TEST_MODE", 3) or vm.get_dvar("test_mode") != "3":
		_fail("Godot-to-GSC dvar bridge")
		return
	print("PASS Godot integration: source return 36, event result 42, Node3D entity lifecycle")
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
