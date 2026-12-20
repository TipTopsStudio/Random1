extends "res://tests/attachment_match.gd"
# Finishes in a match: in hand, third person, on others, in the killcam, on the ground, after a pickup, and in the menus.
# PICS=1 writes build/cm_*.png. Arguments: "guns <finish>" holds every weapon, otherwise one weapon in every finish.
const Net = preload("res://sunset/online_play.gd")
const Camo = preload("res://sunset/camo.gd")

func painted(root_node: Node) -> Array:
	var found := []
	for mi in ([root_node] if root_node is MeshInstance3D else []) + root_node.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m: Material = mi.get_surface_override_material(s)
			if m and m.resource_name.begins_with("camo_") and not mi.is_queued_for_deletion(): found.append(m)
	return found

func wears(root_node: Node, key: String) -> bool:
	var mats := painted(root_node)
	return mats.size() > 0 and mats.all(func(m): return (m.shader == Camo.GOLD_SHADER) == (key == "gold") and (key == "gold" or m.get_shader_parameter("pattern") == load("res://assets/camo/%s/pattern.png" % key)))

func arm(first: String, second: String, camo: String, parts := []):
	C.primary_weapon = first; C.secondary_weapon = second
	C.primary_camo = camo; C.secondary_camo = camo
	C.primary_attachments = C.clean_attachments("primary", first, parts); C.secondary_attachments = []
	for i in 2: g.carried[i] = {}
	g._rebuild_guns()
	g.active_weapon = 0
	g.perspective(false)
	g.view_anim = g.an94_anim
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false
	g.view_anim.play("idle")
	g._sync_third_person_weapon()

func grab() -> Image:
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	pic.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	return pic

func sheet_of(pics: Array, across: int, name: String):
	if pics.is_empty(): return
	var sheet := Image.create_empty(480 * across, 270 * ceili(pics.size() / float(across)), false, pics[0].get_format())
	for i in pics.size():
		var cut: Image = pics[i].get_region(Rect2i(160, 90, 480, 270))
		sheet.blit_rect(cut, Rect2i(0, 0, 480, 270), Vector2i(i % across * 480, i / across * 270))
	sheet.save_png("res://build/cm_%s.png" % name)

func run():
	var args := Array(OS.get_cmdline_user_args())
	shots = OS.get_environment("PICS") == "1" and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	C.bot_count = 3; C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g); current_scene = g
	g._begin_prematch(); g.prematch_timer = 0.01
	await frames(60)
	g.bots_enabled = false
	var pics := []
	if "guns" in args:
		var camo: String = C.get_camo_def(args[args.find("guns") + 1].replace("_", " ")).name
		for i in C.PRIMARY_WEAPONS.size():
			var two: Dictionary = C.SECONDARY_WEAPONS[i % C.SECONDARY_WEAPONS.size()]
			arm(C.PRIMARY_WEAPONS[i].name, two.name, camo)
			await settle(0.25)
			assert(wears(g.an94_node, C.get_camo_def(camo).key) and wears(g.deagle_node, C.get_camo_def(camo).key), C.PRIMARY_WEAPONS[i].key)
			if shots: pics.append(await grab())
		sheet_of(pics, 7, "guns_" + C.get_camo_def(camo).key)
		print("PASS every weapon in hand wears ", camo)
		quit(); return
	var b = g.bots[0]
	for i in range(1, C.CAMOS.size()):
		var def: Dictionary = C.CAMOS[i]
		arm("M4A1", "Desert Eagle", def.name, ["acog"])
		await settle(0.2)
		assert(wears(g.an94_node, def.key) and wears(g.deagle_node, def.key), def.key)
		for node in g.tp_world_nodes: assert(wears(node, def.key), "third person " + def.key)
		for gun in ["m4a1", "an94", "barrett"]:
			var index: int = g.REPLAY_WEAPONS.find_custom(func(w): return w.key == gun)
			var worn := {}
			for tries in 60:
				Net.equip_model(g, worn, 0, b, index, i, g.REPLAY_WEAPONS, 0)
				if worn: break
				await process_frame
			var on_body: Array = worn[0].attach.get_children() + worn[0].baked
			assert(on_body.any(func(n): return wears(n, def.key)), "%s on others %s" % [gun, def.key])
			if gun == "an94":
				Net.equip_model(g, worn, 0, b, index, 0, g.REPLAY_WEAPONS, 0)
				assert(worn[0].baked.all(func(n): return painted(n).is_empty()), "plain again")
			worn[0].attach.free()
		g._ensure_killcam_viewmodel(g.REPLAY_WEAPONS.find_custom(func(w): return w.key == "m4a1"), i, 0)
		assert(wears(g.kc_vm, def.key), "killcam " + def.key)
		g.kc_vm.hide()
		if shots: pics.append(await grab())
	sheet_of(pics, 6, "finishes")
	print("PASS in hand, third person, others and killcam")
	arm("AN-94", "Desert Eagle", "Dark Matter")
	await settle(0.2)
	for mi in g.tp_an94_meshes: assert(wears(mi, "dark_matter"), "own AN-94")
	arm("M4A1", "Desert Eagle", "Blue Tiger")
	g.drops.spawn({"key": "ump45", "camo": "Diamond", "parts": [], "mag": 20, "reserve": 40, "under": []}, g.actor.position - g.actor.global_basis.z * 1.2)
	await settle(1.2)
	var item = g.drops.items[-1]
	assert(item.camo == "Diamond" and item.pivot and wears(item.pivot, "diamond"), "on the ground")
	if shots:
		g.pitch = -0.9; await settle(0.3); (await grab()).save_png("res://build/cm_ground.png"); g.pitch = 0.0
	print("PASS on the ground")
	g.free()
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	await frames(5)
	C.primary_camo = "Dark Matter"; C.secondary_camo = "Blue Tiger"
	menu._show_screen(menu.Screen.CLASS_SELECT); menu._refresh_class_cards()
	await settle(0.6)
	if shots: root.get_texture().get_image().save_png("res://build/cm_class.png")
	menu._open_camo_for_slot("primary")
	await settle(0.6)
	assert(menu.camo_buttons.size() == 18 and menu.camo_preview.texture is ViewportTexture)
	for entry in menu.camo_buttons: assert(menu.get_rect().encloses(entry.btn.get_global_rect()), entry.name)
	if shots: root.get_texture().get_image().save_png("res://build/cm_menu.png")
	var kept: Array = [C.primary_camo, C.secondary_camo]
	menu.camo_buttons[16].btn.mouse_entered.emit()
	assert(menu.camo_detail.text.begins_with("DIAMOND") and [C.primary_camo, C.secondary_camo] == kept, "pointing only previews")
	print("PASS menus")
	print("PASS CAMO MATCH")
	quit()
