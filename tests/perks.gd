extends SceneTree
# Every perk: the list, both effects, the menus and what other players are told.
const C = preload("res://sunset/loadout.gd")
const Play = preload("res://sunset/perk_play.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const WANT := [["Sleight of Hand mw3", "Scavenger mw2", "Marathon bo1", "Lightweight bo1", "Flak Jacket bo1"],
	["Ghost bo1", "Hardline mw3", "Stopping Power mw2", "Toughness bo2", "Quickdraw mw3"],
	["Steady Aim mw3", "Ninja bo1", "SitRep mw3", "Tactical Mask bo1", "Blast Shield mw3"]]
var g

func _initialize(): run.call_deferred()

func wear(one := "None", two := "None", three := "None"):
	C.perk1_equip = one
	C.perk2_equip = two
	C.perk3_equip = three

func shot(label: String):
	if DisplayServer.get_name() == "headless": return
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/perk_%s.png" % label)

func heal():
	g.player_hp = 100
	g.player_dead = false
	g.viewkick = Vector2.ZERO

func blast_damage() -> int:
	heal()
	var mark := Node3D.new()
	g.add_child(mark)
	mark.global_position = g.actor.position + Vector3(4, 0.9, 0)
	g._explode_equipment({"node": mark}, 200.0, 75.0, 6.5, "TEST", true)
	mark.free()
	return 100 - g.player_hp

