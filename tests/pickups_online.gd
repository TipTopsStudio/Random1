extends SceneTree
# Dropped weapons online: every message through the relay's own checks, deaths of players and hosted bots.
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const C = preload("res://sunset/loadout.gd")
const Play = preload("res://sunset/attachment_play.gd")

# Collects what the game would send.
class Wire extends Net:
	var sent := []
	func send(payload: Array): sent.append(payload)

func _initialize(): run.call_deferred()

func run():
	C.game_mode = "ffa"
	C.bot_count = 2
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 60: await physics_frame
	g.set_physics_process(false)
	g.prematch_active = false
	Net.pending = [WebSocketPeer.new(), [0, ["Local", "Remote", "Bot"], "ffa", 0, 30]]
	var net := Wire.new(g)
	net.ai = [2]
	g.online = net
	var peers := {}
	for id in [5, 6]: peers[id] = {"nickname": str(id), "ws": WebSocketPeer.new()}
	var relay := Round.new({"ids": [5, 6], "mode": "ffa", "level": 0, "private": true, "custom_bots": 1}, peers, 0)
	relay.loaded[5] = true; relay.loaded[6] = true
	relay.phase = "play"
	assert(relay.rows.size() == 3 and relay.bot_start == 2)
	# Put down every weapon, plain and gold, with as much ammunition as it can hold.
	var floor_at := Vector3(0, 0.2, -8)
	for index in net.weapons.size():
		var def: Dictionary = net.weapons[index]
		var st := C.get_mw2_stats(def.key)
		var most := maxi(int(st.clip_size) * 4, int(st.start_ammo))
		for gold in 2:
			net.sent.clear()
			g.actor.position = floor_at
			g.drops._put_down({"key": def.key, "camo": C.camo_at(gold * 16), "parts": ["acog"] if def.key == "m4a1" else [], "mag": int(st.clip_size), "reserve": most, "under": []})
			assert(net.sent.size() == 1)
			relay.events.clear()
			relay.receive(6, JSON.stringify([8, relay.rows[1][6]] + net.sent[0].slice(2)), 1000)
			assert(relay.events.size() == 1, "the relay refused " + def.key)
			var own: Dictionary = g.drops.items[0]
			g.drops._remove(own)
			var frame := ["play", 500000, [[[], 100, 0, 0, 0, 0, 0, true], [[], 100, 0, 0, 0, 0, 0, true], [[], 100, 0, 0, 0, 0, 0, true]], [0, 0, 0], [], JSON.parse_string(JSON.stringify(relay.events)), 0]
			net.apply_frame(frame)
			assert(g.drops.items.size() == 1)
			var seen: Dictionary = g.drops.items[0]
			assert(seen.key == def.key and seen.mag == int(st.clip_size) and seen.reserve == most and seen.id == own.id and seen.parts == own.parts and seen.camo == own.camo, str(seen))
			assert(seen.node.position.distance_to(own.node.position) < 0.02)
			# Someone else takes it.
			relay.events.clear()
			relay.receive(6, JSON.stringify([8, relay.rows[1][6], seen.id, g.drops.TAKEN, 0, 0, 0, 0, 0, 0]), 1000)
			frame[5] = JSON.parse_string(JSON.stringify(relay.events))
			net.apply_frame(frame)
			assert(g.drops.items.is_empty())
	print("PASS messages for ", net.weapons.size(), " weapons")
	# Deaths: a remote player, a hosted bot, and the player.
	var m4: int = net.weapons.find_custom(func(w): return w.key == "m4a1")
	var rpg: int = net.weapons.find_custom(func(w): return w.key == "rpg7")
	var rows := [[[50, 0, -800, 0, 0, 0, 8, m4, Play.to_wire(156, Play.pack("m4a1", ["acog"], false, false))], 100, 0, 0, 0, 0, 0, true],
		[[250, 0, -800, 0, 0, 0, 8, rpg, 156], 100, 0, 0, 0, 0, 0, true], [[-250, 0, -800, 0, 0, 0, 8, m4, 156], 100, 0, 0, 0, 0, 0, true]]
	var frame := ["play", 500000, rows.duplicate(true), [0, 0, 0], [], [], 0]
	net.apply_frame(frame)
	var bot = g.bots[1]
	for i in 90:
		net.animate(1, 0.016)
		g._sync_bot_gun(bot)
		await process_frame
	var carried: String = bot.weapon
	for victim in [1, 2, 0]:
		rows[victim][1] = 0
		frame = ["play", 500000, rows.duplicate(true), [0, 0, 0], [], [[2, 1 if victim != 1 else 0, victim, 0, false, rpg]], 0]
		net.apply_frame(frame)
		assert(g.drops.items.back().id == victim * 1000, str(g.drops.items))
	assert(g.drops.items.map(func(d): return d.key) == ["rpg7", "m4a1", "m4a1"])
	assert(g.drops.items[2].parts == ["acog"] and g.player_dead)
	assert(not net.equipped[1].attach.visible and not g.party_equipped[1].attach.visible)
	assert(g.drops.items[0].node.position.distance_to(Vector3(2.5, g.drops.items[0].node.position.y, -8)) < 0.02)
	# The next life: full hands again, and the weapons stay where they fell.
	for row in rows: row[1] = 100; row[6] = 1
	net.apply_frame(["play", 500000, rows.duplicate(true), [0, 0, 0], [], [], 0])
	for i in 90:
		net.animate(1, 0.016); g._sync_bot_gun(bot); g._collect_models()
		await process_frame
	assert(net.equipped[1].attach.visible and g.party_equipped[1].attach.visible and g.drops.items.size() == 3)
	assert(g.REPLAY_WEAPONS[bot.replay_gun].key == bot.weapon and bot.ammo == g._bot_clip(bot))
	print("PASS deaths, bot went from ", carried, " to ", bot.weapon)
	quit()
