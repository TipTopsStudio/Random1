extends Node3D

const BOUNDS := Rect2i(-11, -7, 23, 15)
const FPS_BOUNDS := Rect2i(-20, -14, 41, 29)
const WALL_MASK := 1
const CONCRETE = preload("res://examples/range_concrete.gdshader")

var _grid := AStarGrid2D.new()
@export var first_person := false
var _active_bounds := BOUNDS

func _ready() -> void:
	_active_bounds = FPS_BOUNDS if first_person else BOUNDS
	_grid.region = _active_bounds
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_grid.update()

	var floor_light := _material(Color("#28404a"))
	var floor_dark := _material(Color("#253b44"))
	var border := _material(Color("#3b555f"))
	var wall := _material(Color("#64808c"))
	var stripe := _material(Color("#9ab2b4"))
	var wall_finish: Material = wall
	var border_finish: Material = border
	if first_person:
		wall_finish = _concrete(Color("#a79a81"), 0.0)
		border_finish = _concrete(Color("#81796a"), 0.0)
		stripe = _material(Color("#b39b65"))
		var slab := PlaneMesh.new()
		slab.size = Vector2(_active_bounds.size)
		slab.material = _concrete(Color("#8d8272"), 1.0)
		var floor := MeshInstance3D.new()
		floor.mesh = slab
		floor.position = Vector3(0.0, -0.012, 0.0)
		add_child(floor)
	var rim := _active_bounds.end - Vector2i.ONE
	for z in range(_active_bounds.position.y, _active_bounds.end.y):
		for x in range(_active_bounds.position.x, _active_bounds.end.x):
			if not first_person:
				_box(self, Vector3(x, -0.13, z), Vector3(0.97, 0.24, 0.97),
					floor_light if (x + z) % 2 == 0 else floor_dark)
			if x == _active_bounds.position.x or x == rim.x or z == _active_bounds.position.y or z == rim.y:
				_wall(Vector2i(x, z), border_finish, stripe, 2.55 if first_person else 0.40)
	for z in range(-3, 4):
		_wall(Vector2i(0, z), wall_finish, stripe, 2.35 if first_person else 1.14)
	for cell in [Vector2i(-5, 1), Vector2i(-5, 2), Vector2i(5, -2), Vector2i(5, -1)]:
		_wall(cell, wall_finish, stripe, 1.30 if first_person else 0.83)
	if first_person:
		for cell in [
			Vector2i(-12, -6), Vector2i(-12, -5), Vector2i(-12, 4), Vector2i(-12, 5),
			Vector2i(12, -6), Vector2i(12, -5), Vector2i(12, 4), Vector2i(12, 5),
			Vector2i(-7, -8), Vector2i(-6, -8), Vector2i(6, -8), Vector2i(7, -8),
			Vector2i(-7, 8), Vector2i(-6, 8), Vector2i(6, 8), Vector2i(7, 8),
			Vector2i(-15, 0), Vector2i(-15, 1), Vector2i(15, -1), Vector2i(15, 0)
		]:
			_wall(cell, wall_finish, stripe, 1.45)
		_dress_range(wall_finish)


func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x), roundi(point.z))


func is_open(cell: Vector2i) -> bool:
	return _active_bounds.has_point(cell) and not _grid.is_point_solid(cell)


func can_stand(point: Vector3, radius: float) -> bool:
	for x in [-radius, radius]:
		for z in [-radius, radius]:
			if not is_open(cell_of(point + Vector3(x, 0.0, z))):
				return false
	return true


func can_travel(start: Vector3, destination: Vector3, radius: float) -> bool:
	var steps := maxi(1, ceili(start.distance_to(destination) * 8.0))
	for step in range(1, steps + 1):
		if not can_stand(start.lerp(destination, float(step) / steps), radius):
			return false
	return true