func run():
	root.unfocusable = true
	# ---- The list
	for t in 3:
		var list: Array = [C.PERK1_LIST, C.PERK2_LIST, C.PERK3_LIST][t]
		assert(list.map(func(p): return p.name + " " + p.game) == WANT[t])
		for p in list:
			assert(p.desc and p.pro and p.brief)
			for path in [C.get_perk_icon_path(p.key), C.get_pro_icon_path(p.key)]:
				assert(load(path).get_size() == Vector2(128, 128), path)
			for code in [Play.unpack(Play.pack())]: assert(code.size() == 6)
	for cc in C.DEFAULT_CLASSES:
		for i in 3: assert(C.get_perk_def(cc["perk%d" % (i + 1)]).cat == "PERK %d" % (i + 1))
	print("PASS list, icons and default classes")

	# ---- The menus
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu._open_lobby_class()
	await shot("class")
	for t in 3:
		var slot := "perk%d" % (t + 1)
		menu._open_weapon_select(slot)
		await process_frame
		assert(menu.weapon_grid.get_child_count() == 6) # and one for no perk
		await shot(slot)
		var tier: Array = [C.PERK1_LIST, C.PERK2_LIST, C.PERK3_LIST][t].duplicate()
		tier.sort_custom(func(a, b): return C.Progress.unlock_level(a.key) < C.Progress.unlock_level(b.key)) # as the menu shows them
		for i in 5:
			menu._open_weapon_select(slot)
			await process_frame
			var card: Button = menu.weapon_grid.get_child(i)
			assert(card.size.y >= card.get_child(1).get_combined_minimum_size().y, "text overflows its card")
			card.pressed.emit()
			assert(C["perk%d_equip" % (t + 1)] == tier[i].name)
			assert(menu.perk_icon_rects[slot].texture and menu.perk_pro_rects[slot].texture)
			assert(C.has_perk(tier[i].key))
	menu.free()
	print("PASS menus")

	# ---- In a match
	C.game_mode = "ffa"
	C.bot_count = 3
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	for one in g.bots: one.kit.perks = [] # random ones would change the numbers
	current_scene = g
	for i in 60: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.prematch_active = false
	g.prematch_class_picked = true
	g.picker.hide()
	g.vm_loco = "idle"
	g.actor.position = Vector3(0, -1.5, -6)
	var b = g.bots[0]
	var other = g.bots[1]
	for bot in g.bots:
		bot.body.position = Vector3(20 + bot.slot * 3, -1.5, -30)
	await physics_frame
	await physics_frame

	# Sleight of Hand
	var times := []
	for perk in ["None", "Sleight of Hand"]:
		wear(perk)
		g.swapping = false
		g.reloading = false
		g.ammo = 5
		g.reserve = 60
		g._start_reload()
		var reload: float = g.reload_timer if "reload_timer" in g else 1.0 / g.view_anim.speed_scale
		var pace: float = g.view_anim.get_playing_speed()
		g._cancel_reload()
		g.vm_loco = "idle"
		g._start_weapon_switch()
		times.append([pace, g.swap_timer])
		g.swapping = false
	assert(is_equal_approx(times[1][0], times[0][0] * 2.0), str(times))
	assert(is_equal_approx(times[1][1], times[0][1] * 0.5), str(times))

	# Scavenger
	wear()
	var plain: int = g._slot_start_ammo(0)
	wear("Scavenger")
	assert(g._slot_start_ammo(0) == plain + 2 * g._slot_clip_size(0))
	g._spawn_scavenger_pack(g.actor.position)
	assert(g.scav_packs.size() == 1)
	g.weapon_reserve[0] = 0
	g.reserve = 0
	g._update_scavenger_packs(0.01)
	assert(g.scav_packs.is_empty() and g.weapon_reserve[0] > 0)

	# Marathon and Lightweight
	var ran := []
	for perk in ["None", "Marathon", "Lightweight"]:
		wear(perk)
		g.perks.sprint_ready = 0.0
		g.equip_active_slot = ""
		g.shot_timer = 0.0
		g.vm_loco = "idle"
		g.stance = 0
		g.sprint_stamina = g.SPRINT_MAX_TIME
		g.sprint_exhausted = false
		g.actor.position = Vector3(0, -1.5, 0)
		g.actor.velocity = Vector3.ZERO
		var fastest := 0.0
		for i in 400:
			g.actor.position = Vector3(0, g.actor.position.y, 0)
			g.move_player(1.0 / 60.0, Vector3(0, 0, -1), true)
			if i > 30: fastest = maxf(fastest, Vector2(g.actor.velocity.x, g.actor.velocity.z).length())
		ran.append([g.sprinting, fastest])
	assert(not ran[0][0] and ran[1][0], str(ran))
	assert(absf(ran[2][1] / ran[0][1] - Play.LIGHT) < 0.02, str(ran))
	for perk in ["None", "Lightweight"]:
		wear(perk)
		heal()
		g.actor.position = Vector3(0, -1.5, 0)
		g.actor.velocity = Vector3.DOWN * 0.1
		for i in 10: g.move_player(1.0 / 60.0, Vector3.ZERO, false)
		g.player_was_on_floor = false
		g.player_air_vy = -13.0
		g._update_player_footsteps(0.016)
		assert((g.player_hp == 100) == (perk == "Lightweight"), "fall with %s: %d" % [perk, g.player_hp])

	# Flak Jacket, Blast Shield
	wear()
	var raw := blast_damage()
	wear("Flak Jacket")
	var flak := blast_damage()
	wear("None", "None", "Blast Shield")
	var shield := blast_damage()
	assert(raw > 40 and absf(flak - raw * 0.35) <= 1 and absf(shield - raw * 0.45) <= 1, "%d %d %d" % [raw, flak, shield])
	for perk in ["None", "Flak Jacket"]:
		wear(perk)
		heal()
		g.active_equipment.clear()
		for loose in g.grenades: loose.node.queue_free() # what the bots threw meanwhile
		g.grenades.clear()
		g._spawn_bot_grenade(g.actor.position + Vector3(0.5, 1, 0), g.actor.position, b)
		g.grenades[0].fuse = 1.2
		g.grenades[0].node.global_position = g.actor.position + Vector3(0.6, 0.1, 0)
		g.perks.update(0.016)
		if perk == "None":
			assert(g.perks.back_label.visible)
			await shot("throw_back")
		assert(g.perks.throw_back())
		assert(g.grenades.is_empty() and g.active_equipment.size() == 1)
		assert(is_equal_approx(g.active_equipment[0].fuse, 3.5 if perk == "Flak Jacket" else 1.2))
		assert(not g.perks.throw_back())
	# The returned grenade belongs to the player.
	b.body.position = g.actor.position + Vector3(12, 0, 0)
	b.hp = 100
	b.alive = true
	var kills: int = g.player_kills
	g.active_equipment[0].node.global_position = b.body.position + Vector3.UP * 0.5
	g.active_equipment[0].vel = Vector3.ZERO
	g.active_equipment[0].fuse = 0.01
	g._update_player_equipment(0.02)
	assert(g.player_kills == kills + 1, "returned grenade kill")
	print("PASS blue perks")

	# Hardline
	wear()
	assert(g._streak_req(7) == 7)
	wear("None", "Hardline")
	assert(g._streak_req(7) == 6)
	g.current_killstreak = 0
	for i in 2:
		other.alive = true
		other.hp = 100
		g._damage_bot(other, 40, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
		g._damage_bot(other, 90, false, g.bots[2])
	assert(g.current_killstreak == 1 and g.perks.assists == 0)
	other.alive = true
	other.hp = 100
	g._damage_bot(other, 100, false, g.bots[2])
	assert(g.perks.assists == 0, "no help, no assist")

	# Stopping Power
	wear()
	var bullet: int = g._calc_weapon_damage(0, 5.0)
	wear("None", "Stopping Power")
	assert(absf(g._calc_weapon_damage(0, 5.0) - bullet * 1.4) <= 1 and g.perks.vehicle() > 1.0)

	# Toughness
	for perk in ["None", "Toughness"]:
		wear("None", perk)
		var kick := 0.0
		for i in 60:
			g.viewkick = Vector2.ZERO
			g._trigger_damage_indicator(g.actor.position + Vector3(5, 0, 0))
			kick += g.viewkick.x / 60.0
		assert(kick < 0.0095 if perk == "Toughness" else kick > 0.02, "%s %f" % [perk, kick])
	g.viewkick = Vector2.ZERO

	# Quickdraw
	var aim := []
	for perk in ["None", "Quickdraw"]:
		wear("None", perk)
		g.equip_active_slot = ""
		g.swapping = false
		g.sprinting = false
		g.reloading = false
		g.vm_loco = "idle"
		g.aim_toggle_mode = true
		g.ads_toggled = true
		g.ads_alpha = 0.0
		g._update_ads(0.05)
		aim.append(g.ads_alpha)
		g.ads_toggled = false
		g.ads_alpha = 0.0
		g.equip_active_slot = "lethal"
		g.equip_cook_time = 0.0
		g._begin_equip_throw_phase()
		g.equip_released = false
		var spent := 0.0
		while not g.equip_active_slot.is_empty() and spent < 3.0:
			g._update_player_equipment(0.01)
			spent += 0.01
		aim.append(spent)
	assert(absf(aim[2] / aim[0] - 1.5) < 0.02 and aim[3] < aim[1] - 0.2, str(aim))
	g.active_equipment.clear()

	# Enemy spy plane, Ghost, and shooting it down
	for slot in g.perks.uavs.keys(): g.perks._land(slot)
	g.perks.runs.clear()
	for i in 3: g.perks.bot_scored(g.bots[2])
	assert(g.perks.uavs.size() == 1)
	for perk in ["None", "Ghost"]:
		wear("None", perk)
		g.player_dead = false
		for bot in g.bots:
			bot.alive = true
			bot.hp = 100
			bot.state = "patrol"
			bot.detour_duration = 0.0
			bot.body.position = g.actor.position + Vector3(10 + bot.slot, 0, 6)
		g.perks.sweep = 0.0
		g.perks._update_uavs(0.01)
		assert(g.bots.any(func(x): return x.detour_duration > 0.0) == (perk == "None"), perk)
	wear("None", "Stopping Power")
	var plane: StaticBody3D = g.perks.uavs[2].node
	await physics_frame
	await physics_frame
	var way: Vector3 = (plane.global_position - Vector3(0, 12, 0)).normalized()
	var before: int = g.perks.uavs[2].hp
	g._trace_bullet(Vector3(0, 12, 0), way)
	assert(g.perks.uavs[2].hp < before, "bullets reach the spy plane")
	g.cam.global_position = Vector3(0, 12, 0)
	g.cam.look_at(plane.global_position)
	g.cam.fov = 18
	await shot("uav")
	g.cam.fov = 70
	g.perks.hit_uav(2, 2000)
	assert(g.perks.uavs.is_empty())
	print("PASS red perks")

	# Steady Aim Pro
	for perk in ["None", "Steady Aim"]:
		wear("None", "None", perk)
		g.sprinting = true
		g.reloading = false
		g.move_player(0.001, Vector3.ZERO, false)
		assert(absf(g.perks.sprint_ready - (0.1 if perk == "Steady Aim" else 0.2)) < 0.02, str(g.perks.sprint_ready))
	# Ninja and SitRep
	wear()
	assert(g.perks.step_gain(b) == [0.0, 22.0])
	for perk in ["Ninja", "SitRep"]:
		wear("None", "None", perk)
		assert(g.perks.step_gain(b)[0] > 0.0 and g.perks.step_gain(b)[1] > 22.0)
	for perk in ["None", "Ninja"]:
		wear("None", "None", perk)
		b.body.position = g.actor.position + Vector3(4, 0, 0)
		g.stance = 0
		for i in 8: g.move_player(1.0 / 60.0, Vector3(0, 0, -1), false) # moves the bots too
		b.body.position = g.actor.position + Vector3(4, 0, 0)
		b.state = "patrol"
		b.alert_timer = 0.0
		g.perks.listen = 0.0
		g.perks._be_heard(0.01)
		assert((b.alert_timer > 0.0) == (perk == "None"), "hearing with " + perk)
	# SitRep, with nothing a bot threw meanwhile
	for old in g.grenades:
		if is_instance_valid(old.node): old.node.queue_free()
	g.grenades.clear()
	for id in g.gear.mines.keys():
		g.gear.mines[id].node.queue_free()
		g.gear.mines.erase(id)
	g._spawn_bot_grenade(g.actor.position + Vector3(0, 1, 0), g.actor.position + Vector3(0, 0, -5), b)
	g.grenades[0].node.global_position = g.actor.position + Vector3(0, 0.1, -5)
	for perk in ["None", "SitRep", "None"]:
		wear("None", "None", perk)
		g.perks.mark_wait = 0.0
		g.perks._mark_explosives(0.2)
		assert((g.perks.marked.size() == 1) == (perk == "SitRep"))
	wear("None", "None", "SitRep")
	g.actor.position = Vector3(0, -1.5, -6)
	g.grenades[0].node.global_position = Vector3(-22, -1.2, -6)
	g.perks.mark_wait = 0.0
	g.perks._mark_explosives(0.2)
	g.cam.global_position = Vector3(0, 0.1, -6)
	g.cam.look_at(g.grenades[0].node.global_position)
	for bot in g.bots: bot.body.hide()
	await shot("sitrep")
	for bot in g.bots: bot.body.show()
	g.grenades[0].node.free()
	g.grenades.clear()
	g.perks.mark_wait = 0.0
	g.perks._mark_explosives(0.2)
	assert(g.perks.marked.is_empty())
	# Tactical Mask
	for perk in ["None", "Tactical Mask", "Blast Shield"]:
		wear("None", "None", perk)
		g.flash_blind_timer = 0.0
		g.concuss_timer = 0.0
		b.alive = true
		b.hp = 100
		for turn in 12:
			b.body.position = g.actor.position + Vector3(2.5, 0, 0).rotated(Vector3.UP, turn * TAU / 12.0)
			if g._has_blast_los(g.actor.position + Vector3(1, 1, 0), b.body.position): break
		b.radar_ping = 0.0
		for kind in ["flash", "concussion"]:
			g._launch_frag(g.actor.position + Vector3(1, 1, 0), Vector3.ZERO, 0.0)
			g.active_equipment[-1].key = kind
			g._update_player_equipment(0.001)
		var share := {"None": 1.0, "Tactical Mask": 0.1, "Blast Shield": 0.5}[perk] as float
		assert(g.flash_blind_timer > 2.0 * share and g.flash_blind_timer < 3.7 * share, "%s %f" % [perk, g.flash_blind_timer])
		assert(g.concuss_timer > 2.0 * share and g.concuss_timer < 4.5 * share, "%s %f" % [perk, g.concuss_timer])
		assert((b.radar_ping > 0.0) == (perk == "Tactical Mask"), "%s ping %s sight %s" % [perk, b.radar_ping, g._has_blast_los(g.actor.position + Vector3(1, 1, 0), b.body.position)])
	g.flash_blind_timer = 0.0
	g.concuss_timer = 0.0
	g.concuss_flash_timer = 0.0
	print("PASS green perks")

	# ---- Other people
	wear()
	heal()
	b.alive = true
	b.hp = 100
	b.body.collision_layer = g.ENEMY_MASK
	for bot in g.bots.slice(1): bot.body.position = Vector3(30, -1.5, -30)
	b.body.position = g.actor.position + Vector3(0, 0, -6)
	g.cam.global_position = g.actor.position + Vector3.UP * 1.5
	g.cam.look_at(b.body.position + Vector3.UP * 1.1)
	await physics_frame
	await physics_frame
	g.perks._update_target()
	assert(g.perks.target == b and g.perks.target_label.visible)
	await shot("name")
	g.perks.peers[0] = ["ghost"]
	g.perks._update_target()
	assert(g.perks.target == b, "Ghost hides the name only with its Pro")
	g.perks.peers[0] = ["ghost", "ghost_pro"]
	g.perks._update_target()
	assert(g.perks.target == null and not g.perks.target_label.visible)
	g.perks.peers.clear()

	Net.pending = [WebSocketPeer.new(), [0, ["Local", "Remote", "Third", "Fourth"], "ffa", 0, 30]]
	var net := Net.new(g)
	g.online = net
	var relay := Round.new({"ids": [5, 6], "mode": "ffa", "level": 0}, {5: {"nickname": "Local", "ws": WebSocketPeer.new()}, 6: {"nickname": "Remote", "ws": WebSocketPeer.new()}}, 0)
	relay.loaded[6] = true
	relay.phase = "play"
	var checked := 0
	for one in C.PERK1_LIST:
		for two in C.PERK2_LIST:
			for three in C.PERK3_LIST:
				wear(one.name, two.name, three.name)
				relay.events.clear()
				relay.receive(6, JSON.stringify([8, relay.rows[1][6], 0, Play.STATE, Play.pack(), 200, 700, 0, 0, 0]), 0)
				assert(relay.events.size() == 1, "relay refused perks")
				net.event(JSON.parse_string(JSON.stringify(relay.events[0])))
				assert(g.perks.peers[0] == [one.key, one.key + "_pro", two.key, two.key + "_pro", three.key, three.key + "_pro"])
				checked += 1
	assert(g.perks.uavs.has(0), "spy plane of another player")
	assert(g.perks.has(b, "blast_shield") and g.perks.blast_on(b, 100) == 16 and g.perks.blast_on(b, 100, true) == 45)
	# Theirs is shot down here, ours is shot down there.
	g.uav_active_timer = 20.0
	g.perks.uav_hp = 300
	for i in 2: net.event([8, 1, 0, Play.UAV_HIT, 200, 0, 0, 0, 0, 0])
	assert(g.uav_active_timer == 0.0)
	# Their explosives, and throwing one back.
	var frag: int = 3 + net.equipment.find_custom(func(d): return d.key == "frag")
	var at: Vector3 = g.actor.position * 100
	net.event([8, 1, 9, frag, roundi(at.x + 60), roundi(at.y + 20), roundi(at.z), 0, 0, 0])
	wear("Flak Jacket", "None", "SitRep")
	g.perks.mark_wait = 0.0
	g.perks._mark_explosives(0.2)
	assert(g.perks.marked.size() == 1)
	g.active_equipment.clear()
	g.swapping = false
	g.shot_timer = 0.0
	assert(g.perks.throw_back() and net.props.is_empty() and g.active_equipment.size() == 1)
	# And somebody taking ours.
	g.active_equipment[0].online_id = 41
	net.event([8, 1, 0, Play.THROWN_BACK, 41, 0, 0, 0, 0, 0])
	assert(g.active_equipment.is_empty())
	# Garbage from the network
	net.event([8, 1, 0, Play.STATE, -50, 99999, -4, 0, 0, 0])
	net.event([8, 1, 0, Play.STATE, 99999, 0, 0, 0, 0, 0])
	net.event([8, 1, 0, 99, 1, 2, 3, 4, 5, 6])
	print("PASS other players, ", checked, " combinations")
	g.online = null
	g.free()

	# The party modes keep their own set.
	for mode in ["sticks", "gun", "chamber"]:
		C.game_mode = mode
		assert(C.has_perk("marathon") and C.has_perk("lightweight") and not C.has_perk("ninja"))
	C.game_mode = "tdm"
	print("PASS ALL PERKS")
	quit()
