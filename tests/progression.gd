extends SceneTree
# Weapon levels, camo challenges and Pro perks: the rules, the save, the menus, a match with bots and one online.
const C = preload("res://sunset/loadout.gd")
const P = preload("res://sunset/progress.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const Gear = preload("res://sunset/bot_gear.gd")
const Career = preload("res://sunset/career.gd")
var g

func _initialize(): run.call_deferred()

func shot(label: String):
	if DisplayServer.get_name() == "headless": return
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/prog_%s.png" % label)

func wear(one := "None", two := "None", three := "None"):
	C.perk1_equip = one
	C.perk2_equip = two
	C.perk3_equip = three

func clean():
	P.fetch()
	P.guns = {}
	P.pro = {}
	P.player.xp = P.RANKS[79] # everything that player levels open

func rules():
	clean()
	assert(range(2, 32).map(func(l): return P.step(l)) == range(1500, 30501, 1000))
	var sum := 0
	for l in range(2, 32):
		sum += P.step(l)
		assert(P.total(l) == sum)
	var tops := {"ASSAULT RIFLE": 31, "SUBMACHINE GUN": 31, "SHOTGUN": 25, "LIGHT MACHINE GUN": 31, "SNIPER RIFLE": 31, "HANDGUN": 20, "MACHINE PISTOL": 20}
	var checked := 0
	for def in C.PRIMARY_WEAPONS + C.SECONDARY_WEAPONS:
		var gun: String = def.key
		assert(P.level(gun) == 1 and P.top_level(gun) == tops.get(def.cat, 1), gun)
		var order := P.attachment_order(gun)
		var at := order.map(func(id): return P.attachment_level(gun, id))
		if order.size() == 9 and P.top_level(gun) == 31: assert(at == [2, 4, 7, 10, 13, 16, 20, 25, 30])
		for i in order.size():
			assert(at[i] > (at[i - 1] if i else 1) and at[i] <= P.top_level(gun) and order[i] in P.EASE, "%s %s" % [gun, at])
			assert(not P.has_attachment(gun, order[i]))
			checked += 1
		if not tops.has(def.cat): continue
		var one: bool = def.cat in ["SHOTGUN", "SNIPER RIFLE"]
		assert(P.BASIC.map(func(c): return P.camo_goal(gun, c)) == ([5, 10, 25, 50, 75, 100, 150, 200, 250] if one else [5, 10, 15, 20, 30, 40, 50, 75, 100]))
		assert(P.camo_goal(gun, "fall") == (10 if def.cat in ["ASSAULT RIFLE", "LIGHT MACHINE GUN", "SNIPER RIFLE"] else 30))
		assert(["cherry_blossom", "carbon_fiber", "afterlife", "115", "gold"].map(func(c): return P.camo_goal(gun, c)) == ([50, 50, 5, 10, 14] if one else [150, 150, 20, 10, 14]))
	assert(C.CAMOS.slice(1).map(func(c): return c.key) == P.BASIC + P.ADVANCED + ["gold", "diamond", "dark_matter"])
	# Levels, and what each brings
	var news := P.add_xp("an94", 1499)
	assert(news.is_empty() and P.level("an94") == 1 and P.toward("an94") == [1499, 1500])
	news = P.add_xp("an94", 1)
	assert(P.level("an94") == 2 and news.map(func(n): return n.kind) == ["level", "attachment"] and P.has_attachment("an94", "reflex"), str(news))
	assert(not P.has_attachment("an94", "holo") and P.level("m4a1") == 1)
	assert(P.add_xp("an94", 480000 - 1500).filter(func(n): return n.kind == "attachment").size() == 8)
	assert(P.level("an94") == 31 and P.toward("an94") == [0, 0] and P.add_xp("an94", 500).is_empty())
	assert(P.add_xp("rpg7", 5000).is_empty() and P.level("rpg7") == 1)
	# The first nine share one count, and the next five wait for the last of them in the match code
	assert(P.add_camo("an94", "basic", 5)[0].name.begins_with("Desert"))
	assert(P.earned("an94", "desert") and not P.earned("an94", "arctic") and P.camo_count("an94", "arctic") == 5)
	assert(not P.advanced_open("an94"))
	assert(P.add_camo("an94", "basic", 95).size() == 8 and P.advanced_open("an94"))
	for camo in P.ADVANCED:
		news = P.add_camo("an94", camo, P.camo_goal("an94", camo))
	assert(news.size() == 2 and news[1].name.begins_with("Gold"), str(news))
	# Diamond for a class, Dark Matter for all of them
	assert(not P.earned("an94", "diamond"))
	for cat in tops:
		for gun in P.of_class(cat):
			assert(not P.earned("an94", "dark_matter") and not P.earned("rpg7", "dark_matter"))
			if gun == "an94": continue
			P.add_camo(gun, "basic", 250)
			for camo in P.ADVANCED: news = P.add_camo(gun, camo, 150)
		assert(P.earned(P.of_class(cat)[0], "diamond") and news.any(func(n): return n.name.begins_with("Diamond")), cat)
	assert(news[-1].name.begins_with("Dark Matter") and P.earned("rpg7", "dark_matter") and P.earned("m4a1", "dark_matter"))
	# Pro
	assert(P.PRO.size() == 15 and P.PRO.values().map(func(v): return v[0]) == [100, 150, 30000, 150, 75, 100, 100, 250, 100, 100, 150, 75, 50, 75, 75])
	assert(P.add_pro("ninja", 74).is_empty() and not P.has_pro("ninja") and P.add_pro("ninja")[0].name == "Ninja Pro" and P.has_pro("ninja"))
	assert(P.add_pro("ninja").is_empty())
	print("PASS rules, ", checked, " attachments placed")

func saving():
	P.save()
	assert(FileAccess.file_exists(P.path) and not P.dirty)
	P.loaded_from = ""
	assert(P.level("an94") == 31 and P.earned("an94", "gold") and P.has_pro("ninja") and P.earned("rpg7", "dark_matter"))
	P.add_xp("m4a1", 1500)
	P.save()
	# A broken save falls back to the one before it.
	var f := FileAccess.open(P.path, FileAccess.WRITE)
	f.store_string("[an94\nxp=")
	f.close()
	P.loaded_from = ""
	assert(P.level("an94") == 31 and P.level("m4a1") == 1)
	# Nonsense in a save is ignored.
	f = FileAccess.open(P.path, FileAccess.WRITE)
	f.store_string("[an94]\nxp=-50\nbasic=\"many\"\n[nothing]\nxp=900\n[pro]\nninja=40\nhack=9\n")
	f.close()
	P.loaded_from = ""
	assert(P.level("an94") == 1 and P.done("an94", "basic") == 0 and P.pro_count("ninja") == 40 and P.guns.size() == 1 and P.pro.size() == 1)
	print("PASS saving")

func menus():
	clean()
	P.guns = {"an94": {"xp": 7500, "basic": 12}, "deagle": {"xp": 1500}}
	P.pro = {"sleight_of_hand": 34, "quickdraw": 100, "marathon": 12345}
	C.custom_classes[0].merge({"primary_attachments": ["reflex", "gl"], "primary_camo": "Gold"}, true)
	C.select_class(0)
	assert(P.level("an94") == 4 and C.primary_attachments == ["reflex"] and C.primary_camo == "Default")
	assert(C.custom_classes[0].primary_attachments == ["reflex", "gl"], "a locked pick waits for its unlock")
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu._open_lobby_class()
	await process_frame
	assert(menu.level_lines.primary[0].text.begins_with("LEVEL 4 / 31"), menu.level_lines.primary[0].text)
	await shot("class")
	var page: Rect2 = menu.class_panel.get_child(0).body.get_global_rect()
	assert(page.end.y <= menu.size.y, "class page fits: %s in %s" % [page, menu.size])
	# Attachments
	menu._open_attachments("primary", 1)
	await process_frame
	var panel = menu.attachment_panel
	assert(panel.buttons.keys() == P.attachment_order("an94"))
	for id in panel.buttons:
		var open: bool = P.level("an94") >= P.attachment_level("an94", id)
		if not open: assert(panel.buttons[id].disabled, id)
	await shot("attachments")
	# Camos
	menu._open_camo_for_slot("primary")
	await process_frame
	menu._on_select_camo("Arctic")
	assert(C.primary_camo == "Arctic")
	menu._on_select_camo("Multicam")
	assert(C.primary_camo == "Arctic" and "12 / 15" in menu.camo_task.text, menu.camo_task.text)
	await shot("camo")
	for def in C.CAMOS.slice(10):
		menu._on_select_camo(def.name)
		assert(menu.camo_task.text == "LOCKED    •    COMPLETE KRYPTEK FIRST" and C.primary_camo == "Arctic", def.name)
	await shot("camo_secret")
	P.guns.an94.basic = 100
	menu._refresh_camo_grid()
	for def in C.CAMOS.slice(10):
		menu._show_camo(C.get_camo_def(def.name))
		assert(P.camo_task("an94", def.key) in menu.camo_task.text and not "KRYPTEK FIRST" in menu.camo_task.text, menu.camo_task.text)
	P.guns.an94.basic = 12
	var sheet = menu.camo_panel.get_child(0)
	assert(sheet.body.get_global_rect().end.y <= menu.size.y, "camo page fits: %s" % sheet.body.get_global_rect())
	menu._open_weapon_select("primary")
	await process_frame
	await shot("weapons")
	# Perks
	for i in 3:
		var slot := "perk%d" % (i + 1)
		menu._open_weapon_select(slot)
		await process_frame
		assert(menu.weapon_grid.get_child_count() == 6)
		for card in menu.weapon_grid.get_children().slice(0, 5):
			assert(card.size.y >= card.get_child(1).get_combined_minimum_size().y + 24, "text overflows its card")
		await shot(slot)
		menu.weapon_grid.get_child(5).pressed.emit()
		assert(C[slot + "_equip"] == "None")
		await process_frame
	await shot("no_perks")
	menu.free()
	# The choice of no perk survives a restart.
	C.tuning_path = "user://test_prog_tuning_%d.cfg" % OS.get_process_id()
	C.tuning_loaded = true
	C.save_tuning()
	C.custom_classes[0].perk1 = "Marathon"
	C.tuning_loaded = false
	C.load_tuning()
	assert(C.custom_classes[0].perk1 == "None" and C.perk1_equip == "None")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(C.tuning_path))
	C.tuning_path = C.LEGACY_PATH
	print("PASS menus")

