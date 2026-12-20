extends SceneTree
# Draws every attachment of the named rifles at the hip and aimed, and both halves of the ones that switch.
# godot --script tests/attachment_sheet.gd -- out_dir gun [gun ...]
const Parts := preload("res://sunset/attachments.gd")
const W := 480
const H := 270
var port: SubViewport
var cam: Camera3D

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guns: Array = args.slice(1)
	port = SubViewport.new(); port.size = Vector2i(W, H); port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("86a3bd")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.7
	port.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 25, 0); port.add_child(sun)
	cam = Camera3D.new(); cam.near = 0.01; port.add_child(cam)
	for i in 9:
		var post := MeshInstance3D.new(); post.mesh = BoxMesh.new(); post.mesh.size = Vector3(0.5, 1.8, 0.5)
		var m := StandardMaterial3D.new(); m.albedo_color = Color.from_hsv(i / 9.0, 0.6, 0.7); post.material_override = m
		post.position = Vector3(i * 2.2 - 8.8, -0.9, -18); port.add_child(post)
	var table := JSON.parse_string(FileAccess.get_file_as_string("res://assets/weapons/mw2_weapons.json")) as Dictionary
	for gun: String in guns:
		var rows := [[]]
		for id in Parts.available(gun):
			if Parts.TYPES[id] in ["optic", "underbarrel", "muzzle", "magazine"]: rows.append([id])
		var sheet := Image.create(W * 4, H * rows.size(), false, Image.FORMAT_RGB8)
		for r in rows.size():
			var list := Parts.clean(gun, rows[r])
			var model := (load("res://sunset/cast/%s_viewmodel.glb" % gun) as PackedScene).instantiate() as Node3D
			model.rotation_degrees.y = 90
			cam.add_child(model)
			var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
			var fit := Parts.fit(model, ap, gun, list)
			var stats := Parts.stats(table[gun], gun, list)
			var views := [["", false], ["", true]]
			for mode in fit.get("sets", {}):
				if mode != "": views += [[mode, false], [mode, true]]
			for c in mini(views.size(), 4):
				if fit:
					ap.stop()
					ap.remove_animation_library(""); ap.add_animation_library("", fit.sets[views[c][0]])
				var zoom := float(stats.ads_zoom_fov)
				if views[c][0] != "":
					zoom = float(Parts.alt_of(gun, list, ["under", "sight"])["set"].get("ads_zoom_fov", zoom))
				for screen in fit.get("screens", []):
					(screen.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("on", 1.0 if views[c][1] else 0.0)
				ap.play("idle"); ap.seek(0.0, true); ap.advance(0)
				cam.fov = 65.0
				if views[c][1]:
					cam.fov = maxf(zoom, 15) * 0.8
					if ap.has_animation("ads_up"):
						var skel: Skeleton3D = model.find_child("Skeleton3D", true, false)
						var up := ap.get_animation("ads_up")
						for t in up.get_track_count():
							var b := skel.find_bone(str(up.track_get_path(t).get_subname(0)))
							if up.track_get_type(t) == Animation.TYPE_POSITION_3D: skel.set_bone_pose_position(b, up.position_track_interpolate(t, up.length))
							elif up.track_get_type(t) == Animation.TYPE_ROTATION_3D: skel.set_bone_pose_rotation(b, up.rotation_track_interpolate(t, up.length))
				ap.pause()
				model.position = Vector3.ZERO if views[c][1] else Vector3(0, 0, 0.035)
				await process_frame; await process_frame; await process_frame
				var shot := port.get_texture().get_image(); shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot, Rect2i(0, 0, W, H), Vector2i(c * W, r * H))
			model.free()
		sheet.save_jpg("%s/%s.jpg" % [args[0], gun], 0.88)
		print(gun, " ", rows)
	quit()
