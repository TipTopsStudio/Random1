extends SceneTree
# Draws the killstreak icons from the game's own models. Run windowed.
const Models = preload("res://sunset/streak_models.gd")
const SHOTS := {"supply": ["crate", Vector3(-0.35, 0.6, 0), 5.2, Vector3(0, 2.1, 0)], "wasp": ["wasp", Vector3(-0.7, 0.7, 0), 1.05, Vector3.ZERO], "jammer": ["jammer", Vector3(-0.8, 0.6, 0), 13.0, Vector3(0, 0.5, 0.5)],
	"lance": ["lance", Vector3(-0.5, 0.9, 0.5), 2.9, Vector3.ZERO], "attack": ["attack", Vector3(-0.3, 0.9, 0), 12.0, Vector3(0, 0.4, 1)], "recon": ["recon", Vector3(-1.0, 0.7, 0), 14.0, Vector3(0, 0, 0)],
	"escort": ["escort", Vector3(-0.25, 0.8, 0), 7.2, Vector3(0, 0.3, 0.6)], "strafer": ["strafer", Vector3(-0.8, 0.6, 0), 13.5, Vector3(0, 0.2, 0)], "watcher": ["watcher", Vector3(-0.9, 0.5, 0), 13.5, Vector3(0, 0.2, 1)], "dogs": ["dog", Vector3(-0.15, 0.9, 0), 1.25, Vector3(0, 0.52, 0)]}

func _initialize():
	run.call_deferred()

func run():
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.9
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 2.6
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var sheet := Image.create(1280, 512, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("50606c"))
	var n := 0
	for key in SHOTS:
		var s: Array = SHOTS[key]
		var model := Models.make(s[0])
		view.add_child(model)
		cam.size = s[2]
		cam.basis = Basis.from_euler(Vector3(s[1].x, s[1].y, 0)) * Basis(Vector3.FORWARD, s[1].z)
		cam.position = s[3] + cam.basis.z * 30.0
		for i in 12: await process_frame
		var img := view.get_texture().get_image()
		sheet.blend_rect(img, Rect2i(0, 0, 256, 256), Vector2i(n % 5 * 256, n / 5 * 256))
		n += 1
		# The HUD tints its icons, so they are pale and grey.
		for y in 256:
			for x in 256:
				var c := img.get_pixel(x, y)
				var l := clampf(0.42 + c.get_luminance() * 0.95, 0.0, 1.0)
				img.set_pixel(x, y, Color(l, l, l, c.a))
		img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/hud/streaks/%s.png" % key)
		model.free()
	sheet.save_png("res://build/streak_models.png")
	print("PASS icons ", n)
	quit()