func route(start: Vector3, destination: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var first := cell_of(start)
	var last := cell_of(destination)
	if not is_open(first) or not is_open(last):
		return points
	for cell in _grid.get_id_path(first, last):
		points.append(Vector3(cell.x, 0.0, cell.y))
	return points


func can_see(origin: Vector3, target: Vector3, sight_range: float) -> bool:
	if origin.distance_squared_to(target) > sight_range * sight_range:
		return false
	if origin.is_equal_approx(target):
		return true
	var height := Vector3.UP * 0.51
	var query := PhysicsRayQueryParameters3D.create(origin + height, target + height, WALL_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _wall(cell: Vector2i, material: Material, stripe: StandardMaterial3D, height: float) -> void:
	_grid.set_point_solid(cell)
	var body := StaticBody3D.new()
	body.collision_layer = WALL_MASK
	body.collision_mask = 0
	add_child(body)
	body.position = Vector3(cell.x, 0.0, cell.y)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, height, 1.0)
	collider.shape = shape
	collider.position.y = height * 0.5
	body.add_child(collider)
	_box(body, Vector3(0.0, height * 0.5, 0.0), Vector3(0.99, height, 0.99), material)
	if not first_person:
		_box(body, Vector3(0.0, height + 0.015, 0.0), Vector3(0.88, 0.03, 0.88), stripe)
	elif height < 2.5:
		_box(body, Vector3(0.0, height - 0.05, 0.0), Vector3(1.012, 0.06, 1.012), stripe)


func _box(parent: Node3D, center: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = center
	parent.add_child(item)


func _dress_range(concrete: Material) -> void:
	var metal := _material(Color("#555954"))
	var door := _material(Color("#516465"))
	var paint := _material(Color("#b49a53"))
	var white := _material(Color("#a9a89c"))
	var roof := _material(Color("#4f5148"))
	for x in [-12.0, 11.5]:
		_box(self, Vector3(x, 2.45, -17.5), Vector3(13.4, 4.9, 5.4), concrete)
		_box(self, Vector3(x, 4.99, -17.5), Vector3(14.0, 0.2, 5.9), roof)
		_box(self, Vector3(x, 1.84, -14.77), Vector3(4.6, 3.68, 0.055), door)
		for rib in 17:
			_box(self, Vector3(x - 2.2 + rib * 0.275, 1.9, -14.73), Vector3(0.037, 3.34, 0.068), metal)
		_box(self, Vector3(x, 3.95, -14.69), Vector3(4.8, 0.29, 0.19), paint)
		for index in 2:
			_box(self, Vector3(x + (index * 2 - 1) * 3.8, 3.68, -14.72), Vector3(1.47, 0.48, 0.1), door)
	for post in [-18.5, -9.5, 0.0, 9.5, 18.5]:
		_box(self, Vector3(post, 2.58, -13.93), Vector3(0.11, 5.16, 0.10), metal)
		_box(self, Vector3(post, 5.12, -13.77), Vector3(0.48, 0.15, 0.36), white)
	for x in [-3.7, 3.7]:
		for index in 8:
			_box(self, Vector3(x, 0.0005, -8.0 + index * 2.6), Vector3(0.085, 0.012, 1.7), paint)
	for x in [-8.0, 8.0]:
		_box(self, Vector3(x, 0.001, 11.7), Vector3(4.1, 0.015, 0.10), white)
		_box(self, Vector3(x, 0.001, 11.1), Vector3(3.45, 0.015, 0.05), white)
	for side in [-1.0, 1.0]:
		var letter := Label3D.new()
		letter.text = "A  /  SERVICE" if side < 0 else "B  /  STORAGE"
		letter.position = Vector3(side * 8.45, 1.88, -13.49)
		letter.font_size = 80
		letter.pixel_size = 0.0065
		letter.outline_size = 0
		letter.modulate = Color("#dbce9c")
		add_child(letter)
	var marker := Label3D.new()
	marker.text = "07"
	marker.position = Vector3(0.0, 1.68, 3.51)
	marker.font_size = 112
	marker.pixel_size = 0.0045
	marker.outline_size = 0
	marker.modulate = Color("#e0c989")
	add_child(marker)


func _concrete(color: Color, joints: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = CONCRETE
	result.set_shader_parameter("base_color", color)
	result.set_shader_parameter("slab_joint", joints)
	return result


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	return material
