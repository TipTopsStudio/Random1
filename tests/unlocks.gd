extends SceneTree
# Weapons, perks and equipment behind player levels, and the one class a bot keeps for a match.
# godot --script tests/unlocks.gd
const C = preload("res://sunset/loadout.gd")
const P = preload("res://sunset/progress.gd")
const BotClass = preload("res://sunset/bot_class.gd")
const ORDER := {
	"ASSAULT RIFLE": ["m4a1", "g36c", "famas", "tavor", "f2000", "m27", "ak47", "scarh", "galil", "scarl", "commando", "acr", "m8a1", "honeybadger", "an94"],
	"SUBMACHINE GUN": ["mp5k", "mpl", "pm9", "pp90m1", "ump45", "p90", "vector", "pdw57", "peacekeeper", "msmc", "ak74u", "mp7"],
	"LIGHT MACHINE GUN": ["rpd", "rpk", "hk21", "aug", "mg36", "l86", "lsat"],
	"SNIPER RIFLE": ["l118a", "as50", "cheytac", "psg1", "barrett", "ballista", "msr", "dsr50"],
	"SHOTGUN": ["striker", "r870", "spas12", "ksg"],
	"HANDGUN": ["p99", "cz75", "m1911", "coltanaconda", "deagle"],
	"MACHINE PISTOL": ["beretta393", "fmg9"],
}

func _initialize(): run.call_deferred()

func shot(title: String):
	if DisplayServer.get_name() == "headless": return
	for i in 12: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/unlock_%s.png" % title)

func at_level(n: int, prestige := 0):
	P.player = {"xp": P.RANKS[n - 1], "prestige": prestige}

