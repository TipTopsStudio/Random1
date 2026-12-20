extends Node3D

const EntityHost = preload("res://addons/t6_runtime/entity_host.gd")
const ArenaMap = preload("res://examples/bot_arena_map.gd")
const STARTS := [Vector3(-8, 0, -3), Vector3(8, 0, -3), Vector3(1, 0, 5)]
const OBSERVER_ROUTE := [
	Vector3(-3, 0, -5), Vector3(-2, 0, 4), Vector3(3, 0, 4),
	Vector3(8, 0, 5), Vector3(9, 0, -5), Vector3(-9, 0, -5),
]
const PATROL := Color("#68dac4")
const CHASE := Color("#ff775e")
const SEARCH := Color("#ffce78")
const PLAYER := Color("#82b7ff")
const PLAYER_START := Vector3(-9, 0, -5)
const SENSOR_RANGE := 6.5

class Bot:
	var node: Node3D
	var marker: StandardMaterial3D
	var label: Label3D
	var id: int
	var state := "patrol"
	var goal := Vector3.ZERO
	var waypoints := PackedVector3Array()
	var waypoint := 0
	var goal_cell := Vector2i(999, 999)

@onready var arena: ArenaMap = $Map

var _runtime: Object
var _host: RefCounted
var _bots: Array[Bot] = []
var _player: Node3D
var _camera: Camera3D
var _path_mesh := ImmediateMesh.new()
var _path_material: StandardMaterial3D
var _cards: Array[Label] = []
var _mode_button: Button
var _message: Label
var _tags := 0
var _observer := true
var _observer_step := 0
var _observer_path := PackedVector3Array()
var _observer_waypoint := 0
var _think_clock := 0.0
var _tag_grace := 0.0
var _failed := false
var _smoke := false
var _smoke_frames := 0


func _ready() -> void:
	_smoke = "--bot-arena-smoke" in OS.get_cmdline_user_args()
	_build_camera()
	_build_hud()
	if not ClassDB.class_exists("T6Runtime"):
		_fail("The T6 Runtime extension could not be loaded.")
		return
	_runtime = ClassDB.instantiate("T6Runtime")
	_runtime.load_directory("res://gsc/arena")
	if not _runtime.compile_all() or not _runtime.link_all():
		_fail(str(_runtime.report().diagnostics))
		return

	_host = EntityHost.new(_runtime)
	_player = Node3D.new()
	add_child(_player)
	_make_marker(_player, PLAYER, "YOU")
	for index in STARTS.size():
		var bot := Bot.new()
		bot.node = Node3D.new()
		add_child(bot.node)
		var visuals := _make_marker(bot.node, PATROL, "B%d" % (index + 1))
		bot.marker = visuals[0]
		bot.label = visuals[1]
		bot.id = _host.register(bot.node)
		_bots.append(bot)
	_reset()


