extends SceneTree

# Offline studio renders from the local meshes in their unskinned coordinates.
const Catalog = preload("res://sunset/loadout.gd")
const GunPreview = preload("res://sunset/gun_preview.gd")

func _initialize():
	run.call_deferred()

func run():
	DirAccess.make_dir_recursive_absolute("res://sunset/portraits")
	var studio := SubViewport.new()
	studio.size = Vector2i(960, 360)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color(0.85,0.91,1)
	cam.environment.ambient_light_energy = 1.3
	studio.add_child(cam)
	for spec in [[-42, -24, 3.4, Color("ffefdb")],[-32, 145, 5.0, Color("c2e3ff")],[28,38,1.1, Color("dbeaff")]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(spec[0],spec[1],0)
		light.light_energy = spec[2]
		light.light_color = spec[3]
		studio.add_child(light)
	RenderingServer.set_default_clear_color(Color("111c29"))
	root.content_scale_size = Vector2i(1280,1080)
	var index := 0
	for w in Catalog.PRIMARY_WEAPONS + Catalog.SECONDARY_WEAPONS:
		var key: String = w.key
		var holder := Node3D.new()
		studio.add_child(holder)
		var bounds := GunPreview.place(holder, w)
		for display in holder.get_children():
			var material = display.mesh.surface_get_material(0).duplicate()
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			display.material_override = material
		cam.size = max(bounds.size.y,bounds.size.x * 0.375) * 1.055
		cam.position = bounds.get_center() + Vector3(0,0,80)
		await RenderingServer.frame_post_draw
		var img := studio.get_texture().get_image()
		img.save_png("res://sunset/portraits/%s.png" % key)
		holder.free()
		var tile := TextureRect.new()
		img.generate_mipmaps()
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tile.texture = ImageTexture.create_from_image(img)
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.size = Vector2(202,76)
		tile.position = Vector2(index%6 * 211, floori(index/6.0)*104)
		root.add_child(tile)
		var title := Label.new()
		title.text = w.name
		title.position = tile.position + Vector2(6,76)
		root.add_child(title)
		index += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/roster.png")
	quit()
