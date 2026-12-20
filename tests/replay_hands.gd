extends SceneTree
# What a killer does with equipment and killstreaks is in the killcam of somebody else, moment by moment.
# Two games play it through the rules of the server: one does it, the other watches its recording.
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const Hands = preload("res://sunset/replay_hands.gd")
const C = preload("res://sunset/loadout.gd")
var a # the killer's game
var b # the victim's
var world_b: SubViewport
var relay
var seen := DisplayServer.get_name() != "headless"
var clock := 1000000
var gun := 0
var left := 500000
var health := 100
var mine := 0
var live := [] # time and what the killer really did

class Wire extends "res://sunset/online_play.gd":
	var out := []
	func send(payload: Array):
		out.append(payload)

func _initialize(): run.call_deferred()

func game(me: int) -> Array:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(960, 540)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var g = load("res://sunset/play.tscn").instantiate()
	view.add_child(g)
	for i in 5: await physics_frame
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(), [me, ["Killer", "Victim"], "ffa", 0, 30]]
	g.online = Wire.new(g)
	g.online.phase = "play"
	g.prematch_active = false
	g.prematch_class_picked = true
	for ap in g.find_children("*", "AnimationPlayer", true, false): ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [g, view]

# What the killer's game sent goes through the server's rules to the victim.
func passes():
	for m in a.online.out:
		relay.events.clear()
		relay.receive(5, JSON.stringify(m), clock)
		for made in relay.events: b.online.event(JSON.parse_string(JSON.stringify(made)))
	a.online.out.clear()

func frame(events := []):
	left -= 42
	var p: Vector3 = a.actor.position
	var pose := [roundi(p.x * 100), roundi(p.y * 100), roundi(p.z * 100), roundi(a.actor.rotation.y * 1000), roundi(a.pitch * 1000), 0, 8 | 700 << 5, gun, 156]
	b.online.apply_frame(JSON.parse_string(JSON.stringify(["play", left, [[pose, 100, mine, 0, 0, 0, 0, true], [[-400, -50, -900, 0, 0, 0, 8, 0, 156], health, 0, mine, 0, 0, mine, true]], [0, 0, 0], [], events, 0])))

func ticks(seconds: float, act := Callable()):
	for i in roundi(seconds * 240):
		if act.is_valid() and act.call(): return
		clock += 4
		a.record_time += 1.0 / 240
		b.record_time += 1.0 / 240
		a._update_weapon_switch(1.0 / 240)
		a._update_player_equipment(1.0 / 240)
		a._update_streak_anim(1.0 / 240)
		a._update_streak_world(1.0 / 240)
		b._update_streak_world(1.0 / 240)
		for g in [a]:
			for ap in g.equip_vm_anims.values() + g.streak_vm_anims.values() + [g.view_anim]: ap.advance(1.0 / 240)
		a.hands.record(1.0 / 240)
		if i % 10 == 0:
			a.online.send_props()
			passes()
			frame()
		b.online.tick_fx(Time.get_ticks_msec(), 1.0 / 240)
		b.online.animate(0, 1.0 / 240)
		b._record_killcam_frame()
		var now: Dictionary = a.hands._mine()
		live.append([b.record_time, now.get("item", -1), now.get("clip", -1), now.get("at", 0.0), maxf(now.get("speed", 1.0), 1.0)])
		if i % 24 == 0: await physics_frame

func picture(called: String):
	if not seen: return
	for i in 3: await RenderingServer.frame_post_draw
	world_b.get_texture().get_image().save_png("res://build/hands_%s.png" % called)

