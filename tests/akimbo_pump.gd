extends SceneTree
# Two Model 1887s from the secondary slot: each hand pumps for itself and reloads go shell by shell.
# godot [--headless] --script tests/akimbo_pump.gd [-- pictures]
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")
const Play = preload("res://sunset/attachment_play.gd")
const Net = preload("res://sunset/online_play.gd")
var g
var shots := false
var held := [true, true]

func _initialize(): run.call_deferred()
func frames(n: int):
	for i in n: await process_frame
func settle(seconds: float):
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until: await process_frame

func picture(name: String):
	if not shots: return
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.save_png("res://build/match/pump_%s.png" % name)

func body_picture(name: String, body: Node3D, turned := 0.0):
	if not shots: return
	var port := SubViewport.new()
	port.size = Vector2i(960, 540); port.world_3d = root.world_3d; port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new(); eye.fov = 45; eye.cull_mask = 3
	port.add_child(eye); root.add_child(port)
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ahead := -body.global_basis.z.rotated(Vector3.UP, 0.7 + turned)
	if body == g.actor: ahead = g.actor.global_basis.x.rotated(Vector3.UP, 0.6)
	eye.look_at_from_position(body.global_position + ahead * 2.6 + Vector3.UP * 1.4, body.global_position + Vector3.UP * 0.95)
	for i in 3: await RenderingServer.frame_post_draw
	port.get_texture().get_image().save_png("res://build/match/pump_%s.png" % name)
	port.free()

func equip(wanted: Array):
	C.secondary_weapon = "Model 1887"
	C.secondary_attachments = wanted
	g.active_weapon = 1
	g._rebuild_guns()
	g.perspective(false)
	g.view_anim = g.attach.slots[1].anim
	g.ammo = g.weapon_ammo[1]; g.reserve = g.weapon_reserve[1]
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false
	g.view_anim.play("idle")
	await settle(0.3)

func hold(left: bool, right: bool, steps: int):
	for i in steps * 4: # 240 a second
		await physics_frame
		g.attach.loose = held # the game sees no mouse button here and would let go
		g.attach.pair_triggers(left, right)
		held = g.attach.loose.duplicate()

func run():
	shots = "pictures" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 2
	C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g._begin_prematch()
	g.prematch_timer = 0.01
	await frames(60)
	g.bots_enabled = false
	await equip(["akimbo"])
	var a: Play = g.attach
	assert(a.paired(1) and not a.paired(0))
	assert(g.ammo == 14 and g.reserve == 56 and a.in_left(1) == 7)
	assert(g.view_anim == a.slots[1].anim)
	await picture("idle")
	# One pull is one shot, however long it is held.
	await hold(true, false, 120)
	assert(a.in_left(1) == 6 and g.ammo == 13, "held trigger fired %d" % (14 - g.ammo))
	await hold(false, false, 2)
	# The left gun works its own action while the right one fires.
	var left = a.slots[1].left
	await hold(true, false, 2)
	await settle(0.5)
	assert(left.hand.current_animation == "rechamber" and str(g.view_anim.current_animation) in ["", "idle"], "%s %s" % [left.hand.current_animation, g.view_anim.current_animation])
	await picture("pump_left")
	await hold(false, true, 2)
	assert(g.ammo == 11 and a.in_hand(1, false) == 6, "the right gun waited for the left")
	await settle(0.55)
	assert(g.view_anim.current_animation == "rechamber" and left.hand.assigned_animation != "ads_up")
	await picture("pump_right")
	# Too soon for either of them.
	await hold(false, true, 2)
	assert(g.ammo == 11)
	await hold(false, false, 1)
	await settle(1.2)
	await hold(true, true, 2)
	assert(g.ammo == 9 and a.in_left(1) == 4)
	await picture("both")
	await hold(false, false, 1)
	await settle(1.8)
	# Reload: a shell for each gun at a time, and a pull stops it.
	g.ammo = 5; a.slots[1].in_left = 1; g.reserve = 20
	g._start_reload()
	assert(g.reloading and g.reload_segmented and g.vm_loco == "reload_start")
	await settle(0.7) # Sleight of Hand halves the reload
	assert(left.hand.current_animation == "reload_start")
	await picture("reload_start")
	var until := Time.get_ticks_msec() + 5000
	while g.ammo == 5 and Time.get_ticks_msec() < until: await process_frame
	assert(g.ammo == 7 and a.in_left(1) == 2 and g.reserve == 18)
	await settle(0.5)
	assert(g.vm_loco == "reload" and left.hand.assigned_animation == "reload", "%s %s %s %s" % [g.vm_loco, g.view_anim.current_animation, left.hand.current_animation, g.ammo])
	await picture("reload")
	await hold(true, false, 1)
	assert(g.reload_interrupt)
	await hold(false, false, 1)
	until = Time.get_ticks_msec() + 6000
	while g.reloading and Time.get_ticks_msec() < until: await process_frame
	assert(not g.reloading and g.ammo == 9 and a.in_left(1) == 3, "%d %d" % [g.ammo, a.in_left(1)])
	# To the end, with one gun full before the other.
	g.ammo = 11; a.slots[1].in_left = 6
	g._start_reload()
	until = Time.get_ticks_msec() + 9000
	while g.reloading and Time.get_ticks_msec() < until: await process_frame
	assert(g.ammo == 14 and a.in_left(1) == 7 and g.reserve == 13, "%d %d %d" % [g.ammo, a.in_left(1), g.reserve])
	# The last shell of the reserve.
	g.ammo = 2; a.slots[1].in_left = 1; g.reserve = 1
	g._start_reload()
	until = Time.get_ticks_msec() + 6000
	while g.reloading and Time.get_ticks_msec() < until: await process_frame
	assert(g.ammo == 3 and g.reserve == 0)
	print("PASS pumps, pulls and shells")
	# Third person.
	g.set_physics_process(false)
	var deck := StaticBody3D.new(); var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new(); slab.shape.size = Vector3(30, 1, 30); deck.add_child(slab); g.add_child(deck)
	deck.position = Vector3(0, 59.5, 0); g.actor.position = Vector3(0, 60, 0); g.actor.velocity = Vector3.ZERO
	await physics_frame
	g.set_physics_process(true)
	g.perspective(true)
	await settle(0.6)
	assert(g.body_anim.current_animation == "pb_dw_botharms_idle_v1", g.body_anim.current_animation)
	assert(g.tp_world_nodes[1].visible and g.tp_world_nodes[1].get_meta("left").is_visible_in_tree())
	await body_picture("third", g.actor)
	g.perspective(false)
	# Each of the others on the plain gun, then a swap that keeps both tubes.
	for id in ["fmj", "xmags", "longbarrel"]:
		await equip([id])
		assert(a.fitted(1) == [id] and not a.paired(1))
		var st: Dictionary = g.slot_stats[1]
		assert(g.ammo == (9 if id == "xmags" else 7))
		if id == "longbarrel": assert(is_equal_approx(st.min_range_m, 23.5712) and g._calc_weapon_damage(1, 22.0) == 24)
		g._fire()
		await settle(0.6)
		assert(g.view_anim.current_animation == "rechamber", "plain gun does not pump")
		await settle(1.2)
	await equip(["akimbo"])
	g.ammo = 8; a.slots[1].in_left = 5
	g._select_weapon_slot(0)
	await settle(2.2)
	g._select_weapon_slot(1)
	await settle(2.2)
	assert(g.active_weapon == 1 and g.ammo == 8 and a.in_left(1) == 5)
	print("akimbo_pump passed")
	quit()
