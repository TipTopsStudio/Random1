extends SceneTree
# Infected offline: the wait, the first one, how it spreads, both classes, both endings.
const C = preload("res://sunset/loadout.gd")
var g
var seen := DisplayServer.get_name() != "headless"
func _initialize(): run.call_deferred()

func shot(called: String):
	if not seen: return
	for i in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/infected_%s.png" % called)

func start():
	if g:
		g.free()
		await process_frame
	C.game_mode = "infected"
	C.infected_bots = 17
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 12: await physics_frame

func seconds(n: float):
	var till: float = g.match_time_left - n
	while g.match_time_left > till and g.match_winner.is_empty(): await physics_frame

func run():
	for c in g_classes():
		assert(c.perks[0] == "scavenger" and c.perks.size() == 3)
		assert(c.primary in C.PRIMARY_WEAPONS.map(func(w): return w.key) and c.secondary in C.SECONDARY_WEAPONS.map(func(w): return w.key), c.primary)
		assert(C.Attachments.clean(c.primary, c.parts, 2, false).size() == 2, c.primary)
		assert(C.Attachments.clean(c.secondary, c.parts2, 1, false).size() == 1, c.secondary)
		assert(c.perks[1] in C.PERK2_LIST.map(func(p): return p.key) and c.perks[2] in C.PERK3_LIST.map(func(p): return p.key))
		assert(C.get_lethal_def(c.lethal).key == c.lethal and C.get_tactical_def(c.tactical).key == c.tactical)
	print("PASS fifteen classes")
	await start()
	var I = g.infection
	assert(g.bots.size() == 17 and g.bots.all(func(b): return b.team == 1 and b.kit == I.kit(null)), "one class for all")
	var names: Array = g.bots.map(func(b): return b.bot_name)
	for n in names: assert(names.count(n) == 1, n)
	assert(g.slot_defs[0].key == I.outfit(null).primary and g.attach.fitted(0).size() == 2 and C.has_perk("scavenger") and g.ammo > 0)
	var places: Array = ([g.actor] + g.bots.map(func(b): return b.body)).map(func(n): return n.position)
	for i in 18:
		for j in i: assert(places[i].distance_to(places[j]) > 0.8, "two in one place")
	assert(absf(I.left - 15.0) < 1.5, str(I.left))
	await seconds(2.0)
	await shot("wait")
	assert(g.allies_score == 18 and g.axis_score == 0)
	assert(not I.started and I.count(true) == 0 and g.player_kills == 0 and g.bots.all(func(b): return b.alive))
	# The first one, not this player
	I.left = 0.05
	seed(4)
	await seconds(0.3)
	assert(I.started and I.count(true) == 1)
	if I.is_ill(null):
		print("the player is first")
		await start()
		I = g.infection
		I.started = true
		I.turn(g.bots[3], true)
	var first = g.bots.filter(func(b): return I.is_ill(b))[0]
	# It keeps the guns, also through a death, and has only the knife from the first kill on.
	assert(first.team == 2 and I.armed.has(first.slot) and first.weapon == I.CLASSES[absi(g.kit_seed) % 15].primary and first.ammo > 0 and not g._knife_only(first))
	var victim = g.bots.filter(func(b): return not I.is_ill(b) and b.alive)[0]
	g._damage_bot(victim, 500, false, first)
	assert(I.has_knife(first) and I.armed.is_empty() and I.has_knife(victim) and g._knife_only(first))
	I.ill.erase(victim.slot)
	victim.hp = 100
	victim.alive = true
	I.arm(victim)
	I.regroup()
	assert(first.team == 2 and first.weapon == "coltanaconda" and first.ammo == 0 and g.perks.has(first, "marathon") and g.perks.has(first, "lightweight"))
	assert(g.allies_score == 17 and g.axis_score == 1)
	await shot("first")
	# The player dies and comes back ill.
	g.player_hp = 0
	g._start_player_death(first, "MELEE", false)
	assert(I.is_ill(null) and I.to_equip and first.team == 1)
	g._end_killcam_and_respawn()
	assert(g.slot_defs[0].key == "coltanaconda" and g.attach.fitted(0) == ["tactical"] and g.ammo == 0 and g.reserve == 0)
	assert(C.has_perk("marathon") and C.has_perk("lightweight") and C.has_perk("scavenger") and g.lethal_ammo == 0 and g.tactical_ammo == 0)
	g._start_weapon_switch()
	g._start_equip_use("lethal")
	assert(not g.swapping and g.equip_active_slot.is_empty())
	await seconds(1.2)
	await shot("ill")
	# This player as the first one: guns until a kill.
	I.ill.erase(-1)
	I.turn(null, true)
	I.load_out()
	g._equip_queued_class()
	assert(I.is_ill(null) and not I.has_knife(null) and g.slot_defs[0].key == I.CLASSES[absi(g.kit_seed) % 15].primary)
	var one = g.bots.filter(func(b): return not I.is_ill(b) and b.alive)[0]
	g._damage_bot(one, 500, false, null, Vector3.ZERO, 3.0, Vector3.ZERO, true)
	assert(I.has_knife(null))
	I.tick(0.0)
	assert(g.slot_defs[0].key == "coltanaconda" and g.ammo == 0 and not I.to_knife)
	g.player_score = 0
	# An infected player's knife spreads it.
	var prey = g.bots.filter(func(b): return not I.is_ill(b) and b.alive)[0]
	var before: int = I.count(true)
	g._damage_bot(prey, 100, false, null, Vector3.ZERO, 3.0, Vector3.ZERO, true)
	assert(I.is_ill(prey) and prey.team == 1 and I.count(true) >= before + 1 and g.player_score == 100)
	g.board.show()
	await shot("board")
	g.board.hide()
	print("PASS first infected, classes, player turns")
	# Left alone the bots go on.
	var most := 0
	var took: float = g.match_time_left
	while I.count(false) > 0 and took - g.match_time_left < 60.0: await physics_frame
	for b in g.bots:
		assert(b.weapon in ([I.ILL.primary] if I.is_ill(b) else [I.outfit(b).primary, I.outfit(b).secondary]), b.weapon)
		if b.alive: assert(not I.is_ill(b) or b.ammo == 0)
	print("after ", snappedf(took - g.match_time_left, 1), " s ", I.count(true), " infected, kills by survivors ", g.bots.reduce(func(n, b): return n + (0 if I.is_ill(b) else b.kills), 0), " deaths ", g.bots.reduce(func(n, b): return n + b.deaths, 0), " fps ", Engine.get_frames_per_second(), " tick ms ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, 0.01))
	assert(I.count(true) >= 4, "it does not spread")
	await shot("later")
	# Nobody left
	for b in g.bots: I.ill[b.slot] = true
	I.regroup()
	assert(I.result() == "allies")
	I.ill.erase(g.bots[0].slot); I.regroup()
	assert(I.result() == "" and g.bots[0].team == 2)
	g.match_time_left = 0.0
	assert(I.result() == "axis")
	I.ill.clear()
	assert(I.result() == "allies")
	# The clock runs out with a survivor left: the real end of the match.
	await start()
	I = g.infection
	I.started = true
	I.turn(g.bots[2])
	await seconds(3.0)
	g.match_time_left = 0.2
	for i in 600:
		await physics_frame
		if g.match_winner != "": break
	assert(g.match_winner == ("axis" if I.is_ill(null) else "allies"), g.match_winner)
	for i in 240: await physics_frame
	await shot("end")
	print("PASS endings")
	server()
	print("PASS ALL INFECTED")
	quit()

# The same rules on the server.
func server():
	var ids := []
	var peers := {}
	for i in 3:
		ids.append(i + 1)
		peers[i + 1] = {"nickname": "P%d" % i, "ws": WebSocketPeer.new()}
	for ending in ["spread", "time", "left"]:
		var r = load("res://sunset/online_round.gd").new({"ids": ids, "mode": "infected", "level": 0, "bots": true, "fill_bots": true}, peers, 0)
		assert(r.ids.size() == 18 and r.names.size() == 18 and r.teams_list.all(func(t): return t == 1), str(r.ids.size()))
		for row in r.rows: assert(row.size() == 9 and row[8] == 0)
		r.phase = "play"
		r.until = 300000
		r.infection(0)
		assert(r.scores == [15, 18, 0])
		r.infection(14000)
		assert(r.scores == [1, 18, 0])
		r.infection(15001)
		assert(r.scores == [0, 17, 1] and r.teams_list.count(2) == 1 and r.match_ms == 600000)
		var first: int = r.teams_list.find(2)
		assert(r.rows[first][8] == 2)
		if ending == "left":
			var prey := (first + 1) % 18
			r.hit(first, prey, 200, false, 16000, 3)
			assert(r.rows[first][8] == 1 and r.rows[prey][8] == 1)
			r.teams_list[prey] = 1
			r.rows[prey][8] = 0
		if ending == "spread":
			for i in 18:
				if i != first: r.infect(i)
			r.infection(20000)
			assert(r.phase == "end" and r.winner == 2)
		elif ending == "time":
			r.finish(300001)
			assert(r.phase == "end" and r.winner == 1)
		else:
			r.rows[first][7] = false
			r.infection(20000)
			assert(r.scores == [15, 17, 0])
			r.infection(35001)
			assert(r.scores == [0, 16, 1] and r.phase == "play")
	print("PASS server rules")

func g_classes() -> Array:
	var list: Array = load("res://sunset/infected.gd").CLASSES
	assert(list.size() == 15)
	return list