# The victim dies and watches. Every moment is compared with what the killer's own hands did then.
func watch(called: String, wanted: Array, at_picture: float) -> Dictionary:
	health = 0
	frame([[1, 0], [2, 0, 1, 0, false, 0]])
	b.death_timer = 0.0
	b._begin_killcam()
	assert(b.killcam_active and not b.kc_play_frames.is_empty())
	var from: float = b.kc_play_frames[0].time
	var items := {}
	var wrong := 0
	var late := 0.0
	var worst := ""
	var count := 0
	var most := 0
	var taken := false
	while b.killcam_active and b.kc_cursor < b._span(b.kc_play_frames) - 0.01:
		b._update_killcam(1.0 / 60)
		var h: Dictionary = b.hands.shown
		var best := {}
		for moment in live:
			if moment[0] <= from + b.kc_cursor: best = {"item": moment[1], "clip": moment[2], "at": moment[3], "speed": moment[4]}
		if best:
			count += 1
			if h.get("item", -1) != best.item or h.get("clip", -1) != best.clip: wrong += 1
			elif h and Hands.CLIPS[h.clip] != "idle": if absf(h.at - best.at) / best.speed > late:
				late = absf(h.at - best.at) / best.speed
				worst = "%s %.2f %.2f at %.2f" % [Hands.CLIPS[h.clip], h.at, best.at, b.kc_cursor]
		if h: items["%d %s" % [h.item, Hands.CLIPS[h.clip]]] = true
		most = maxi(most, b.hands.ghosts.values().filter(func(n): return n.visible).size())
		assert(h.get("item", 0) == 0 or not b.kc_vm.visible, "the gun is still there")
		if not taken and b.kc_cursor >= at_picture:
			taken = true
			await picture(called)
	print("MEASURE %s: %s, %d of %d moments differ, %.3f s off, %d things, %s" % [called, items.keys(), wrong, count, late, most, worst])
	for want in wanted: assert(items.has(want), "%s misses %s" % [called, want])
	assert(wrong <= count * 0.1 and late < 0.12, "%s %s %s" % [called, wrong, late])
	var tablet: int = b.hands.markers.size()
	health = 100
	mine += 1
	b._end_killcam_and_respawn()
	frame()
	assert(b.hands.ghosts.is_empty() and b.hands.hidden.is_empty() and not b.ls_tablet_panel.visible)
	for item in b.hands.devices.values(): assert(not item.node.visible)
	live.clear()
	return {"things": most, "marks": tablet}