func _physics_process(delta: float) -> void:
	if _failed:
		return
	if _smoke:
		_smoke_frames += 1
		if _smoke_frames == 3:
			_run_smoke()
		return

	var input := Vector3(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
			- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
			- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if input.length_squared() > 0.0:
		_set_observer(false)
		_move_player(input.normalized() * 5.4 * delta)
	elif _observer:
		_drive_observer(delta)

	_think_clock += delta
	if _think_clock >= 0.10:
		_think(_think_clock)
		_think_clock = 0.0
		if _failed:
			return
	_tag_grace = maxf(0.0, _tag_grace - delta)
	for bot in _bots:
		_move_bot(bot, delta)
		if _tag_grace == 0.0 and bot.state == "chase" and bot.node.position.distance_to(_player.position) < 0.62:
			_tags += 1
			if not _observer:
				_player.position = PLAYER_START
			_tag_grace = 1.25
			break
	_draw_paths()


func _unhandled_key_input(event: InputEvent) -> void:
	if _failed or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_TAB:
			_set_observer(not _observer)
			get_viewport().set_input_as_handled()
		KEY_R:
			_reset()
			get_viewport().set_input_as_handled()


func _reset() -> void:
	_player.position = PLAYER_START
	_observer_step = 0
	_observer_path.clear()
	_tags = 0
	_tag_grace = 1.25
	_think_clock = 0.10
	for index in _bots.size():
		var bot := _bots[index]
		bot.node.position = STARTS[index]
		bot.waypoints.clear()
		bot.waypoint = 0
		bot.goal_cell = Vector2i(999, 999)
		_runtime.execute("brain", "init", [index], bot.id)
	_runtime.tick(0.0)
	_set_observer(_observer)
	_update_hud()


func _think(delta: float) -> void:
	for bot in _bots:
		var visible := arena.can_see(bot.node.position, _player.position, SENSOR_RANGE)
		_runtime.set_field(bot.id, "goal", null)
		if _runtime.execute("brain", "think", [bot.node.position, _player.position, visible], bot.id) == 0:
			_fail(str(_runtime.report().diagnostics))
			return
	_runtime.tick(delta)
	for bot in _bots:
		var state = _runtime.get_field(bot.id, "state")
		var goal = _runtime.get_field(bot.id, "goal")
		if not (state is String and goal is Vector3):
			_fail("Invalid bot decision. " + str(_runtime.report().diagnostics))
			return
		bot.state = state
		_set_goal(bot, goal)
		var color := _state_color(bot.state)
		bot.marker.albedo_color = color
		bot.label.modulate = color.lightened(0.26)
	_update_hud()


func _set_goal(bot: Bot, goal: Vector3) -> void:
	bot.goal = goal
	var cell := arena.cell_of(goal)
	if cell != bot.goal_cell:
		bot.goal_cell = cell
		bot.waypoints = arena.route(bot.node.position, goal)
		bot.waypoint = 0
		if bot.waypoints.size() > 1 and arena.can_travel(bot.node.position, bot.waypoints[1], 0.25):
			bot.waypoint = 1


func _move_player(offset: Vector3) -> void:
	var x := _player.position + Vector3(offset.x, 0.0, 0.0)
	if arena.can_stand(x, 0.26):
		_player.position = x
	var z := _player.position + Vector3(0.0, 0.0, offset.z)
	if arena.can_stand(z, 0.26):
		_player.position = z


func _drive_observer(delta: float) -> void:
	var goal: Vector3 = OBSERVER_ROUTE[_observer_step]
	if _observer_path.is_empty():
		_observer_path = arena.route(_player.position, goal)
		_observer_waypoint = 0
	var destination := goal
	if _observer_waypoint < _observer_path.size():
		destination = _observer_path[_observer_waypoint]
	_move_player(_player.position.move_toward(destination, 4.6 * delta) - _player.position)
	if _observer_waypoint < _observer_path.size() and _player.position.distance_to(destination) < 0.07:
		_observer_waypoint += 1
	if _player.position.distance_to(goal) < 0.08:
		_observer_step = (_observer_step + 1) % OBSERVER_ROUTE.size()
		_observer_path.clear()


func _move_bot(bot: Bot, delta: float) -> void:
	var destination := bot.goal
	if bot.waypoint < bot.waypoints.size():
		destination = bot.waypoints[bot.waypoint]
	var speed := 4.15 if bot.state == "chase" else 2.65
	var next := bot.node.position.move_toward(destination, speed * delta)
	if arena.can_stand(next, 0.25):
		bot.node.position = next
	if bot.waypoint < bot.waypoints.size() and bot.node.position.distance_to(destination) < 0.055:
		bot.waypoint += 1


func _state_color(state: String) -> Color:
	match state:
		"chase":
			return CHASE
		"search":
			return SEARCH
		_:
			return PATROL


func _make_marker(parent: Node3D, tint: Color, caption: String) -> Array:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.56
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.32
	cylinder.bottom_radius = 0.39
	cylinder.height = 0.52
	cylinder.material = mat
	var model := MeshInstance3D.new()
	model.mesh = cylinder
	model.position.y = 0.31
	parent.add_child(model)
	var label := Label3D.new()
	label.text = caption
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 0.88, -0.52)
	label.font_size = 32
	label.pixel_size = 0.012
	label.modulate = tint.lightened(0.26)
	label.outline_size = 8
	label.no_depth_test = true
	parent.add_child(label)
	return [mat, label]


func _build_camera() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#141f26")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d1e3e9")
	environment.ambient_light_energy = 0.62
	var lighting := WorldEnvironment.new()
	lighting.environment = environment
	add_child(lighting)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54.0, -28.0, 0.0)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	add_child(sun)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0.0, 27.0, 0.0)
	_camera.rotation_degrees.x = -90.0
	add_child(_camera)
	_camera.make_current()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	_path_material = StandardMaterial3D.new()
	_path_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_path_material.vertex_color_use_as_albedo = true
	var lines := MeshInstance3D.new()
	lines.mesh = _path_mesh
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)


