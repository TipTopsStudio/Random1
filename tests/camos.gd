extends SceneTree
# Every camouflage on every weapon. With PICS=1 it writes one sheet for each finish to build/camo_<key>.png.

const Config = preload("res://sunset/loadout.gd")
const Camo = preload("res://sunset/camo.gd")
const Attach = preload("res://sunset/attachment_play.gd")
const GunPreview = preload("res://sunset/gun_preview.gd")
const ORDER := ["Default", "Desert", "Arctic", "Multicam", "Digital Urban", "Hex", "Blue Tiger", "Red Tiger", "Red", "Kryptek", "Fall", "Cherry Blossom", "Carbon Fiber", "Afterlife", "115", "Gold", "Diamond", "Dark Matter"]

func _initialize():
	run.call_deferred()

func run():
	assert(Config.CAMOS.map(func(c): return c.name) == ORDER)
	for i in Config.CAMOS.size():
		assert(Config.camo_at(i) == ORDER[i] and Config.camo_index(ORDER[i]) == i)
		assert(i == 0 or Config.camo_icon(Config.CAMOS[i]))
	assert(Config.camo_at(31) == "Default")
	print("PASS order and icons")
	# The pose keeps its pitch, aim, zoom and attachments, and the relay's limit of 100000.
	for camo in ORDER.size():
		for pitch in [-1571, -3, 0, 800, 1571]:
			for code in [0, 3 | 5 << 4 | 1 << 8, 10 | 10 << 4 | 3 << 8]:
				var sent := [0, 0, 0, 0, Attach.CAMO_STEP * camo + pitch, 0, 9 | 650 << 5, 4, Attach.to_wire(156, code)]
				assert(sent.all(func(n): return absi(n) <= 100000))
				Attach.from_wire(sent)
				assert(sent[4] == pitch and sent[8] == 156 and sent[6] >> 26 & 31 == camo and sent[6] >> 16 & 1023 == code and sent[6] & 0xffff == (9 | 650 << 5))
	print("PASS pose")
	var guns := Config.PRIMARY_WEAPONS + Config.SECONDARY_WEAPONS
	for gun in guns:
		for path in [gun.glb, "res://sunset/cast/world/%s_world.glb" % gun.key]:
			if not ResourceLoader.exists(path): continue
			var model: Node = load(path).instantiate()
			for def in Config.CAMOS:
				for mi in model.find_children("*", "MeshInstance3D", true, false):
					for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, null)
				Camo.paint(model, gun.camo_filter, def.name)
				var painted := 0
				for mi in model.find_children("*", "MeshInstance3D", true, false):
					for s in mi.mesh.get_surface_count():
						var mat: Material = mi.get_surface_override_material(s)
						if mat == null: continue
						painted += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() if def.key == "desert" else 1
						assert(mat is ShaderMaterial and not "lens" in mat.resource_name and not "hand" in mat.resource_name)
						if def.key != "gold":
							var n: Vector2 = mat.get_shader_parameter("repeats")
							assert(n.x >= 0 and n.y >= 0 and n.length() < 120, "%s %s" % [gun.key, n])
				assert((painted == 0) == def.key.is_empty() and (def.key != "desert" or painted > 400), "%s %s %d" % [path, def.name, painted])
			model.free()
	print("PASS %d weapons in every finish" % guns.size())
	if OS.get_environment("PICS") == "1":
		await sheets(guns)
	print("PASS ALL CAMOS")
	quit()

func sheets(guns: Array):
	var only := OS.get_environment("ONLY").split(",", false)
	var views: Array[GunPreview] = []
	for i in 6:
		views.append(GunPreview.new())
		views[i].size = Vector2i(384, 144)
		root.add_child(views[i])
	for def in Config.CAMOS:
		if def.key.is_empty() or (only and not def.key in only): continue
		var sheet := Image.create_empty(384 * 5, 144 * 12, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.23, 0.25, 0.28))
		for first in range(0, guns.size(), views.size()):
			var count := mini(views.size(), guns.size() - first)
			for i in count:
				views[i].show_gun(guns[first + i], def.name)
				views[i].render_target_update_mode = SubViewport.UPDATE_ONCE
			for n in 2: await RenderingServer.frame_post_draw
			for i in count:
				var pic := views[i].get_texture().get_image()
				sheet.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), Vector2i((first + i) % 5 * 384, (first + i) / 5 * 144))
		sheet.save_png("res://build/camo_%s.png" % def.key)