func run():
	C.game_mode = "ffa"
	C.bot_count = 1
	C.primary_weapon = "M4A1"
	C.lethal_equip = "Frag"
	C.tactical_equip = "Concussion"
	var made := await game(0)
	a = made[0]
	made = await game(1)
	b = made[0]
	world_b = made[1]
	relay = Round.new({"ids": [5, 6], "mode": "ffa", "level": 0}, {5: {"nickname": "Killer", "ws": WebSocketPeer.new()}, 6: {"nickname": "Victim", "ws": WebSocketPeer.new()}}, 0)
	relay.loaded[5] = true
	relay.loaded[6] = true
	relay.phase = "play"
	a.actor.position = Vector3(-9, -0.5, -9)
	a.actor.rotation.y = -PI * 0.5
	a.position_camera()
	b.actor.position = Vector3(-4, -0.5, -9)
	var gear: Array = C.LETHAL_EQUIPMENT + C.TACTICAL_EQUIPMENT
	var frag := 1 + gear.find_custom(func(d): return d.key == "frag")
	var stun := 1 + gear.find_custom(func(d): return d.key == "concussion")

	gun = a.online.weapons.find_custom(func(w): return w.key == "m4a1")
	assert(a.slot_defs[0].key == "m4a1")
	frame()
	await ticks(1.0)
	a._start_equip_use("lethal")
	assert(a.equip_active_slot == "lethal")
	await ticks(1.6)
	var got := await watch("frag", ["0 putaway", "%d fire" % frag, "0 pullout"], 1.15)
	assert(got.things >= 1, "the grenade does not fly")
	await ticks(1.2)
	a._start_equip_use("tactical")
	await ticks(1.5)
	await watch("stun", ["%d fire" % stun], 1.5)
	print("PASS grenades")

	a.streak_ready["uav"] = true
	await ticks(0.5)
	a._activate_killstreak("uav")
	await ticks(2.4)
	await watch("uav", ["%d raise" % (gear.size() + 1)], 1.2)
	a.streak_ready["lightning"] = true
	await ticks(0.3)
	a._activate_killstreak("lightning")
	await ticks(2.5, func(): return a.ls_tablet_open)
	assert(a.ls_tablet_open)
	for i in 2:
		await ticks(0.3)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		a.ls_tablet_map.size = Vector2(500, 500)
		click.position = Vector2(200 + i * 60, 250)
		a._on_ls_map_input(click)
	await ticks(0.4)
	got = await watch("tablet", ["%d idle" % (gear.size() + 2)], 2.5)
	assert(got.marks == 2, "marks %d" % got.marks)
	a._close_lightning_tablet(false)
	await ticks(1.0)
	a.streak_ready["swarm"] = true
	a._activate_killstreak("swarm")
	await ticks(2.8)
	got = await watch("swarm", ["%d raise" % (gear.size() + 3), "%d drop" % (gear.size() + 3)], 1.6)
	assert(got.things >= 18, "drones %d" % got.things)
	a.streak_ready["moab"] = true
	a._activate_killstreak("moab")
	await ticks(2.6)
	await watch("moab", ["%d raise" % (gear.size() + 4)], 1.4)
	print("PASS killstreak devices")

	# An explosion shows at its moment of the recording, not when it happens behind the replay.
	await ticks(1.0)
	b._blast_visual(Vector3(-2, 0, -12), "grenade")
	await ticks(0.5)
	health = 0
	frame([[1, 0], [2, 0, 1, 0, false, 0]])
	b.death_timer = 0.0
	b._begin_killcam()
	var sparks := func(): return b.fx_particles.filter(func(fx): return fx.has("ember")).size()
	b._update_fx_particles(9.0)
	b._blast_visual(Vector3(8, 0, 0), "grenade")
	assert(sparks.call() == 0, "a blast of now in the replay")
	var blast_at := -1.0
	while b.kc_cursor < b._span(b.kc_play_frames) - 0.01:
		b._update_killcam(1.0 / 60)
		if blast_at < 0 and sparks.call() > 0: blast_at = b._span(b.kc_play_frames) - b.kc_cursor
	assert(absf(blast_at - 0.5) < 0.06, "blast %s" % blast_at)
	b._end_killcam_and_respawn()
	print("PASS blasts at their moment")

	# The victim had the map open, or a device out, when somebody else ended the match: only the killer's view is shown.
	health = 100
	mine += 1
	frame()
	live.clear()
	b.streak_ready["lightning"] = true
	b._start_streak_anim("lightning")
	b._begin_streak_raise("lightning")
	b._open_lightning_tablet()
	await ticks(1.0)
	assert(b.ls_tablet_panel.visible and b.streak_vm_nodes.lightning.visible)
	health = 0
	frame([[1, 0], [2, 0, 1, 0, false, 0]])
	b._begin_killcam()
	b._update_killcam(1.0 / 60)
	assert(not b.ls_tablet_panel.visible and not b.streak_vm_nodes.lightning.visible and b.kc_vm.visible, "the victim's map in the killcam")
	b._end_killcam_and_respawn()
	health = 100
	mine += 1
	frame()
	b._start_streak_anim("lightning")
	b._begin_streak_raise("lightning")
	b._open_lightning_tablet()
	b.match_winner = b.bots[0].bot_name
	b.finish_left = -1.0
	b.record_time += 1.0
	b._check_result(1.0 / 60)
	assert(not b.finale.is_empty() and not b.finale.frames.is_empty())
	b._play_final(1.0 / 60)
	assert(not b.ls_tablet_panel.visible and not b.ls_tablet_open and not b.streak_vm_nodes.lightning.visible, "own map in the final killcam")
	print("PASS REPLAY HANDS")
	quit()
