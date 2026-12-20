extends SceneTree
# A gun in each hand: firing, ammunition, reloads, third person, other players and replays.
# godot [--headless] --script tests/akimbo.gd [-- pictures]
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")
const Play = preload("res://sunset/attachment_play.gd")
const Net = preload("res://sunset/online_play.gd")
var g
var shots := false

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
	shot.save_png("res://build/match/akimbo_%s.png" % name)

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
	port.get_texture().get_image().save_png("res://build/match/akimbo_%s.png" % name)
	port.free()

func equip(wanted: Array):
	C.primary_weapon = "UMP45"
	C.primary_attachments = wanted
	g.active_weapon = 0
	g._rebuild_guns()
	g.perspective(false)
	g.view_anim = g.an94_anim
	g.ammo = g.weapon_ammo[0]; g.reserve = g.weapon_reserve[0]
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false
	g.view_anim.play("idle")
	await settle(0.3)

# As the mouse would, for a number of physics steps.
func hold(left: bool, right: bool, steps: int):
	for i in steps * 4: # 240 a second
		await physics_frame
		g.attach.pair_triggers(left, right)

func run():
	shots = "pictures" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	assert(not Parts.conflict("ump45", "akimbo", "reflex").is_empty() and Parts.conflict("ump45", "akimbo", "silencer").is_empty())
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
	assert(a.paired(0) and not a.paired(1))
	assert(g.ammo == 64 and g.reserve == 192 and a.in_left(0) == 32)
	await picture("idle")
	# Each trigger is its own gun.
	await hold(true, false, 24)
	assert(a.in_hand(0, true) < 30 and a.in_hand(0, false) == 32, "left trigger %d %d, swap %s reload %s wait %s" % [a.in_hand(0, true), a.in_hand(0, false), g.swapping, g.reloading, a.waits])
	await picture("left")
	var left: int = a.in_left(0)
	await hold(false, true, 24)
	assert(a.in_left(0) == left and a.in_hand(0, false) < 30, "right trigger")
	await picture("right")
	var before: int = g.ammo
	await hold(true, true, 30)
	var both: int = before - g.ammo
	assert(both >= 8, "both at once fired only %d" % both)
	await picture("both")
	assert(a.in_left(0) + a.in_hand(0, false) == g.ammo)
	# No sights, whatever the aim setting is.
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT; press.pressed = true
	Input.parse_input_event(press)
	await settle(0.4)
	assert(g.ads_alpha == 0.0)
	press.pressed = false
	Input.parse_input_event(press)
	# Empty one side: the other keeps going, then both reload.
	g.ammo = 12; a.slots[0].in_left = 1
	await hold(true, true, 30)
	assert(not g.reloading and a.in_left(0) == 0 and g.ammo > 0, "stopped for a reload too soon")
	await settle(0.4)
	await hold(true, false, 3)
	assert(g.reloading and g.vm_loco == "reload_empty")
	for i in 4:
		await settle(0.55)
		await picture("reload%d" % i)
	await settle(1.4)
	assert(not g.reloading and g.ammo == 64 and a.in_left(0) == 32, "after the reload %d %d" % [g.ammo, a.in_left(0)])
	# The last few rounds of the reserve go to the emptier gun.
	g.ammo = 34; a.slots[0].in_left = 30; g.reserve = 4
	g._start_reload()
	await settle(3.3)
	assert(g.ammo == 38 and a.in_hand(0, false) == 8 and a.in_left(0) == 30, "%d %d" % [a.in_left(0), a.in_hand(0, false)])
	g.ammo = 0; g.reserve = 0; a.slots[0].in_left = 0
	await hold(true, true, 5)
	assert(g.ammo == 0 and not g.reloading)
	print("PASS akimbo firing and ammunition")
	# Together with everything it can share the gun with.
	for id in ["silencer", "rapid", "xmags", "fmj"]:
		await equip(["akimbo", id])
		var st: Dictionary = g.slot_stats[0]
		assert(a.paired(0) and st.akimbo)
		assert(st.clip_size == (96 if id == "xmags" else 64), id)
		if id == "rapid": assert(st.fire_time < 0.08)
		await hold(true, true, 2)
		if id == "silencer":
			assert(g.left_muzzle_timer == 0.0 and g.muzzle_timer == 0.0)
			assert(a.slots[0].left.model.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.has_meta("attachment") and m.is_visible_in_tree()), "no suppressor on the left")
			await settle(0.3)
		await picture(id)
	# A swap and back keeps both magazines.
	g.ammo = 50; a.slots[0].in_left = 20
	g._select_weapon_slot(1)
	await settle(2.2)
	assert(g.active_weapon == 1 and not g.attach.paired(1))
	g._select_weapon_slot(0)
	await settle(2.2)
	assert(g.active_weapon == 0 and g.ammo == 50 and a.in_left(0) == 20)
	# Seen from outside, above the fences.
	g.set_physics_process(false)
	var deck := StaticBody3D.new(); var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new(); slab.shape.size = Vector3(30, 1, 30); deck.add_child(slab); g.add_child(deck)
	deck.position = Vector3(0, 59.5, 0); g.actor.position = Vector3(0, 60, 0); g.actor.velocity = Vector3.ZERO
	await physics_frame
	g.set_physics_process(true)
	g.perspective(true)
	var op: Node3D = g.get_node("Player/Operator")
	await settle(0.5)
	assert(g.body_anim.current_animation == "pb_dw_botharms_idle_v1")
	var guns: Node3D = g.tp_world_nodes[0]
	assert(guns.visible and guns.get_meta("left").is_visible_in_tree())
	assert(op.find_children("ThirdPersonLeft*", "", true, false).size() == 1, "old left guns were kept")
	assert(guns.global_position.distance_to(guns.get_meta("left").global_position) < 1.2)
	await body_picture("third", g.actor)
	await hold(true, true, 3)
	await body_picture("third_fire", g.actor)
	g.stance = g.Stance.CROUCH
	await settle(0.5)
	await body_picture("third_crouch", g.actor)
	g.stance = g.Stance.PRONE
	await settle(1.2)
	await body_picture("third_prone", g.actor)
	g.stance = g.Stance.STAND
	g.perspective(false)
	print("PASS akimbo combinations and third person")
	# Another player and the replay of one.
	var b = g.bots[0]
	var index: int = g.REPLAY_WEAPONS.find_custom(func(w): return w.key == "ump45")
	var code := Play.pack("ump45", ["silencer", "akimbo"], false, false)
	var worn := {}
	for i in 200:
		Net.equip_model(g, worn, 0, b, index, 15, g.REPLAY_WEAPONS, code)
		if worn.get(0, {}).get("index", -1) == index + 1000 + code * 10000: break
		await process_frame
	assert(worn[0].pair and worn[0].left.get_child_count() == 2 and worn[0].attach.get_child_count() >= 2)
	b.alive = false
	b.anim.play("pb_dw_run_forward")
	b.body.show(); b.visual.show(); b.body.position = Vector3(4, 60, 0)
	await settle(0.3)
	await body_picture("other", b.body)
	Net.empty_hands(worn[0])
	assert(not worn[0].left.visible)
	Net.equip_model(g, worn, 0, b, index, 15, g.REPLAY_WEAPONS, code)
	assert(worn[0].left.visible)
	Net.equip_model(g, worn, 0, b, index, 15, g.REPLAY_WEAPONS, 0)
	await process_frame
	assert(not worn[0].pair and worn[0].left.get_child_count() == 0)
	g._ensure_killcam_viewmodel(index, true, code)
	assert(g.kc_fit.has("left") and g.kc_vm_anim.current_animation != "ads_up")
	var fired := [g._replay_left(g.kc_fit), g._replay_left(g.kc_fit)]
	assert(fired[0] != fired[1])
	g.an94_node.hide()
	g.kc_vm.show(); g.kc_vm_anim.play("idle")
	await settle(0.2)
	await picture("replay")
	g.kc_vm.hide()
	print("PASS akimbo on other players and in replays")
	# On the ground and back.
	g.perspective(false)
	g.ammo = 40; a.slots[0].in_left = 10
	var gun: Dictionary = g._held_gun(0)
	assert("akimbo" in gun.parts and gun.mag == 40)
	g._hold_gun(1, gun)
	assert(g.attach.paired(1) and g.ammo == 40 and g.attach.in_left(1) == 20)
	print("akimbo passed")
	quit()
