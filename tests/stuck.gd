extends SceneTree
# STUCK! on the screen, and the arcs that show where a hit came from.
const C = preload("res://sunset/loadout.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const Gear = preload("res://sunset/bot_gear.gd")
var g

class Spy extends Net:
	var sent := []
	func send(row: Array): sent.append(row)

func _initialize(): run.call_deferred()

func shot(called: String):
	if DisplayServer.get_name() == "headless": return
	for i in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/stuck_%s.png" % called)

func hud(seconds: float):
	for i in roundi(seconds * 60): g._update_hud(1.0 / 60)

func run():
	root.unfocusable = true
	C.game_mode = "ffa"
	C.bot_count = 3
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 60: await physics_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.prematch_active = false
	var me: Vector3 = g.actor.position
	for bot in g.bots: bot.body.position = me + Vector3(0, -40, 0)
	for i in 3: await physics_frame
	hud(0.1)
	assert(not g.stuck_label.visible)
	# Hits from the four sides: the arc turns to the shooter.
	for side in [[Vector3.FORWARD, 0.0], [Vector3.RIGHT, PI / 2], [Vector3.BACK, PI], [Vector3.LEFT, -PI / 2]]:
		for arc in g.damage_arrows: arc.timer = 0.0
		g._trigger_damage_indicator(me + g.actor.global_basis * side[0] * 12.0)
		hud(0.5)
		var arc = g.damage_arrows.filter(func(a): return a.timer > 0)
		assert(arc.size() == 1 and absf(angle_difference(arc[0].pivot.rotation, side[1])) < 0.01, str(side))
		assert(arc[0].tex.modulate.a == 1.0 and arc[0].tex.size.x > 200)
		if side[1] == PI / 2: await shot("arc")
	hud(2.0)
	assert(g.damage_arrows.all(func(a): return not a.tex.visible))
	# A bot's crossbow
	var bot = g.bots[0]
	var from: Vector3 = me + Vector3.UP * 1.0 - g.cam.global_basis.z * 4.0
	bot.body.position = from - Vector3.UP
	for i in 2: await physics_frame
	var fire := func():
		g._spawn_special_projectile("crossbow", bot, from, (me + Vector3.UP * 0.9 - from).normalized())
		for i in 30:
			if not g.projectiles.is_empty(): g._update_projectiles(1.0 / 60)
	fire.call()
	assert(g.embedded_bolts.size() == 1 and g.embedded_bolts[0].on_player and g.stuck_timer > 0)
	g._trigger_damage_indicator(from)
	hud(0.4)
	assert(g.stuck_label.visible)
	await shot("text")
	hud(1.6)
	assert(not g.stuck_label.visible)
	# Not from a teammate
	bot.team = 1
	C.game_mode = "tdm"
	g.game_mode = "tdm"
	g.gear.stuck(null, bot, true)
	assert(g.stuck_timer == 0)
	bot.team = 2
	g.gear.stuck(null, bot, true)
	assert(g.stuck_timer > 0)
	g.player_dead = true
	hud(0.05)
	assert(not g.stuck_label.visible, "gone with the life")
	g._show_stuck()
	assert(g.stuck_timer == 0)
	g.player_dead = false
	print("PASS offline")
	# Online. Seat 0 is here, 1 another player, 2 a bot that seat 0 or 1 moves.
	g.game_mode = "ffa"
	Net.pending = [WebSocketPeer.new(), [0, ["Me", "Other", "Bot"], "ffa", 0, 30]]
	var net = Spy.new(g)
	g.online = net
	net.ai = [2]
	var other = net.peer(1)
	var robot = net.peer(2)
	other.alive = true
	robot.alive = true
	for life in net.lives.size(): net.lives[life] = 0
	var relay := Round.new({"ids": [5, 6, -1], "mode": "ffa", "level": 0}, {5: {"nickname": "Me", "ws": WebSocketPeer.new()}, 6: {"nickname": "Other", "ws": WebSocketPeer.new()}, -1: {"nickname": "Bot", "ws": WebSocketPeer.new()}}, 0)
	for id in [5, 6]: relay.loaded[id] = true
	relay.phase = "play"
	# [from, victim, thrower, who moves the bots, shown]
	for row in [[6, 0, 1, 1, true], [6, 0, 2, 1, true], [6, 0, 2, 0, false], [6, 2, 1, 1, false], [6, 0, 0, 1, false]]:
		relay.driver = row[3]
		net.driver = row[3]
		relay.events.clear()
		g.stuck_timer = 0.0
		relay.receive(row[0], JSON.stringify([8, relay.rows[1][6], row[1], Gear.STUCK, row[2], 0, 0, 0, 0, 0]), 0)
		assert(relay.events.size() == 1, "refused " + str(row))
		net.event(JSON.parse_string(JSON.stringify(relay.events[0])))
		assert((g.stuck_timer > 0) == row[4], str(row))
	# The bolt of a bot whose mover is dead still counts, his own does not.
	relay.driver = 1
	relay.rows[1][1] = 0
	for row in [[2, 1], [1, 0]]:
		relay.events.clear()
		relay.receive(6, JSON.stringify([8, relay.rows[1][6], 0, Gear.STUCK, row[0], 0, 0, 0, 0, 0]), 0)
		assert(relay.events.size() == row[1])
	# What is sent from here: our semtex or a bot's bolt on the other player, nothing about bots.
	for row in [[other, null, [8, 0, 1, Gear.STUCK, 0]], [other, robot, [8, 0, 1, Gear.STUCK, 2]], [robot, null, []]]:
		net.sent.clear()
		g.gear.stuck(row[0], row[1])
		assert(net.sent.size() == int(not row[2].is_empty()) and (row[2].is_empty() or (net.sent[0].slice(0, 5) == row[2] and net.sent[0].size() == 10)), str(net.sent))
	print("PASS online")
	print("PASS STUCK")
	quit()
