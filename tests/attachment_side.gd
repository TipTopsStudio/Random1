extends SceneTree
# Side views of the rifles with suppressor, magazine and underbarrel parts, first and third person models.
# godot --script tests/attachment_side.gd -- gun ... ; pictures go to build/match/side_*.png
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")

func _initialize(): run.call_deferred()

func run():
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	var port := SubViewport.new()
	port.size = Vector2i(960, 400); port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("7f8c94")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 1.4
	port.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.5; port.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; port.add_child(cam)
	for gun in OS.get_cmdline_user_args():
		for id in ["silencer", "xmags", "gl", "shotgun", "flamer", "grip"]:
			if id not in Parts.available(gun): continue
			# The first person rifle.
			var view: Node3D = load(C.get_weapon_def(gun).glb).instantiate()
			port.add_child(view)
			var anim: AnimationPlayer = view.find_child("AnimationPlayer", true, false)
			var fit := Parts.fit(view, anim, gun, [id])
			anim.remove_animation_library(""); anim.add_animation_library("", fit.sets[""])
			anim.play("idle"); anim.advance(0.01)
			var skel: Skeleton3D = view.find_child("Skeleton3D", true, false)
			await process_frame
			var gun_at := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("j_gun"))
			var x := gun_at.basis.x.normalized(); var z := gun_at.basis.z.normalized(); var y := x.cross(z).normalized()
			var mid := gun_at.origin + x * 0.18
			cam.size = 0.46; cam.near = 0.01; cam.far = 10
			cam.look_at_from_position(mid - y * 2.0, mid, z)
			for i in 3: await RenderingServer.frame_post_draw
			port.get_texture().get_image().save_png("res://build/match/side_%s_%s_1.png" % [gun, id])
			view.free()
			# The one in other people's hands, in inches with X forward and Z up.
			var mount := Node3D.new(); mount.scale = Vector3.ONE * 0.0254
			port.add_child(mount)
			if gun == "an94":
				var body: Node3D = load("res://sunset/cast/fbi_player.glb").instantiate()
				port.add_child(body)
				var bones: Skeleton3D = body.find_child("Skeleton3D", true, false)
				mount.transform = bones.global_transform * bones.get_bone_global_rest(bones.find_bone("tag_weapon_right"))
			else:
				var world: Node3D = load("res://sunset/cast/world/%s_world.glb" % gun).instantiate()
				world.rotation.x = PI * 0.5; world.scale = Vector3.ONE / 0.0254
				mount.add_child(world)
			Parts.fit_world(mount, gun, [id])
			await process_frame
			x = mount.global_basis.x.normalized(); z = mount.global_basis.z.normalized(); y = x.cross(z).normalized()
			var at: Array = Parts.WORLD[gun]
			mid = mount.global_transform * -Vector3(at[0], at[1], at[2]) * 0 + mount.global_position + x * 0.18
			cam.look_at_from_position(mid - y * 2.0, mid, z)
			for i in 3: await RenderingServer.frame_post_draw
			port.get_texture().get_image().save_png("res://build/match/side_%s_%s_2.png" % [gun, id])
			for node in port.get_children():
				if node is Node3D and node not in [env, sun, cam]: node.free()
	print("attachment_side done")
	quit()
