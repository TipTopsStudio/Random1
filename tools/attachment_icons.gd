extends SceneTree
# Draws the icons no game ships, straight from the attachment kits. godot --script tools/attachment_icons.gd
const WANT := {"famas": ["reflex", "acog", "elbit", "silencer"], "m27": ["reflex", "acog", "holo", "grip", "gl", "silencer"], "honeybadger": ["reflex", "acog", "holo", "grip", "gl", "thermal"], "mg36": ["grip"], "hk21": ["infrared"], "m1911": ["ironsights"], "lsat": ["hybrid"], "dsr50": ["vzoom"]}

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(1024, 512); port.own_world_3d = true; port.transparent_bg = true; port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 1.1
	port.add_child(env)
	for turn in [Vector3(-35, 40, 0), Vector3(-10, -120, 0)]:
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = turn; sun.light_energy = 1.6; port.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.near = 0.01; port.add_child(cam)
	var parts = load("res://sunset/attachments.gd")
	var only := OS.get_cmdline_user_args()
	for gun in WANT:
		if not only.is_empty() and gun not in only: continue
		for id in WANT[gun]:
			var kit: Node3D = (load(parts.KIT % gun) as PackedScene).instantiate()
			port.add_child(kit)
			var scope: Node3D
			if id == "ironsights": # two small parts far apart: show them on the slide
				scope = load("res://sunset/cast/%s_viewmodel.glb" % gun).instantiate()
				port.add_child(scope)
				for mesh: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
					mesh.visible = mesh.mesh.surface_get_array_index_len(0) == 2574
			if id == "vzoom": # only a dial: show it on the scope it turns
				scope = load("res://sunset/cast/%s_viewmodel.glb" % gun).instantiate()
				port.add_child(scope)
				for mesh: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
					mesh.visible = "scope" in mesh.mesh.surface_get_material(0).resource_name
			for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
				var kind: String = mesh.mesh.surface_get_material(0).resource_name.get_slice("__", 0) if mesh.mesh.surface_get_material(0) else ""
				mesh.visible = str(mesh.name).begins_with(id + "__") and "folded" not in str(mesh.name) and kind in ["body", "glass"]
				if mesh.visible: parts.dress(mesh)
			cam.basis = Basis.from_euler(Vector3(deg_to_rad(-14), deg_to_rad(208 if id == "infrared" else 28), 0)) # this one is only modelled on the player's side
			cam.position = cam.basis.z * 3.0
			cam.size = 2.4
			for i in 3: await process_frame
			var shot := port.get_texture().get_image()
			var used := shot.get_used_rect()
			# Frame it once the shape is known.
			if used.size.x > 0:
				var unit := 2.4 / 512.0
				var mid := Vector2(used.get_center()) - Vector2(512, 256)
				cam.position += cam.basis.x * mid.x * unit - cam.basis.y * mid.y * unit
				cam.size = maxf(used.size.y / 0.84, used.size.x / 2.0 / 0.86) * unit
				for i in 3: await process_frame
				shot = port.get_texture().get_image()
				used = shot.get_used_rect()
				mid = Vector2(used.get_center()) - Vector2(512, 256)
				unit = cam.size / 512.0
				cam.position += cam.basis.x * mid.x * unit - cam.basis.y * mid.y * unit
				cam.size *= maxf(used.size.y / 430.0, used.size.x / 880.0)
				for i in 3: await process_frame
				shot = port.get_texture().get_image()
			shot.resize(256, 128, Image.INTERPOLATE_LANCZOS)
			shot.save_png("res://assets/hud/attachments/%s_%s.png" % [parts.GUNS[gun].game, id])
			print(gun, " ", id, " ", used)
			kit.free()
			if scope: scope.free()
	quit()