func run():
	root.unfocusable = true
	P.open_all = false
	P.path = "user://unlock_test.cfg"
	for end in ["", ".bak"]: if FileAccess.file_exists(P.path + end): DirAccess.remove_absolute(P.path + end)
	P.fetch()
	for cat in ORDER:
		var list := (C.PRIMARY_WEAPONS + C.SECONDARY_WEAPONS).filter(func(w): return w.cat == cat and w.key != "model1887").map(func(w): return w.key)
		list.sort_custom(func(a, b): return P.unlock_level(a) < P.unlock_level(b))
		assert(list == ORDER[cat], cat)
	for key in P.UNLOCKS: assert(P.UNLOCKS[key] in range(1, 81))
	at_level(1)
	var everything := C.PRIMARY_WEAPONS + C.SECONDARY_WEAPONS + C.LETHAL_EQUIPMENT + C.TACTICAL_EQUIPMENT + C.PERK1_LIST + C.PERK2_LIST + C.PERK3_LIST
	for def in everything: assert(P.UNLOCKS.has(def.key) and P.has_item(def.key) == (P.UNLOCKS[def.key] == 1), def.key)
	print("PASS order")

	# Cards for a level up, also over several levels at once.
	var news: Array = P.add_player_xp(P.RANKS[4])
	assert(news[0].title == "LEVEL UP" and P.player_level() == 5)
	var names := news.filter(func(n): return n.kind == "item").map(func(n): return n.name)
	assert(names == ["RPD", "Create a Class", "G36C", "Concussion", "MPL", "Semtex"], str(names))
	for n in news: assert(n.icon.is_empty() or ResourceLoader.exists(n.icon), n.icon)
	assert(P.next_opening() == 6)
	at_level(1, 1)
	assert(not P.has_item("an94") and P.next_opening() == 3, "a prestige locks it all")
	# A locked gun earns nothing, and goes on from where it was once it opens.
	assert(P.add_xp("an94", 5000).is_empty() and P.add_camo("an94", "basic", 50).is_empty() and P.done("an94", "xp") == 0 and P.done("an94", "basic") == 0)
	assert(not P.add_xp("m4a1", 1500).is_empty() and P.level("m4a1") == 2)
	var watch = preload("res://sunset/progress_play.gd").new(null)
	watch.counting = true
	watch.kill = {"gun": "an94", "open": false}
	assert(not watch.medal("headshot").contains("WEAPON"))
	watch.kill.gun = "m4a1"
	assert(watch.medal("headshot").contains("WEAPON"))
	at_level(77, 1)
	assert(not P.add_xp("an94", 1500).is_empty() and P.level("an94") == 2)
	at_level(1, 1)
	P.guns.clear()
	assert(P.add_player_xp(P.RANKS[2]).any(func(n): return n.name == "RPD"), "and it opens again")
	at_level(80)
	assert(everything.all(func(def): return P.has_item(def.key)))
	print("PASS level cards and prestige")

	# Saved classes with locked picks.
	C.custom_classes = C.DEFAULT_CLASSES.duplicate(true)
	C.custom_classes[0].merge({"primary_attachments": ["reflex"], "lethal": "C4", "perk2": "Ghost"}, true)
	at_level(1)
	C.select_class(0)
	assert([C.primary_weapon, C.secondary_weapon, C.lethal_equip, C.perk2_equip] == ["M4A1", "P99", "Frag", "Quickdraw"], "%s" % [[C.primary_weapon, C.secondary_weapon, C.lethal_equip, C.perk2_equip]])
	assert(C.primary_attachments.is_empty())
	at_level(4)
	C.settle_classes()
	C.select_class(0)
	C.perk3_equip = "None"
	C.save_active_class()
	var saved: Dictionary = C.custom_classes[0]
	assert(saved.primary == "G36C" and saved.primary_attachments.is_empty() and saved.lethal == "Frag" and saved.perk2 == "Quickdraw" and saved.perk3 == "None", str(saved))
	# New unlocks never touch a class.
	var kept := C.custom_classes.duplicate(true)
	for level in range(5, 81):
		at_level(level)
		for i in C.custom_classes.size(): assert(C.open_class(i) == kept[i], "class %d changed at level %d" % [i, level])
		C.settle_classes()
		C.select_class(0)
		assert(C.custom_classes == kept and C.primary_weapon == "G36C" and C.lethal_equip == "Frag")
	at_level(30)
	C.primary_weapon = "FAMAS"
	C.save_active_class()
	assert(C.custom_classes[0].primary == "FAMAS" and C.custom_classes[0].secondary == "P99")
	at_level(77)
	C.select_class(1)
	assert(C.primary_weapon == kept[1].primary)
	C.custom_classes[1].primary = "Honey Badger"
	# Attachments a weapon has to earn again wait in the saved class.
	C.custom_classes[1].primary_attachments = ["reflex"]
	P.guns = {}
	C.select_class(1)
	assert(C.primary_attachments.is_empty())
	C.lethal_equip = "Frag"
	C.save_active_class()
	assert(C.custom_classes[1].primary_attachments == ["reflex"] and C.custom_classes[1].lethal == "Frag")
	print("PASS saved classes")

	at_level(12)
	C.select_class(0)
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	for i in 5: await process_frame
	menu._show_screen(menu.Screen.CLASS_SELECT)
	menu._refresh_class_cards()
	for slot in ["primary", "secondary", "lethal", "tactical", "perk1", "perk2", "perk3"]:
		menu._open_weapon_select(slot)
		await process_frame
		var cards: Array = menu.weapon_grid.get_children()
		var locks: Array = cards.filter(func(c): return c.has_node("Lock"))
		assert(not locks.is_empty() and locks.size() < cards.size(), slot)
		if slot == "primary": assert(cards.size() == 15 and locks.size() == 12, "three rifles at level 12")
		await shot(slot)
		var held: Array = [C.primary_weapon, C.secondary_weapon, C.lethal_equip, C.tactical_equip, C.perk1_equip, C.perk2_equip, C.perk3_equip]
		for card in locks: card.pressed.emit()
		assert(held == [C.primary_weapon, C.secondary_weapon, C.lethal_equip, C.tactical_equip, C.perk1_equip, C.perk2_equip, C.perk3_equip], slot)
	menu._open_weapon_select("primary")
	menu.weapon_grid.get_child(1).pressed.emit()
	assert(C.primary_weapon == "G36C")
	menu.queue_free()
	for i in 3: await process_frame
	var picker = load("res://sunset/class_picker.gd").new()
	root.add_child(picker)
	picker.open(true)
	picker._preview(1)
	await shot("picker")
	picker.queue_free()
	print("PASS menus")

	# The same number gives the same class; different ones differ.
	var kinds := {}
	for n in 400:
		var kit := BotClass.make(hash([77, n]))
		assert(str(kit) == str(BotClass.make(hash([77, n]))))
		assert(kit.perks.size() == 3 and kit.primary.parts.size() <= 2 and kit.secondary.parts.size() <= 1)
		for slot in ["primary", "secondary"]:
			var arm: Dictionary = kit[slot]
			assert(BotClass.Play.unpack(arm.key, arm.code).fitted == C.Attachments.clean(arm.key, arm.parts) and int(arm.stats.clip_size) > 0, arm.key)
			kinds[arm.key] = true
	assert(kinds.size() == 57, str(kinds.size()))
	C.game_mode = "tdm"
	C.bot_count = 11
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 30: await physics_frame
	g.prematch_class_picked = true
	g.prematch_active = false
	g.picker.hide()
	g.score_limit = 9999
	if g.bot_vm: g.bot_vm.set_field(g.mode_ent_id, "score_limit", 9999)
	var first: Array = g.bots.map(func(b): return str(b.kit))
	var held := {}
	var begun: float = g.record_time
	while g.record_time - begun < 45.0:
		await physics_frame
		g.player_hp = 100
		g.actor.position = Vector3(40, 30, 40)
		g.actor.velocity = Vector3.ZERO
		for b in g.bots:
			if b.alive: held.get_or_add(b.slot, {})[b.weapon] = true
	for b in g.bots:
		assert(str(b.kit) == first[b.slot], "the class stays")
		for key in held[b.slot]: assert(key in [b.kit.primary.key, b.kit.secondary.key], key)
	var deaths: int = g.bots.reduce(func(n, b): return n + b.deaths, 0)
	print("deaths ", deaths, ", bots that drew the second weapon ", held.values().filter(func(h): return h.size() > 1).size(), ", different primaries ", g.bots.map(func(b): return b.kit.primary.key))
	assert(deaths > 8 and held.values().any(func(h): return h.size() > 1))
	if DisplayServer.get_name() != "headless":
		var eye := Camera3D.new()
		g.add_child(eye)
		eye.fov = 40
		g.set_physics_process(false)
		g.set_process(false)
		for m in g.bots.filter(func(b): return b.alive and b.kit.primary.camo > 0).slice(0, 2):
			eye.make_current()
			var ahead: Vector3 = -m.body.global_basis.z
			eye.look_at_from_position(m.body.position + ahead * 1.7 + ahead.cross(Vector3.UP) * 1.2 + Vector3.UP * 1.5, m.body.position + Vector3.UP * 1.1)
			print(m.weapon, " ", m.kit.primary.parts, " ", C.camo_at(m.kit.primary.camo))
			await shot("bot_%d" % m.slot)
	print("PASS bots keep their class")
	print("PASS ALL UNLOCKS")
	quit()
