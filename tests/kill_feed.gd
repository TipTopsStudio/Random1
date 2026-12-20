extends SceneTree
# The kill feed, and kills of killstreaks, which count for no weapon and no other killstreak.
const C = preload("res://sunset/loadout.gd")
const P = C.Progress
const Party = C.Party
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
var g
func _initialize(): run.call_deferred()

class Spy extends Net:
	var sent := []
	func send(row: Array): sent.append(row)

func shot(called: String):
	if DisplayServer.get_name() == "headless": return
	for i in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/feed_%s.png" % called)

func words(row) -> Array:
	return row.panel.find_children("*", "Label", true, false).map(func(l): return l.text)

func alive():
	for b in g.bots:
		b.alive = true
		b.hp = 100

func run():
	root.unfocusable = true
	P.path = "user://test_feed_%d.cfg" % OS.get_process_id()
	P.fetch()
	C.game_mode = "ffa"
	C.bot_count = 8
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 60: await physics_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.prematch_active = false
	g.score_limit = 500
	g.tally.counting = true
	var feed = g.killfeed
	var gun: String = g.slot_defs[0].key
	# Every weapon has an icon.
	for list in [C.PRIMARY_WEAPONS, C.SECONDARY_WEAPONS, C.LETHAL_EQUIPMENT, C.TACTICAL_EQUIPMENT]:
		for def in list: assert(feed.icons.has(def.key) or def.key == "none", def.key)
	for key in Party.CAUSES: assert(feed.icons.has(key), key)
	# Two kills with the gun, then a whole team with each killstreak.
	var feet: Vector3 = g.actor.position
	alive()
	for i in 2: g._damage_bot(g.bots[i], 100, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
	assert(g.current_killstreak == 2 and g.gun_killstreak == 2 and g.multikill_count == 2 and not g.streak_ready.uav)
	assert(feed.rows[-1].cause == gun and words(feed.rows[-1]).size() == 2)
	var xp: int = P.done(gun, "xp")
	var basic: Dictionary = P.guns.get(gun, {}).duplicate()
	for blow in [["LIGHTNING STRIKE", "lightning"], ["SWARM", "swarm"], ["", "moab"]]:
		alive()
		for b in g.bots: b.body.position = feet + Vector3(0, 0, -3)
		if blow[1] == "moab": g._detonate_moab()
		else: g._detonate_streak_explosion(feet + Vector3(0, 1, -3), 500.0, 400.0, 9.0, blow[0])
		assert(g.bots.all(func(b): return not b.alive) and feed.rows.size() == 5 and feed.rows.all(func(r): return r.cause == blow[1]), blow[1])
		assert(g.current_killstreak == 2 and g.gun_killstreak == 2 and not g.streak_ready.values().any(func(r): return r), "a streak fed a streak")
	assert(P.done(gun, "xp") == xp and P.guns[gun] == basic and g.player_kills == 26)
	if g.solo_career: assert(g.solo_career.guns.get(gun, {}).get("kills", 0) == 2, str(g.solo_career.guns))
	# A car that a killstreak blew up, and one that bullets did.
	for row in [["swarm", 2], ["", 3]]:
		alive()
		for b in g.bots.slice(1): b.alive = false
		var car: int = g.cars_list.find_custom(func(c): return not c.exploded)
		if car < 0: break
		g.bots[0].body.position = g.cars_list[car].center + Vector3(1.5, -0.5, 0)
		g._damage_car(car, 10.0, row[0])
		g._explode_car(car)
		assert(not g.bots[0].alive and g.current_killstreak == row[1], str(row, g.current_killstreak))
	# The next gun kill starts a new count of rapid kills. It is the one that brings the UAV or goes past it.
	g.current_killstreak = 2
	g.streak_ready.uav = false
	alive()
	g._damage_bot(g.bots[0], 100, true, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
	assert(g.current_killstreak == 3 and g.streak_ready.uav)
	# Damage of a killstreak that ends in an assist helps no streak either.
	C.perk2_equip = "Hardline"
	for tool in ["swarm", gun]:
		var b = g.bots[1]
		b.alive = true
		b.hp = 100
		g.perks.assists = 0
		g._damage_bot(b, 20, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, tool == gun, "" if tool == gun else tool)
		g._damage_bot(b, 100, false, g.bots[2])
		assert(g.perks.assists == (int(g.perks.pro("hardline")) if tool == gun else 0))
	print("PASS streak kills")
	# How it looks
	while not feed.rows.is_empty(): feed._drop(0)
	alive()
	g.game_mode = "tdm"
	g.bots[2].team = 1
	for i in 2: g.bots[i].team = 2
	g._damage_bot(g.bots[0], 200, true, g.bots[2])
	g._damage_bot(g.bots[1], 200, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, true)
	g._damage_bot(g.bots[2], 200, false, g.bots[0], Vector3.ZERO, 4.0, Vector3.ZERO, false, "claymore")
	g.bots[0].alive = true
	g.bots[0].hp = 1
	g._damage_bot(g.bots[0], 200, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, false, "lightning")
	g.killfeed.kill(g._feed_name(g.bots[1]), g._feed_name(null, true), "melee")
	feed.update(0.4)
	await shot("game")
	for i in 70: feed.update(0.1)
	assert(feed.rows.is_empty())
	assert(g._cause_of("Claymore") == "claymore" and g._cause_of("FALL DAMAGE") == "fall" and g._cause_of("AN-94") == "an94" and g._cause_of("BOUNCING BETTY") == "betty")
	print("PASS feed")
	# Online the cause travels with the hit, through the server, to everybody.
	Net.pending = [WebSocketPeer.new(), [0, ["Me", "Other", "Third"], "ffa", 0, 30]]
	var net = Spy.new(g)
	g.online = net
	g.game_mode = "ffa"
	for i in net.lives.size(): net.lives[i] = 0
	g.current_killstreak = 2
	g.gun_killstreak = 2
	var slot: int = net.peers.find(1)
	for cause in Party.CAUSES + ["rpg7"]:
		var relay := Round.new({"ids": [5, 6, 7], "mode": "ffa", "level": 0}, {5: {"nickname": "Me", "ws": WebSocketPeer.new()}, 6: {"nickname": "Other", "ws": WebSocketPeer.new()}, 7: {"nickname": "Third", "ws": WebSocketPeer.new()}}, 0)
		relay.loaded[5] = true
		relay.phase = "play"
		net.sent.clear()
		g._damage_bot(g.bots[slot], 200, false, null, Vector3.ZERO, 4.0, Vector3.ZERO, false, cause)
		relay.receive(5, JSON.stringify(net.sent[0]), 0)
		assert(relay.events.size() == 1, cause)
		net.latest = relay.rows.duplicate(true)
		var before: int = g.current_killstreak
		net.event(JSON.parse_string(JSON.stringify(relay.events[0])))
		assert(feed.rows[-1].cause == cause, "%s became %s" % [cause, feed.rows[-1].cause])
		assert(g.current_killstreak == before + int(cause not in Party.STREAKS) and g.gun_killstreak == 2, cause)
		assert(relay.rows[0][2] == 1)
	for file in [P.path, P.path + ".bak"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS online")
	print("PASS KILL FEED")
	quit()
