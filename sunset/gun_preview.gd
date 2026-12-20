extends SubViewport
# A weapon in the menus as it looks with its camouflage.

const Config = preload("res://sunset/loadout.gd")
const Camo = preload("res://sunset/camo.gd")

var cam := Camera3D.new()
var holder: Node3D
var shown := ""


func _init() -> void:
	size = Vector2i(960, 360)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color(0.85, 0.91, 1)
	cam.environment.ambient_light_energy = 0.45
	var sky := Sky.new()
	var room := ProceduralSkyMaterial.new()
	room.sky_top_color = Color(0.75, 0.8, 0.9)
	room.sky_horizon_color = Color(0.5, 0.53, 0.6)
	room.ground_bottom_color = Color(0.07, 0.07, 0.09)
	room.ground_horizon_color = Color(0.3, 0.3, 0.33)
	sky.sky_material = room
	cam.environment.sky = sky
	cam.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	add_child(cam)
	for spec in [[-42, -24, 0.95, Color("ffefdb")], [-32, 145, 1.0, Color("c2e3ff")], [28, 38, 0.25, Color("dbeaff")]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(spec[0], spec[1], 0)
		light.light_energy = spec[2]
		light.light_color = spec[3]
		add_child(light)


# Moving finishes keep drawing while the preview is on screen, the others need one picture.
func show_gun(gun: Dictionary, camo: String) -> void:
	var def: Dictionary = Config.get_camo_def(camo)
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if int(def.get("look", 0)) >= 3 else SubViewport.UPDATE_ONCE
	if shown == gun.key + "/" + camo:
		return
	shown = gun.key + "/" + camo
	if holder:
		holder.free()
	holder = Node3D.new()
	add_child(holder)
	var box := place(holder, gun)
	for part: MeshInstance3D in holder.get_children():
		Camo.paint(part, gun.camo_filter, camo)
	cam.size = maxf(box.size.y, box.size.x * 0.375) * 1.055
	cam.position = box.get_center() + Vector3(0, 0, 80)


# Stands the unskinned meshes of a weapon side on in front of the camera.
static func place(stand: Node3D, gun: Dictionary) -> AABB:
	var key: String = gun.key
	var source: Node = load(gun.glb if key == "an94" else "res://sunset/cast/world/%s_world.glb" % key).instantiate()
	stand.rotation_degrees = Vector3(-9, -7, 102 if key == "bknife" else 0)
	if key == "honeybadger":
		stand.rotate_object_local(Vector3.RIGHT, -PI / 2)
	var bounds := AABB()
	var first := true
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if key == "an94" and not "an94" in part.mesh.surface_get_material(0).resource_name:
			continue
		var display := MeshInstance3D.new()
		display.mesh = part.mesh
		if key == "an94" and part.mesh.get_aabb().size.x < 8:
			display.position = Vector3(4.478, -1.5, 0)
		if not part.skin:
			display.transform = part.transform
			display.position = Vector3(part.position.x, part.position.z, -part.position.y)
		stand.add_child(display)
		var at := stand.transform * display.transform
		for p in display.mesh.get_faces():
			var v: Vector3 = at * p
			bounds = AABB(v, Vector3.ZERO) if first else bounds.expand(v)
			first = false
	source.free()
	return bounds
