extends SceneTree
# One game's killstreaks go through the server rules into a second player's event list and look the same there.
# Both sides are played by one scene: first it is the owner, then the same messages come back as somebody else's.
const C = preload("res://sunset/loadout.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const S = preload("res://sunset/streak_play.gd")
var g
var net
var relay
var sent := []
var seen := DisplayServer.get_name() != "headless"

class Wire extends "res://sunset/online_play.gd":
	var out := []
	func send(payload: Array):
		out.append(payload)

func _initialize(): run.call_deferred()

func shot(called: String):
	if not seen: return
	for i in 3: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/streak_%s.png" % called)

# What the owner sent, as the server passes it on from seat 1.
func back() -> Array:
	var list := []
	for m in net.out:
		relay.events.clear()
		var copy: Array = m.duplicate()
		copy[1] = relay.rows[1][6]
		if copy[0] == 2: continue
		relay.receive(6, JSON.stringify(copy), 0)
		assert(relay.events.size() == 1, str(m))
		list.append(JSON.parse_string(JSON.stringify(relay.events[0])))
	net.out.clear()
	return list

func fly(seconds: float, until := Callable()):
	for i in int(seconds * 120):
		g.streaks.update(1.0 / 120)
		if i % 30 == 0: await physics_frame
		if until.is_valid() and until.call(): return

func run():
	C.game_mode = "tdm"
	C.bot_count = 5
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 8: await physics_frame
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(), [0, ["Me", "Other", "C", "D", "E", "F"], "tdm", 0, 100]]
	net = Wire.new(g)
	net.phase = "play"
	g.online = net
	g.prematch_active = false
	for b in g.bots:
		b.team = 2 if b.slot % 2 == 0 else 1
		b.bot_name = net.names[net.peers[b.slot]]
		b.alive = true
	relay = Round.new({"ids": [5, 6], "mode": "tdm", "level": 0}, {5: {"nickname": "Me", "ws": WebSocketPeer.new()}, 6: {"nickname": "Other", "ws": WebSocketPeer.new()}}, 0)
	relay.loaded[5] = true
	relay.loaded[6] = true
	relay.phase = "play"
	relay.rows[1][1] = 0 # dead: the streak still goes on

	# Lightning: the same bombs in the same places
	var falls := [[], []]
	var at := [g.streaks.ground(0.0, -10.0), g.streaks.ground(12.0, -8.0), g.streaks.ground(-12.0, -8.0)]
	g.streaks.lightning(at, 4711)
	for side in 2:
		var known := {}
		for i in 900:
			g.streaks.update(1.0 / 120)
			for b in g.streaks.bombs:
				if not known.has(b.node):
					known[b.node] = true
					falls[side].append(b.node.global_position.snappedf(0.05))
			if side == 1 and i == 150: await shot("lightning")
			if g.streaks.jets.is_empty() and g.streaks.bombs.is_empty(): break
		if side == 0:
			var mail := back()
			assert(mail[0][3] == S.LIGHTNING and mail.filter(func(m): return m[3] == S.BLAST).size() == 9, str(mail.size()))
			net.event(mail[0])
			assert(g.score_popup_label.text == "ENEMY LIGHTNING STRIKE INBOUND" and g.streaks.jets.size() == 3)
			net.out.clear()
			sent = mail
	assert(falls[0].size() == 9 and net.out.is_empty(), "somebody else's strike must not do damage")
	for i in 9: assert(falls[0][i].distance_to(falls[1][i]) < 0.15, "%s %s" % [falls[0][i], falls[1][i]])
	for m in sent.slice(1): net.event(m)
	print("PASS lightning strike: nine bombs in the same places")

	# Swarm: the same drones, the same dive, also for somebody who comes in later
	g.streaks.swarm(99)
	await fly(1.0)
	var mine: Array = g.streaks.swarms[-1].drones.map(func(d): return [d.number, d.node.global_position])
	var tell := back().filter(func(m): return m[0] == 8)
	g.streaks._clear_swarm(-1)
	net.event(tell[0])
	assert(g.streaks.swarms.has(0), str(tell))
	await fly(1.0)
	var theirs: Array = g.streaks.swarms[0].drones.map(func(d): return [d.number, d.node.global_position])
	assert(mine.size() == 18 and theirs.size() == 18)
	for i in 18: assert(mine[i][0] == theirs[i][0] and mine[i][1].distance_to(theirs[i][1]) < 0.3)
	assert(net.out.is_empty() and g.score_popup_label.text == "ENEMY SWARM INBOUND")
	if seen:
		g.cam.global_position = Vector3(0, 3, 0)
		g.cam.look_at(Vector3(20, 20, 10))
		await shot("swarm")
	net.event([8, 1, 3, S.DIVE, 0, 0, 0, 0, 0, 0]) # at this player
	var diver: Dictionary = g.streaks.swarms[0].drones.filter(func(d): return d.number == 3)[0]
	assert(diver.prey == -1 and g.streaks.swarms[0].drones.size() == 19)
	await fly(0.4)
	assert(diver.node.global_position.distance_to(g.actor.position) < 40.0)
	net.event([8, 1, 3, S.BLAST, 100, 100, 100, 1, 0, 0])
	assert(g.streaks.swarms[0].drones.size() == 18)
	g.streaks.forget(0)
	await fly(6.0, func(): return g.streaks.swarms.is_empty())
	assert(g.streaks.swarms.is_empty())
	print("PASS swarm: eighteen drones in the same places, dive, blast, end")

	# The owner's hunt names its prey
	g.streaks.swarm(5)
	net.out.clear()
	await fly(5.0, func(): return net.out.any(func(m): return m[0] == 8 and m[3] == S.BLAST))
	assert(net.out.any(func(m): return m[0] == 8 and m[3] == S.DIVE))
	g.streaks._clear_swarm(-1)
	net.out.clear()

	# M.O.A.B.
	g._launch_moab()
	var start := back()
	assert(start[0][3] == S.MOAB and start[0][4] == 1000)
	g.moab_countdown = 0.0
	net.event(start[0])
	await fly(4.0)
	assert(g.moab_hud_box.visible and g.moab_hud_num.text == "6.0" and g.score_popup_label.text == "ENEMY M.O.A.B. INBOUND", g.moab_hud_num.text)
	var sun: Color = g.get_node("Sun").light_color
	net.event([8, 1, 0, S.MOAB_BLAST, 0, 0, 0, 0, 0, 0])
	assert(g.get_node("Sun").light_color != sun and g.flash_blind_timer > 2.0)
	await fly(0.1)
	assert(not g.moab_hud_box.visible and net.out.is_empty() and not g.moab_active)
	print("PASS M.O.A.B.: countdown, warning, flash and sky")

	# A teammate's spy plane helps, an enemy's does not, and everybody sees one fall
	net.event([8, 2, 0, g.perks.STATE, 0, 250, 700, 0, 0, 0])
	assert(g.perks.friendly_uav() and g.perks.uavs.is_empty())
	var one := Node3D.new()
	g.add_child(one)
	g.perks.steer(one, 2, 25.0)
	g.perks.fly_on(0.0)
	assert(one.global_position.distance_to(g.perks.pals[1].node.global_position) < 0.01)
	net.event([8, 1, 2, g.perks.UAV_HIT, 400, 0, 0, 0, 0, 0])
	net.event([8, 1, 2, g.perks.UAV_HIT, 400, 0, 0, 0, 0, 0])
	assert(not g.perks.friendly_uav())
	print("PASS spy planes of teammates")

	# Streak kills of a dead owner count, other shots do not
	relay.rows[0][1] = 100
	relay.teams_list = [1, 2]
	relay.receive(6, JSON.stringify([2, 0, 0, 0, 90, 0, 0]), 1000)
	assert(relay.rows[0][1] == 100)
	relay.receive(6, JSON.stringify([2, 0, 0, 0, 90, 0, 2 + C.Party.FIRST_CAUSE]), 1000)
	assert(relay.rows[0][1] == 10)
	relay.rows[1][6] = 1
	relay.receive(6, JSON.stringify([2, 0, 0, 0, 90, 0, 2 + C.Party.FIRST_CAUSE]), 1000)
	assert(relay.rows[0][1] == 0)
	print("PASS streaks outlive their owner")

	# Skipping the killcam: back with the next tick. Only a dead player, only for that death.
	var life: int = relay.rows[0][6]
	assert(relay.respawn[0] == 5500)
	relay.receive(5, JSON.stringify([15, life + 1]), 1100)
	assert(relay.respawn[0] == 5500)
	relay.receive(5, JSON.stringify([15, life]), 1100)
	assert(relay.respawn[0] == 1100)
	relay.until = 900000
	relay.tick(1133)
	assert(relay.rows[0][1] == 100 and relay.rows[0][6] == life + 1)
	print("PASS skip respawns at once")

	# The killer's eyes
	var pose := func(aim: float, zoom: float, pitch: float) -> Array:
		var p := [0, 0, 0, 500, roundi(pitch * 1000) + 3 * 4000, 1 + 4 * roundi(aim * 100), 1 | roundi(zoom * 10) << 5, 4, 156]
		net.Attach.from_wire(p)
		return p
	var p: Array = pose.call(0.5, 60.0, 0.1)
	assert(p[5] == 1 and int(p[6]) >> 31 & 127 == 50 and int(p[6]) >> 26 & 31 == 3 and int(p[6]) >> 5 & 2047 == 600)
	g.kc_views.clear()
	g.keep_view(0, p, 10.0)
	g.keep_view(0, pose.call(1.0, 50.0, 0.3), 10.05)
	var v: Dictionary = g.view_at(g.kc_views[0], 10.025)
	assert(absf(v.aim - 0.75) < 0.01 and absf(v.fov - 55.0) < 0.1 and absf(v.pitch - 0.2) < 0.01)
	print("PASS view of another player")
	print("PASS ALL STREAKS ONLINE")
	quit()
