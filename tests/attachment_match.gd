extends SceneTree
# Plays every attachment on every assault rifle, submachine gun, shotgun and light machine gun in a real match scene.
# godot --script tests/attachment_match.gd [-- gun gun ... [pictures]]
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")
const Play = preload("res://sunset/attachment_play.gd")
var g
var shots := false

func _initialize(): run.call_deferred()

func frames(n: int):
	for i in n:
		await process_frame

func picture(name: String):
	if not shots: return
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.resize(640, 360)
	shot.save_png("res://build/match/%s.png" % name)

# The rifle in the operator's hands, from the left and a little in front.
func side_picture(name: String):
	var port := SubViewport.new()
	port.size = Vector2i(1280, 720); port.world_3d = root.world_3d
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new(); eye.fov = 45; eye.near = 0.02
	eye.cull_mask = 3
	port.add_child(eye); root.add_child(port)
	var hold: Node3D = g.get_node("Player/Operator").find_child("ThirdPersonWeaponAttach", true, false)
	var at: Vector3 = hold.global_position - g.actor.global_basis.z * 0.2
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eye.look_at_from_position(at - g.actor.global_basis.x * 1.0 - g.actor.global_basis.z * 0.45 + Vector3.UP * 0.15, at)
	for i in 3: await RenderingServer.frame_post_draw
	var shot := port.get_texture().get_image()
	shot.resize(640, 360)
	shot.save_png("res://build/match/%s.png" % name)
	port.free()

func equip(weapon: String, wanted: Array):
	C.primary_weapon = weapon
	C.primary_attachments = wanted
	C.secondary_attachments = []
	g.active_weapon = 0
	g._rebuild_guns()
	g.perspective(false)
	g.view_anim = g.an94_anim
	g.weapon_ammo[0] = g._slot_clip_size(0); g.weapon_reserve[0] = g._slot_start_ammo(0)
	g.ammo = g.weapon_ammo[0]; g.reserve = g.weapon_reserve[0]
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false
	await frames(2)

func settle(seconds: float):
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until: await process_frame

func aim(on: bool):
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = on
	Input.parse_input_event(press)
	await settle(0.5)
	if on: assert(g.ads_alpha > 0.9, "not aiming")

func run():
	var args := Array(OS.get_cmdline_user_args())
	shots = "pictures" in args and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 3
	C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g._begin_prematch()
	g.prematch_timer = 0.01
	await frames(60)
	g.bots_enabled = false
	for def in C.PRIMARY_WEAPONS + C.SECONDARY_WEAPONS:
		var gun: String = def.key
		if Parts.available(gun).is_empty() or (args.any(func(a): return Parts.GUNS.has(a)) and gun not in args): continue
		var plain: Dictionary = C.get_mw2_stats(gun).duplicate(true)
		for id in Parts.available(gun):
			if id == "akimbo": continue # tests/akimbo.gd
			await equip(def.name, [id])
			var play = g.attach
			assert(play.fitted(0) == [id], gun + " " + id)
			var st: Dictionary = g.slot_stats[0]
			var fitted_meshes: Array = g.an94_node.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.has_meta("attachment"))
			if id not in ["fmj", "selectfire", "burst", "semi", "xmags", "rapid", "longbarrel"] and gun + id != "pdw57grip":
				assert(fitted_meshes.size() > 0 and fitted_meshes.any(func(m): return m.visible), gun + " " + id + " is invisible")
			for clip in ["idle", "fire", "reload", "ads_up"]:
				assert(g.view_anim.has_animation(clip), "%s %s %s" % [gun, id, clip])
			var code: int = play.code(0)
			assert(Play.unpack(gun, code).fitted == [id])
			match id:
				"xmags": assert(st.clip_size > plain.clip_size)
				"silencer": assert(st.silenced)
				"fmj": assert(st.fmj)
				"rapid": assert(st.fire_time < plain.fire_time)
				"longbarrel": assert(st.max_range_m > plain.max_range_m)
			if st.get("is_sniper", false): assert(play.covered(0) == (id != "acog" and st.get("thermal", "") != "lens"), gun + " " + id + " scope picture")
			assert(g.sounds.has(st.fire_sound), "%s %s sound %s" % [gun, id, st.fire_sound])
			await settle(0.15)
			await picture("%s_%s_hip" % [gun, id])
			await aim(true)
			await picture("%s_%s_ads" % [gun, id])
			if st.get("is_sniper", false):
				assert(g.sniper_scope_overlay.visible == play.covered(0) and g.an94_node.visible != play.covered(0), gun + " " + id + " view")
			if id == "vzoom":
				for step in [1, 2, 0]:
					play.toggle()
					await settle(0.4)
					assert(absf(g.cam.fov - st.zoom_steps[step]) < 0.2, "%s zoom %d shows %f" % [gun, step, g.cam.fov])
					await picture("%s_vzoom_step%d_ads" % [gun, step])
			var had: int = g.ammo
			g.shot_timer = 0
			g._fire()
			assert(g.ammo == had - 1, gun + " " + id + " did not fire")
			g.burst_pending = 0
			if id == "silencer": assert(g.muzzle_timer <= 0)
			if not play.alt(0, ["under", "sight", "fire"]).is_empty():
				var rifle_ammo: int = g.ammo
				play.toggle()
				await settle(0.05)
				if g.swapping:
					await settle(g.swap_timer + 0.15)
					assert(not g.swapping, gun + id + " stuck")
				else:
					await settle(1.0)
				await aim(false)
				await picture("%s_%s_alt_hip" % [gun, id])
				await aim(true)
				await picture("%s_%s_alt_ads" % [gun, id])
				assert(Play.unpack(gun, play.code(0)).under == play.is_under(0))
				if play.is_under(0):
					assert(g.ammo == g.slot_stats[0].clip_size, gun + id + " under ammo")
					g.shot_timer = 0
					g._fire()
					await settle(0.12)
					await picture("%s_%s_alt_fire" % [gun, id])
					assert(g.ammo == g.slot_stats[0].clip_size - 1)
					if id != "flamer":
						await aim(false)
						if not g.reloading: g._start_reload()
						assert(g.reloading, gun + " " + id + " will not reload")
						await settle(0.5)
						await picture("%s_%s_alt_reload" % [gun, id])
						g._cancel_reload()
				g.shot_timer = 0
				await settle(0.1)
				play.toggle()
				await settle(maxf(g.swap_timer, 0.1) + 0.4)
				assert(not play.is_under(0) and not play.slots[0].flipped and not play.slots[0].fire, gun + id + " back")
				assert(g.ammo == rifle_ammo, "%s %s rifle ammo %d, was %d" % [gun, id, g.ammo, rifle_ammo])
			await aim(false)
			# The third person rifle carries it too.
			if shots and id not in ["fmj", "selectfire", "burst", "semi", "rapid", "longbarrel"]:
				await aim(false)
				g.perspective(true)
				await settle(0.3)
				await side_picture("%s_%s_third" % [gun, id])
				g.perspective(false)
			play.clear()
		assert(C.get_mw2_stats(gun) == plain, gun + " stats were changed")
		print(gun, " ok")
	print("attachment_match passed")
	quit()