func _fit_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	_camera.size = maxf(20.0, 26.0 * size.y / maxf(size.x, 1.0))


func _draw_paths() -> void:
	_path_mesh.clear_surfaces()
	for bot in _bots:
		if bot.waypoint >= bot.waypoints.size():
			continue
		_path_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _path_material)
		_path_mesh.surface_set_color(_state_color(bot.state).darkened(0.20))
		_path_mesh.surface_add_vertex(bot.node.position + Vector3.UP * 0.075)
		for step_index in range(bot.waypoint, bot.waypoints.size()):
			_path_mesh.surface_add_vertex(bot.waypoints[step_index] + Vector3.UP * 0.075)
		_path_mesh.surface_end()


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var frame := MarginContainer.new()
	canvas.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 24)
	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(layout)
	var heading := HBoxContainer.new()
	layout.add_child(heading)
	var title := Label.new()
	title.text = "Bot Arena"
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_mode_button = Button.new()
	_mode_button.focus_mode = Control.FOCUS_NONE
	_mode_button.pressed.connect(func(): _set_observer(not _observer))
	heading.add_child(_mode_button)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 22)
	layout.add_child(footer)
	for index in STARTS.size():
		var card := Label.new()
		card.add_theme_font_size_override("font_size", 16)
		footer.add_child(card)
		_cards.append(card)
	_message = Label.new()
	_message.add_theme_font_size_override("font_size", 14)
	_message.add_theme_color_override("font_color", Color("#aebfc9"))
	layout.add_child(_message)


func _update_hud() -> void:
	for index in _bots.size():
		var bot := _bots[index]
		var label := _cards[index]
		label.text = "B%d   %s" % [index + 1, bot.state.to_upper()]
		label.add_theme_color_override("font_color", _state_color(bot.state))
	_message.text = "WASD / arrows  Move     •     Tab  Observe / play     •     R  Reset     •     Tags  %d" % _tags


func _set_observer(active: bool) -> void:
	if active and not _observer:
		_observer_path.clear()
	_observer = active
	_mode_button.text = "Take control" if active else "Observe"


func _fail(reason: String) -> void:
	_failed = true
	_message.text = reason
	push_error(reason)
	if _smoke:
		get_tree().quit(1)


func _run_smoke() -> void:
	var bypass := arena.route(Vector3(-2, 0, 0), Vector3(2, 0, 0))
	if bypass.size() <= 5 or arena.can_see(Vector3(-2, 0, 0), Vector3(2, 0, 0), SENSOR_RANGE):
		_fail("Arena did not route around or occlude the center wall.")
		return
	for point in bypass:
		if not arena.is_open(arena.cell_of(point)):
			_fail("Arena route entered a solid cell.")
			return
	var bot := _bots[0]
	var seen_at := Vector3(-5, 0, -3)
	_player.position = seen_at
	_think(0.1)
	if _failed or bot.state != "chase" or not bot.goal.is_equal_approx(seen_at):
		_fail("GSC bot did not chase a visible target.")
		return
	var start := bot.node.position
	for step in 30:
		_move_bot(bot, 1.0 / 60.0)
	if bot.node.position.distance_to(seen_at) >= start.distance_to(seen_at) - 1.0:
		_fail("The Godot agent did not follow the GSC chase goal.")
		return
	bot.node.position = Vector3(-2, 0, 0)
	_player.position = Vector3(2, 0, 0)
	_think(0.1)
	if _failed or bot.state != "search" or not bot.goal.is_equal_approx(seen_at):
		_fail("Bot failed to search its last visible position after losing line of sight.")
		return
	_think(3.0)
	if _failed or bot.state != "patrol":
		_fail("Bot did not return to patrol after the search expired.")
		return
	var across_wall := Vector3(2, 0, 0)
	_set_goal(bot, across_wall)
	for step in 360:
		_move_bot(bot, 1.0 / 60.0)
		if not arena.can_stand(bot.node.position, 0.25):
			_fail("The moving agent entered an obstacle.")
			return
	if bot.node.position.distance_to(across_wall) > 0.1:
		_fail("The agent did not complete its detour around the center wall.")
		return
	print("PASS bot arena: GSC chase, last-seen search, patrol recovery, wall occlusion and navigation")
	get_tree().quit()