func start(mode := "ffa", bots := 4, public := true, online := []):
	C.game_mode = mode
	C.bot_count = bots
	if online: Net.pending = online
	elif public: root.get_node("VideoConfig").solo_find_game = true
	g = load("res://sunset/play.tscn").instantiate()
	if online: g.process_mode = Node.PROCESS_MODE_DISABLED # nobody is at the other end, and the match would leave
	root.add_child(g)
	for one in g.bots: one.kit.perks = [] # random ones would change the numbers
	current_scene = g
	for i in 20: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.prematch_active = false
	g.prematch_class_picked = true
	g.picker.hide()
	g.vm_loco = "idle"
	g.score_limit = 100000
	g.actor.position = Vector3(0, -1.5, -6)
	g.tally.clock = 50.0

func stand(bot, at: Vector3, facing := true):
	bot.alive = true
	bot.hp = 100
	bot.body.position = g.actor.position + at
	bot.body.rotation.y = atan2(at.x, at.z) + (0.0 if facing else PI)
	bot.body.force_update_transform()

func leave():
	current_scene = null
	g.queue_free()
	for i in 3: await process_frame

# One kill with the gun in hand. Two shots unless it should be a one-shot kill.
func kill(bot, head := false, at := Vector3(6, 0, 0), single := false, facing := true):
	stand(bot, at, facing)
	if not single:
		g.tally.fired()
		g._damage_bot(bot, 40, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
	g.tally.fired()
	g._damage_bot(bot, 150, head, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)

# A direction with nothing standing in the next six metres.
func open_side() -> Vector3:
	var space = g.get_world_3d().direct_space_state
	for i in 32:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 32.0)
		if [0.25, 0.7, 1.4].all(func(h): return space.intersect_ray(PhysicsRayQueryParameters3D.create(g.actor.position + Vector3.UP * h, g.actor.position + way * 6.0 + Vector3.UP * h, 1, [g.actor.get_rid()])).is_empty()):
			return way
	assert(false, "no open side")
	return Vector3.ZERO

