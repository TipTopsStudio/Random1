extends Node3D

const EntityHost = preload("res://addons/t6_runtime/entity_host.gd")
var runtime: Object
var host: RefCounted
var target_id: int
var initial_score: int
var failed := false
var smoke := false

@onready var status: Label = $Overlay/Status
@onready var target: MeshInstance3D = $Target

func _ready() -> void:
	smoke = "--t6-smoke" in OS.get_cmdline_user_args()
	runtime = ClassDB.instantiate("T6Runtime") if ClassDB.class_exists("T6Runtime") else null
	if runtime == null:
		_fail("Could not load the T6 Runtime extension.")
		return
	runtime.load_directory("res://gsc/custom")
	if not runtime.compile_all() or not runtime.link_all():
		_fail(str(runtime.report().diagnostics))
		return
	host = EntityHost.new(runtime)
	target_id = host.register(target)
	runtime.execute("main", "main")
	runtime.execute("main", "mark_target", [], target_id)
	runtime.tick(0.0)
	initial_score = runtime.get_field(1, "score")

func _process(delta: float) -> void:
	if failed:
		return
	runtime.tick(delta)
	var report: Dictionary = runtime.report()
	if not report.diagnostics.is_empty():
		_fail(str(report.diagnostics))
		return
	var score = runtime.get_field(1, "score")
	var active: bool = runtime.get_field(target_id, "activated") == 1
	target.rotation.y += delta * float(active)
	status.text = "T6 Runtime\nGSC score: %s   Active threads: %d" % [score, report.active_threads]
	if smoke and report.active_threads == 0:
		if initial_score != 36 or score != 42 or not active:
			_fail("Unexpected GSC result: " + str(report))
			return
		print("PASS runtime demo: initial score 36, final score 42, scene node activated")
		get_tree().quit()

func _fail(message: String) -> void:
	failed = true
	status.text = message
	push_error(message)
	if smoke:
		get_tree().quit(1)
