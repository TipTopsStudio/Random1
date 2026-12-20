extends SceneTree
# What the attachments do to a target: launcher, flames, shotgun, full metal jacket, suppressor and thermal sights.
# godot [--headless] --script tests/attachment_effects.gd [-- blast|flames|walls|thermal] [pictures]
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")
var g
var shots := false
var side: SubViewport
var eye := Camera3D.new()

func _initialize(): run.call_deferred()
func frames(n: int):
	for i in n: await process_frame
func settle(seconds: float):
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until: await process_frame

func picture(name: String, from: Viewport = root):
	if not shots: return
	for i in 2: await RenderingServer.frame_post_draw
	var shot := from.get_texture().get_image()
	shot.resize(800, 450)
	shot.save_png("res://build/match/fx_%s.png" % name)

func equip(weapon: String, wanted: Array):
	C.primary_weapon = C.get_weapon_def(weapon).name
	C.primary_attachments = wanted
	g.active_weapon = 0
	g._rebuild_guns()
	g.view_anim = g.an94_anim
	g.perspective(false)
	g.weapon_ammo[0] = g._slot_clip_size(0); g.weapon_reserve[0] = g._slot_start_ammo(0)
	g.ammo = g.weapon_ammo[0]; g.reserve = g.weapon_reserve[0]
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false; g.sprinting = false
	await frames(3)

func under():
	g.attach.toggle()
	assert(g.attach.is_under(0) and g.swapping)
	await settle(g.swap_timer)
	g.swapping = false; g.swap_phase = ""; g.vm_loco = "idle" # physics is paused here
	g.view_anim.play("idle")

var spot: Vector3
func target(distance: float, bot = null):
	bot = bot if bot else g.bots[0]
	bot.alive = true; bot.hp = 100; bot.body.visible = true; bot.body.collision_layer = g.ENEMY_MASK; bot.visual.visible = true
	bot.body.position = spot + g.actor.global_basis * Vector3(0, 0, -distance)
	if bot.anim: bot.anim.play(bot.anim.get_animation_list()[0] if not bot.anim.has_animation("stand_alert") else "stand_alert")
	g.cam.global_position = spot + Vector3.UP * 1.55
	g.cam.look_at(bot.body.position + Vector3.UP * 1.1)
	await physics_frame
	await physics_frame
	return bot

func fire():
	g.shot_timer = 0
	g._fire()

func run():
	shots = "pictures" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 4
	C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	for one in g.bots: one.kit.perks = [] # random ones would change the numbers
	current_scene = g
	g._begin_prematch()
	g.prematch_timer = 0.01
	await frames(60)
	g.set_physics_process(false)
	# A flat stage above the map, so nothing else is in the way.
	var floor_body := StaticBody3D.new()
	var slab := CollisionShape3D.new(); slab.shape = BoxShape3D.new(); slab.shape.size = Vector3(80, 1, 80)
	var look := MeshInstance3D.new(); look.mesh = BoxMesh.new(); look.mesh.size = Vector3(80, 1, 80)
	look.mesh.material = StandardMaterial3D.new(); look.mesh.material.albedo_color = Color("6a6a62")
	floor_body.add_child(slab); floor_body.add_child(look)
	g.add_child(floor_body)
	spot = Vector3(0, 60, 0)
	floor_body.position = spot - Vector3.UP * 0.5
	g.actor.position = spot
	g.bots = g.bots.filter(func(b): return g._are_enemies(1, b.team))
	assert(g.bots.size() > 1)
	for b in g.bots: b.body.position = spot + Vector3(30, 0, 30)

	var only := Array(OS.get_cmdline_user_args())
	for part in ["blast", "flames", "walls", "thermal"]:
		if part in only or only.all(func(a): return a == "pictures"): await call(part)
	print("attachment_effects passed")
	quit()

func blast():
	# Grenade launcher: flies in an arc, then kills around it.
	for gun in ["an94", "m4a1", "ak47"]:
		await equip(gun, ["gl"])
		await under()
		var bot = await target(14)
		var near = g.bots[1]
		g.ads_alpha = 1.0
		near.alive = true; near.hp = 100; near.body.position = bot.body.position + Vector3(1.5, 0, 0)
		fire()
		assert(g.attach.rounds.size() == 1 and g.ammo == 0)
		for i in 4: g.attach.update(1.0 / 60)
		await picture(gun + "_round")
		for i in 60: g.attach.update(1.0 / 60)
		assert(g.attach.rounds.is_empty() and not bot.alive, gun + " launcher missed")
		await settle(0.12)
		await picture(gun + "_blast")
		assert(near.hp < 100, "no splash damage")
		await settle(0.3)
	# Too close to arm: no explosion, so no harm to the player.
	await equip("an94", ["gl"])
	await under()
	g.player_hp = 100
	await target(2.5)
	fire()
	for i in 10: g.attach.update(1.0 / 60)
	assert(g.player_hp == 100 and g.attach.rounds.is_empty())

	# Underbarrel shotgun.
	for gun in ["m4a1", "acr", "famas"]:
		await equip(gun, ["shotgun"])
		await under()
		var bot = await target(2)
		fire()
		assert(not bot.alive, gun + " shotgun")
		await target(45)
		fire()
		assert(g.bots[0].alive, gun + " shotgun reaches too far")