# Forget streaks so a kill is worth only itself.
func calm():
	g.multikill_timer = 0.0
	g.multikill_count = 0
	g.gun_killstreak = 0
	g.current_killstreak = 0
	g.tally.nemesis = -1
	g.tally.clock += 30.0
	g.medal_queue.clear()

func gained(what: Callable) -> int:
	var before := P.done("an94", "xp")
	what.call()
	return P.done("an94", "xp") - before

func offline():
	var b
	# A custom game shows medals and saves nothing.
	clean()
	C.select_class(0)
	wear("Sleight of Hand", "Stopping Power", "Steady Aim")
	await start("ffa", 3, false)
	kill(g.bots[0], true)
	assert(P.guns.is_empty() and P.pro.is_empty() and not g.medal_queue.is_empty() and not g.tally.counting)
	await leave()

	await start()
	b = g.bots[0]
	assert(g.tally.counting and g.slot_defs[0].key == "an94")
	calm()
	assert(gained(kill.bind(b)) == 100)
	calm()
	assert(gained(kill.bind(b, true)) == 125 and P.done("an94", "basic") == 1)
	calm()
	assert(gained(kill.bind(b, false, Vector3(0, 0, 30))) == 125, "longshot")
	calm()
	assert(gained(kill.bind(b, false, Vector3(6, 0, 0), true)) == 125, "one shot")
	calm()
	g.tally.died(b)
	assert(gained(kill.bind(g.bots[1])) == 100 and g.tally.nemesis == b.slot)
	calm()
	g.tally.nemesis = b.slot
	assert(gained(kill.bind(b)) == 125 and g.tally.nemesis == -1, "revenge")
	assert(g.medal_queue.any(func(m): return m.title == "REVENGE" and "+25 WEAPON XP" in m.sub), str(g.medal_queue))
	# Another bot softened it up, so it is no one-shot kill.
	calm()
	stand(b, Vector3(6, 0, 0))
	g._damage_bot(b, 30, false, g.bots[1])
	g.tally.fired()
	assert(gained(func(): g._damage_bot(b, 150, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)) == 100)
	# Double, triple, quad, Bloodthirsty and the streaks after it
	calm()
	assert(range(4).map(func(i): return gained(kill.bind(g.bots[i]))) == [100, 150, 175, 200])
	calm()
	var streak := []
	for i in 31:
		g.multikill_timer = 0.0
		streak.append(gained(kill.bind(b)))
	for i in 31: assert(streak[i] == 100 + {5: 100, 10: 200, 15: 300, 20: 400, 25: 500, 30: 1000}.get(i + 1, 0), str(streak))
	# An assist goes to the gun that did the damage.
	calm()
	stand(b, Vector3(6, 0, 0))
	g.tally.fired()
	g._damage_bot(b, 40, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
	g.active_weapon = 1
	assert(gained(func(): g._damage_bot(b, 90, false, g.bots[2])) == 25)
	kill(b)
	assert(P.done(g.slot_defs[1].key, "xp") >= 100 and g.slot_defs[1].key != "an94")
	g.active_weapon = 0
	# Equipment and the knife level no gun.
	calm()
	assert(gained(func():
		stand(b, Vector3(6, 0, 0))
		g._damage_bot(b, 200, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, false)
		stand(b, Vector3(6, 0, 0))
		g._damage_bot(b, 250, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, false, "throwingknife")
		g.player_melee_active = true
		kill(b)
		g.player_melee_active = false) == 0)
	print("PASS weapon XP")

	# ---- Camos
	P.guns = {"an94": {"basic": 99}}
	wear()
	calm()
	kill(b, true, Vector3(0, 0, 30))
	assert(P.advanced_open("an94") and P.done("an94", "fall") == 0 and P.done("an94", "cherry_blossom") == 0, "the kill that opens them does not count")
	calm()
	kill(b, false, Vector3(0, 0, 30))
	kill(g.bots[1])
	assert(P.ADVANCED.map(func(c): return P.done("an94", c)) == [1, 2, 2, 1, 0], str(P.guns))
	g.gun_killstreak = 4
	kill(b)
	assert(P.done("an94", "115") == 1)
	wear("Marathon")
	g.attach.slots[0].fitted = ["reflex"]
	kill(b)
	assert(P.done("an94", "cherry_blossom") == 3 and P.done("an94", "carbon_fiber") == 3)
	g.attach.slots[0].fitted = []
	# The classes that count one-shot kills
	var real: Dictionary = g.slot_defs[0]
	g.slot_defs[0] = C.get_weapon_def("cheytac")
	kill(b, true)
	assert(P.done("cheytac", "basic") == 0)
	kill(b, false, Vector3(6, 0, 0), true)
	assert(P.done("cheytac", "basic") == 1)
	g.slot_defs[0] = C.get_weapon_def("mp7")
	P.guns["mp7"] = {"basic": 100}
	calm()
	kill(b, false, Vector3(0, 0, 30))
	assert(P.done("mp7", "fall") == 0)
	g.tally.nemesis = b.slot
	kill(b)
	assert(P.done("mp7", "fall") == 1)
	g.slot_defs[0] = real
	print("PASS camo challenges")

	# ---- Pro perk challenges
	P.pro = {}
	var count := func(key: String, what: Callable) -> int:
		var before := P.pro_count(key)
		what.call()
		return P.pro_count(key) - before
	wear("Sleight of Hand", "Stopping Power", "Steady Aim")
	calm()
	g.ads_alpha = 0.0
	assert(count.call("stopping_power", kill.bind(b)) == 1)
	assert(count.call("sleight_of_hand", kill.bind(b)) == 0)
	g.reload_ammo_added = false
	g._apply_reload_ammo()
	assert(count.call("sleight_of_hand", kill.bind(b)) == 1)
	g.tally.clock += 5.1
	assert(count.call("sleight_of_hand", kill.bind(b)) == 0)
	assert(count.call("steady_aim", kill.bind(b)) == 1)
	g.ads_alpha = 1.0
	assert(count.call("steady_aim", kill.bind(b)) == 0)
	assert(P.pro_count("quickdraw") == 0, "only the equipped perk counts")
	wear("Lightweight", "Quickdraw", "Ninja")
	g.ads_held = true
	g.tally.update(0.01)
	assert(count.call("quickdraw", kill.bind(b)) == 1)
	for i in 110: g.tally.update(0.01)
	assert(count.call("quickdraw", kill.bind(b)) == 0)
	g.ads_held = false
	g.ads_alpha = 0.0
	assert(count.call("lightweight", kill.bind(b)) == 0)
	g.actor.velocity = Vector3(3, 0, 0)
	assert(count.call("lightweight", kill.bind(b)) == 1)
	g.actor.velocity = Vector3.ZERO
	assert(count.call("ninja", kill.bind(b)) == 0)
	assert(count.call("ninja", kill.bind(b, false, Vector3(6, 0, 0), false, false)) == 1)
	assert(not g._bot_faces(b, g.actor.position))
	wear("Marathon", "Ghost", "Tactical Mask")
	g.sprinting = true
	assert(count.call("marathon", func():
		for i in 100:
			g.actor.position.x += 0.1
			g.player_was_on_floor = true
			g.floor_grace = 0.2
			g._update_player_footsteps(0.016)) in [9, 10])
	g.sprinting = false
	g.actor.position = Vector3(0, -1.5, -6)
	assert(count.call("ghost", kill.bind(b)) == 0)
	g.perks.enemy_uav(2, 20.0, 700)
	assert(count.call("ghost", kill.bind(b)) == 1)
	g.perks._land(2)
	assert(count.call("tactical_mask", kill.bind(b)) == 0)
	g.perks.dazed(b)
	assert(count.call("tactical_mask", kill.bind(b)) == 1)
	g.tally.clock += 7.0
	assert(count.call("tactical_mask", kill.bind(b)) == 0)
	wear("Scavenger", "Hardline", "SitRep")
	g._spawn_scavenger_pack(g.actor.position)
	assert(count.call("scavenger", func(): g._update_scavenger_packs(0.01)) >= 1)
	g.streak_ready.uav = false
	g.current_killstreak = 1
	assert(count.call("hardline", kill.bind(b)) == 1)
	# A claymore of a bot: shot, blown up, and stepped on
	var way := open_side()
	stand(b, way * 4.0)
	g.gear.plant(b, g.actor.position)
	assert(g.gear.mines.size() == 1)
	var mine: Dictionary = g.gear.mines.values()[0]
	stand(b, Vector3(20, 0, 0))
	await physics_frame
	await physics_frame
	g.cam.global_position = g.actor.position + way * 1.2 + Vector3.UP * 1.5
	g.cam.look_at(mine.node.position)
	await shot("claymore")
	assert(count.call("sitrep", func(): g._trace_bullet(g.cam.global_position, (mine.node.position + Vector3.UP * 0.2 - g.cam.global_position).normalized())) == 1)
	assert(g.gear.mines.is_empty())
	stand(b, way * 4.0)
	g.gear.plant(b, g.actor.position)
	assert(count.call("sitrep", func(): g.gear.blast(g.actor.position + way * 3.0, 5.0)) == 1 and g.gear.mines.is_empty())
	wear("Flak Jacket", "Toughness", "Blast Shield")
	g.player_hp = 100
	g.player_dead = false
	for bot in g.bots: stand(bot, Vector3(20, 0, 10 + bot.slot))
	stand(b, way * 2.4)
	g.gear.plant(b, g.actor.position)
	stand(b, Vector3(20, 0, 0))
	mine = g.gear.mines.values()[0]
	mine.age = 2.0
	assert(count.call("flak_jacket", func():
		for i in 50: g.gear.update(0.02)) == 1, "stepped on, %d health" % g.player_hp)
	assert(g.player_hp in range(1, 100) and g.gear.mines.is_empty())
	assert(count.call("toughness", kill.bind(b)) == 1)
	g.tally.clock += 2.0
	assert(count.call("toughness", kill.bind(b)) == 0)
	# Flash and stun of a bot
	for kind in ["flash", "concussion"]:
		g.player_hp = 100
		g.tally.clock += 5.0
		stand(b, Vector3(20, 0, 0))
		g._spawn_bot_grenade(g.actor.position + way + Vector3.UP, g.actor.position, b, kind)
		assert(g.grenades[-1].node.get_child_count() > 0 and g.perks._loose_frag().is_empty())
		g.grenades[-1].fuse = 0.0
		g.flash_blind_timer = 0.0
		g.concuss_timer = 0.0
		assert(count.call("blast_shield", func():
			g._update_grenades(0.01)
			assert((g.flash_blind_timer if kind == "flash" else g.concuss_timer) > 0.5 and g.player_hp == 100)
			for i in 110: g.tally.update(0.02)) == 1, kind)
	g.gear.daze_player("flash", g.actor.position + Vector3.UP, b.team)
	g.tally.died(b)
	assert(count.call("blast_shield", func():
		for i in 110: g.tally.update(0.02)) == 0, "dying does not count as surviving")
	assert(P.pro.size() == 15, str(P.pro.keys()))
	b.kit.merge({"lethal": "frag", "tactical": "concussion"}, true)
	for i in 60: assert(g.gear.pick(b) in ["frag", "concussion"])
	assert(not g.gear.guards(b), "no claymore in this class")
	b.kit.merge({"lethal": "claymore", "tactical": "flash"}, true)
	for i in 20: assert(g.gear.pick(b) == "flash")
	assert(not g.gear.guards(b))
	g.gear.clock += 30.0
	assert(g.gear.guards(b) and not g.gear.guards(b), "one claymore a life")
	print("PASS Pro perk challenges")

	# ---- Standard effects only, until the challenge is done
	for done in [false, true]:
		P.pro = {}
		if done:
			for key in P.PRO: P.pro[key] = P.PRO[key][0]
		wear("Scavenger", "Toughness", "Ninja")
		assert((g._slot_start_ammo(0) > int(g.slot_stats[0].start_ammo)) == done)
		assert(is_equal_approx(g.perks.flinch(), 0.25 if done else 0.5))
		assert((g.perks.step_gain(b)[0] > 0.0) == done)
		wear("Flak Jacket", "Stopping Power", "Tactical Mask")
		assert(g.perks.blast(100.0) == 35 and (g.perks.vehicle() > 1.0) == done and (g.perks.daze() < 0.2) == done)
		wear("Sleight of Hand", "Hardline", "Blast Shield")
		assert((g._swap_pace() < 1.0) == done and g._streak_req(7) == 6 and (g.perks.daze() < 0.6) == done and g.perks.blast(100.0) == 45)
		assert(g.perks.unpack(g.perks.pack()).size() == (6 if done else 3))
		wear("Marathon")
		for i in 2:
			g.sprint_stamina = g.SPRINT_MAX_TIME
			g.sprint_exhausted = false
		g.sprinting = true
		g.vm_loco = "idle"
		g.shot_timer = 0.0
		g.stance = 0
		g.equip_active_slot = ""
		g.concuss_timer = 0.0
		g.player_dead = false
		g.actor.position = Vector3(0, -1.5, -6)
		for i in 60:
			g.actor.position = Vector3(0, g.actor.position.y, 0)
			g.concuss_timer = 0.0
			g.player_hp = 100
			for bot in g.bots: bot.alive = false
			g.move_player(1.0 / 60.0, Vector3(0, 0, -1), true)
		assert((g.sprint_stamina == g.SPRINT_MAX_TIME) == done, "%f" % g.sprint_stamina)
		if not done: assert(g.sprint_stamina > g.SPRINT_MAX_TIME - 0.6, "Marathon lasts twice as long: %f" % g.sprint_stamina)
	print("PASS Standard and Pro effects")

	# ---- Cards
	clean()
	P.guns = {"an94": {"xp": 1499, "basic": 4}}
	P.pro = {"stopping_power": 249}
	wear("None", "Stopping Power")
	calm()
	g.tally.feed.waiting.clear()
	g.tally.feed.cards.clear()
	kill(b, true)
	assert(g.tally.feed.waiting.map(func(n): return n.kind) == ["level", "attachment", "camo", "pro"], str(g.tally.feed.waiting))
	g.killcam_active = false
	g.pause_open = false
	g.perspective(false)
	for i in 14: g.tally.feed._process(0.1)
	assert(g.tally.feed.cards.size() == 3 and g.tally.feed.cards.all(func(c): return c.picture != null))
	g._update_killstreaks(0.01)
	g.tally.feed.set_process(false)
	await shot("cards")
	for i in 120: g.tally.feed._process(0.1)
	assert(g.tally.feed.cards.is_empty() and g.tally.feed.waiting.is_empty())
	P.dirty = true
	await leave()
	assert(not P.dirty, "leaving the match saves")
	# The party modes count kills and headshots, with no medals and no perks of the player's own.
	clean()
	await start("gun", 3)
	b = g.bots[0]
	kill(b, true)
	var first: String = C.Party.LADDER[0]
	assert(P.done(first, "xp") == 125 and P.done(first, "basic") == 1 and P.pro.is_empty(), str(P.guns))
	await leave()
	print("PASS cards, saving on leaving and party modes")

func online():
	clean()
	P.guns = {"an94": {"basic": 100}, "r870": {}}
	wear("Flak Jacket", "Toughness", "SitRep")
	var seats := ["Local", "Friend", "Enemy", "Bot"]
	await start("tdm", 3, true, [WebSocketPeer.new(), [0, seats, "tdm", 0, 100, [1, 1, 2, 2], 3, [3], 2], "find_game"])
	var net = g.online
	assert(net and g.tally.counting)
	var weapons: Array = net.weapons
	var an94: int = weapons.find_custom(func(w): return w.key == "an94")
	var r870: int = weapons.find_custom(func(w): return w.key == "r870")
	var rows := range(4).map(func(i): return [[i * 300, -150, -600, 0, 0, 0, 0, an94, 155], 100, 0, 0, 0, 0, 0, true])
	var frame := func(events := []):
		for row in rows: row[1] = 100
		for e in events: # the server's rows already hold the damage
			if e[0] == 2: rows[e[2]][1] = e[3] if e[3] else 100
		net.apply_frame(["play", 500000, rows.duplicate(true), [0, 0, 0], [0, 0, 0], events, 0])
	frame.call()
	var xp := func(gun: String) -> int: return P.done(gun, "xp")
	# One bullet, then two, then two pellets of one shell
	frame.call([[2, 0, 2, 0, false, an94]])
	assert(xp.call("an94") == 125, str(P.guns))
	calm()
	frame.call([[2, 0, 2, 60, false, an94]])
	frame.call([[2, 0, 2, 0, true, an94]])
	assert(xp.call("an94") == 250 and P.done("an94", "basic") == 101, "%s %s %s" % [P.guns, g.tally.opened, g.medal_queue])
	calm()
	frame.call([[2, 0, 2, 60, false, r870], [2, 0, 2, 0, false, r870]])
	assert(xp.call("r870") == 125 and P.done("r870", "basic") == 1, "%s %s %s" % [P.guns, g.tally.opened, g.medal_queue])
	calm()
	frame.call([[2, 1, 2, 60, false, r870], [2, 0, 2, 0, false, r870]])
	assert(P.done("r870", "basic") == 1, "a friend helped")
	# An assist, and equipment
	calm()
	frame.call([[2, 0, 2, 60, false, r870], [2, 1, 2, 0, false, an94]])
	assert(xp.call("r870") == 250, str(P.guns))
	frame.call([[2, 0, 2, 0, false, -1]])
	assert(xp.call("r870") == 250 and xp.call("an94") == 250)
	# Surviving a grenade, and the launcher of an enemy
	frame.call([[2, 2, 0, 40, false, -1]])
	assert(P.pro_count("flak_jacket") == 1)
	g.tally.clock += 5.0
	var here: Vector3 = g.actor.position * 100
	frame.call([[5, 2, roundi(here.x), roundi(here.y), roundi(here.z), 0, 0, 0], [2, 2, 0, 40, false, an94]])
	g.tally.update(0.01)
	assert(P.pro_count("flak_jacket") == 2)
	g.tally.clock += 5.0
	frame.call([[2, 2, 0, 40, false, an94]])
	g.tally.update(0.01)
	assert(P.pro_count("flak_jacket") == 2, "a bullet is no explosion")
	assert(g.tally.hurt > 0.0)
	# Equipment of another player can be shot, once
	var kind: int = 3 + net.equipment.find_custom(func(d): return d.key == "claymore")
	net.event([8, 2, 7, kind, 300, -140, -600, 0, 0, 0])
	assert(net.props.size() == 1)
	var prop: Node3D = net.props.values()[0].node
	assert(g.gear.shot(prop.find_children("*", "StaticBody3D", true, false)[0]))
	net.event([8, 2, 7, kind, 300, -140, -600, 0, 0, 0])
	assert(net.props.is_empty() and P.pro_count("sitrep") == 1)
	net.event([8, 1, 8, kind, 300, -140, -600, 0, 0, 0])
	assert(net.props.values()[0].node.find_children("*", "StaticBody3D", true, false).is_empty(), "a friend's cannot")
	# Bot equipment told by the computer that moves the bots, and by nobody else
	net.event([8, 1, 3, Gear.PLANTED, 5, 200, -150, -600, 1570, 0])
	assert(g.gear.mines.is_empty())
	net.event([8, 2, 3, Gear.PLANTED, 5, 200, -150, -600, 1570, 0])
	assert(g.gear.mines.size() == 1 and not g.gear.hosting())
	g.gear._destroyed(5)
	net.event([8, 2, 3, Gear.PLANTED, 5, 200, -150, -600, 1570, 0])
	assert(g.gear.mines.is_empty() and P.pro_count("sitrep") == 2)
	net.event([8, 2, 3, Gear.PLANTED, 6, 200, -150, -600, 1570, 0])
	net.event([8, 2, 3, Gear.GONE, 6, 1, 0, 0, 0, 0])
	assert(g.gear.mines.is_empty())
	g.flash_blind_timer = 0.0
	net.event([8, 2, 3, Gear.DAZED, 7, roundi(here.x), roundi(here.y + 100), roundi(here.z), 0, 0])
	assert(g.flash_blind_timer > 1.0)
	# Our own, shot by an enemy
	var own := Node3D.new()
	g.add_child(own)
	g.active_equipment.append({"key": "trophy", "node": own, "online_id": 12})
	net.event([8, 1, 0, Gear.BROKEN, 12, 0, 0, 0, 0, 0])
	assert(g.active_equipment.size() == 1)
	net.event([8, 2, 0, Gear.BROKEN, 12, 0, 0, 0, 0, 0])
	assert(g.active_equipment.is_empty())
	for j in range(95, 100): net.event([8, 2, 3, j, 99999, -99999, 5, 5, 5, 5])
	await leave()
	# A private match with the same people saves nothing.
	clean()
	await start("tdm", 3, true, [WebSocketPeer.new(), [0, seats, "tdm", 0, 100, [1, 1, 2, 2], 3, [3], 2]])
	assert(g.online and not g.tally.counting)
	g.online.apply_frame(["play", 500000, rows.duplicate(true), [0, 0, 0], [0, 0, 0], [[2, 0, 2, 0, true, an94]], 0])
	assert(P.guns.is_empty())
	await leave()
	# The server: equipment of a bot goes on while the bot, or the player that moves it, is dead.
	var relay := Round.new({"ids": [5, 6], "mode": "ffa", "level": 0, "fill_bots": true}, {5: {"nickname": "A", "ws": WebSocketPeer.new()}, 6: {"nickname": "B", "ws": WebSocketPeer.new()}}, 0)
	relay.loaded[5] = true
	relay.loaded[6] = true
	relay.phase = "play"
	assert(relay.is_bot(2) and relay.driver == 0)
	var tell := func(id: int, message: Array) -> int:
		relay.events.clear()
		relay.receive(id, JSON.stringify(message), 1000)
		return relay.events.size()
	relay.rows[0][1] = 0
	relay.rows[2][1] = 0
	for code in [Gear.PLANTED, Gear.GONE, Gear.DAZED]:
		assert(tell.call(5, [8, 0, 2, code, 7, 100, -150, 100, 0, 0]) == 1 and relay.events[0].slice(0, 4) == [8, 0, 2, code])
	assert(tell.call(5, [8, 0, 1, Gear.PLANTED, 7, 100, -150, 100, 0, 0]) == 0, "not about a player")
	assert(tell.call(5, [8, 0, 2, 4, 7, 100, -150, 100, 0, 0]) == 0, "his own things stay with him")
	relay.rows[1][1] = 0
	assert(tell.call(6, [8, 0, 2, Gear.PLANTED, 7, 100, -150, 100, 0, 0]) == 0, "somebody else")
	relay.rows[1][1] = 100
	assert(tell.call(5, [14, 2, 1, relay.rows[1][6], 60, 0, 1]) == 1 and relay.events[0][5] == -1 and relay.rows[1][1] == 40)
	assert(tell.call(5, [14, 2, 1, relay.rows[1][6], 60, 0, 0]) == 0, "a dead bot does not shoot")
	print("PASS online")

func run():
	root.unfocusable = true
	P.path = "user://test_progress_%d.cfg" % OS.get_process_id()
	Career.path = "user://test_progress_stats_%d.cfg" % OS.get_process_id()
	P.open_all = false
	if "online" in OS.get_cmdline_user_args():
		await online()
	else:
		rules()
		saving()
		await menus()
		await offline()
	for file in [P.path, P.path + ".bak", P.path + ".new", Career.path]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS ALL PROGRESSION")
	quit()
