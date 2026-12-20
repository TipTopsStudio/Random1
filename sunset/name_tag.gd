extends Label3D
# The name over a teammate. From FAR metres on it keeps its size on the screen instead of shrinking away.

const SHARP := 0.00365 # metres per font pixel, a third larger than the first version
const FAR := 5.0

const CHECK := 0.1

var behind_walls := true # false: only while the teammate is in sight
var wait := 0.0
var seen := true

static var bold: SystemFont


func _init() -> void:
	if bold == null:
		bold = SystemFont.new()
		bold.font_names = PackedStringArray(["Bahnschrift", "Arial"])
		bold.font_weight = 700
	font = bold
	font_size = 48
	pixel_size = SHARP
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM # it grows upwards, off the head
	modulate = Color(0.42, 0.84, 1.0)
	outline_modulate = Color(0.0, 0.03, 0.08)
	outline_size = 16


func _look(camera: Camera3D, delta: float) -> void:
	wait -= delta
	if wait <= 0.0:
		wait = CHECK
		var eye := camera.global_position
		seen = false
		# Their head or their chest.
		for low in [0.45, 0.95]:
			var query := PhysicsRayQueryParameters3D.create(eye, global_position + Vector3.DOWN * low, 1)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				seen = true
				break
	modulate.a = move_toward(modulate.a, float(seen), delta * 8.0)
	outline_modulate.a = modulate.a


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return
	if not behind_walls: _look(camera, delta)
	var size := SHARP * maxf(1.0, camera.global_position.distance_to(global_position) / FAR)
	if absf(size - pixel_size) > pixel_size * 0.03: # a new size builds the text again
		pixel_size = size