func flames():
	await equip("famas", ["flamer"])
	await under()
	var burned = await target(6)
	for i in 9:
		fire()
		g.attach.update(0.1)
		g.ammo = maxi(g.ammo, 5)
		await settle(0.1)
		if i == 2: assert(not burned.alive, "flames too weak")
	g.set_physics_process(true)
	for i in 10:
		g.ammo = maxi(g.ammo, 5)
		fire()
		await settle(0.1)
	fire()
	await picture("flames")
	g.set_physics_process(false)
	await target(14)
	fire()
	assert(g.bots[0].hp == 100, "flames reach too far")
	g.attach.clear()
	assert(not g.attach.flame_audio.playing)


func walls():
	# Every gun gets through a thin wall. A thick one takes full metal jacket.
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new(); block.shape = BoxShape3D.new(); block.shape.size = Vector3(4, 4, 0.25)
	wall.add_child(block); g.add_child(wall)
	g.ads_alpha = 1.0
	for wanted in [[], ["fmj"]]:
		for gun in ["an94", "scarl", "tavor", "ak47", "honeybadger"]:
			await equip(gun, wanted)
			var bot = await target(10)
			wall.global_transform = g.cam.global_transform
			wall.global_position = g.cam.global_position - g.cam.global_basis.z * 5
			await physics_frame; await physics_frame
			g.ads_alpha = 1.0
			fire()
			assert(bot.hp < 100, "%s %s wall %d" % [gun, wanted, bot.hp])
			block.shape.size.z = 0.95
			bot = await target(10)
			g.ads_alpha = 1.0
			fire()
			assert((bot.hp < 100) == (not wanted.is_empty()), "%s %s thick wall %d" % [gun, wanted, bot.hp])
			block.shape.size.z = 0.25
	block.shape.size.z = 2.0
	var safe = await target(12)
	await physics_frame; await physics_frame
	g.ads_alpha = 1.0
	fire()
	assert(safe.hp == 100, "bullets cross a thick wall")
	wall.queue_free()
	await frames(2)


func thermal():
	for pair in [["m4a1", "thermal"], ["acr", "thermal"], ["honeybadger", "thermal"], ["honeybadger", "flip"], ["acr", "hybrid"], ["acr", "hybridflip"], ["hk21", "infrared"], ["rpk", "infrared"], ["lsat", "hybrid"], ["lsat", "hybridflip"], ["psg1", "infrared"], ["cheytac", "thermal"], ["msr", "thermal"]]:
		await equip(pair[0], ["hybrid" if "hybrid" in pair[1] else "infrared" if pair[1] == "infrared" else "thermal"])
		if "flip" in pair[1]: g.attach.toggle()
		g.ads_held = true
		for b in g.bots.size(): await target(16 + b * 4, g.bots[b])
		g.bots[1].body.position += Vector3(2, 0, 0)
		await target(16)
		g.set_physics_process(false)
		for i in 60:
			g.ads_alpha = 1.0
			g.ads_held = true
			g._apply_ads_animation()
			g.attach.update_thermal()
			await process_frame
		if shots and pair[1] == "thermal": print(pair[0], " view ", g.cam.global_position, " heat ", g.attach.heat_cam.global_position, g.attach.heat_cam.global_basis.z - g.cam.global_basis.z, " fov ", g.attach.heat_cam.fov, " lit ", g.attach.heated.size())
		await picture(pair[0] + "_" + pair[1])
		if shots and pair[1] == "thermal": g.attach.port.get_texture().get_image().save_png("res://build/match/fx_%s_heat.png" % pair[0])
		var on: bool = g.attach.port != null and g.attach.port.render_target_update_mode != SubViewport.UPDATE_DISABLED
		assert(on == (pair[1] in ["thermal", "infrared"]), "%s thermal camera" % [pair])
		g.attach.show_thermal("", 0, [], [])
		assert(g.attach.heated.is_empty())
