extends SceneTree
# The suppressor sits on the muzzle of every gun, and each half of a pair shows only the arm that holds its gun.
# Windowed with "pictures <folder>" it also draws every pair in every clip.
const Parts = preload("res://sunset/attachments.gd")
var failed := 0

func _initialize(): run.call_deferred()

func check(ok: bool, what: String):
	if not ok:
		failed += 1
		print("FAIL ", what)

func reach(skel: Skeleton3D, meshes: Array) -> Vector2:
	var inv := skel.get_bone_global_pose(skel.find_bone("j_gun")).affine_inverse()
	var out := Vector2(INF, -INF)
	for m: MeshInstance3D in meshes:
		var at := []
		for b in m.skin.get_bind_count():
			var bone := m.skin.get_bind_bone(b)
			if bone < 0: bone = skel.find_bone(m.skin.get_bind_name(b))
			at.append(inv * skel.get_bone_global_pose(bone) * m.skin.get_bind_pose(b) if bone >= 0 else Transform3D())
		var a := m.mesh.surface_get_arrays(0)
		var per: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
		for i in a[Mesh.ARRAY_VERTEX].size():
			var x: float = (at[a[Mesh.ARRAY_BONES][i * per]] * a[Mesh.ARRAY_VERTEX][i]).x
			out = Vector2(minf(out.x, x), maxf(out.y, x))
	return out

func run():
	var args := OS.get_cmdline_user_args()
	var only := args.slice(2)
	var draw := args.size() > 1 and args[0] == "pictures"
	var silenced := 0
	var pairs := 0
	var port := SubViewport.new(); port.size = Vector2i(480, 270); port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if draw else SubViewport.UPDATE_DISABLED
	root.add_child(port)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("5f7f9f")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE
	port.add_child(env)
	var cam := Camera3D.new(); cam.near = 0.01; cam.fov = 65; port.add_child(cam)
	for gun in Parts.GUNS:
		if not only.is_empty() and gun not in only: continue
		var has: Array = Parts.available(gun)
		if "silencer" in has and not draw:
			var v: Node3D = load("res://sunset/cast/%s_viewmodel.glb" % gun).instantiate(); cam.add_child(v)
			var ap: AnimationPlayer = v.find_child("AnimationPlayer", true, false)
			Parts.fit(v, ap, gun, ["silencer"])
			ap.play("idle"); ap.advance(0.01)
			var skel: Skeleton3D = v.find_child("Skeleton3D", true, false)
			var body := []
			var can := []
			for m in v.find_children("*", "MeshInstance3D", true, false):
				if m.skin == null or m.mesh == null or m.mesh.surface_get_material(0) == null: continue
				if m.has_meta("attachment"): can.append(m)
				elif not "silencer" in str(m.name) and not "viewarm" in m.mesh.surface_get_material(0).resource_name: body.append(m)
			var gun_x := reach(skel, body)
			var can_x := reach(skel, can)
			check(can_x.y > gun_x.y + 2.0, "%s suppressor ends at %.1f, gun at %.1f" % [gun, can_x.y, gun_x.y])
			silenced += 1
			v.free()
		if "akimbo" in has:
			var v: Node3D = load("res://sunset/cast/%s_viewmodel.glb" % gun).instantiate(); v.rotation_degrees.y = 90; cam.add_child(v)
			var ap: AnimationPlayer = v.find_child("AnimationPlayer", true, false)
			var fit := Parts.fit(v, ap, gun, ["akimbo"])
			for m in v.find_children("*", "MeshInstance3D", true, false):
				if "silencer" in str(m.name).to_lower() and not m.has_meta("attachment"): m.hide()
			var n := 0
			var sheet := Image.create(480 * 4, 270 * 3, false, Image.FORMAT_RGB8)
			for clip in ["idle", "fire", "reload", "reload_empty", "pullout", "putaway", "sprint_in", "sprint_loop", "sprint_out"]:
				for at in ([0.0] if clip == "idle" else ([0.25, 0.5, 0.75] if "reload" in clip else [0.5])):
					for side in [[ap, "j_shoulder_le", "j_shoulder_ri"], [fit.left.hand, "j_shoulder_ri", "j_shoulder_le"]]:
						var p: AnimationPlayer = side[0]
						if not p.has_animation(clip): continue
						p.play(clip); p.seek(p.get_animation(clip).length * at, true); p.advance(0); p.pause()
						var skel: Skeleton3D = p.get_parent().find_child("Skeleton3D", true, false)
						if not draw:
							check(skel.get_bone_global_pose(skel.find_bone(side[1])).basis.get_scale().x < 0.01 * skel.get_bone_global_pose(skel.find_bone(side[2])).basis.get_scale().x, "%s %s shows the idle arm" % [gun, clip])
					if draw and n < 12:
						for i in 3: await RenderingServer.frame_post_draw
						var shot := port.get_texture().get_image(); shot.convert(Image.FORMAT_RGB8)
						sheet.blit_rect(shot, Rect2i(0, 0, 480, 270), Vector2i(n % 4 * 480, n / 4 * 270)); n += 1
			if draw:
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + args[1]))
				sheet.save_png("res://%s/%s.png" % [args[1], gun])
			pairs += 1
			v.free()
	if failed == 0: print("PASS %d suppressors, %d pairs" % [silenced, pairs])
	else: print("FAILED %d" % failed)
	quit(mini(failed, 1))
