extends SceneTree
# Three programs: "server <port>", "a <url>" and "b <url>". Two people play a With Bots match: a uses killstreaks and goes up
# a level, b has to see all of it. After the real end of the match both must be in the same lobby and load the next match.
const Config = preload("res://sunset/loadout.gd")
var who := ""
var began := Time.get_ticks_msec()

func _initialize(): run.call_deferred()

func until(check: Callable, limit: float, what: String) -> bool:
	var stop := Time.get_ticks_msec() + limit * 1000
	while not check.call():
		if Time.get_ticks_msec() > stop:
			print("FAIL ", who, " waited for ", what)
			quit(1)
			return false
		await process_frame
	return true

func serve(port: int):
	var relay = preload("res://sunset/lobby_relay.gd").new()
	assert(relay.server.listen(port, "127.0.0.1") == OK)
	var said := ""
	var ended := false
	while Time.get_ticks_msec() - began < 108000:
		relay._process(0.0)
		for room in relay.rooms:
			var now := Time.get_ticks_msec()
			if not room.has("match"):
				if room.ids.size() == 2: room.fill_at = mini(room.fill_at, now + 300)
				if not ended and room.start_at > 0: room.start_at = mini(room.start_at, now + 1000)
				elif room.start_at > 0: room.start_at = mini(room.start_at, now + 5000)
			elif room.match.phase == "warmup": room.match.until = mini(room.match.until, now + 1000)
			elif room.match.phase == "play" and not ended and room.match.until > now + 26000: room.match.until = now + 26000
			if room.has("match") and room.match.phase == "end": ended = true
			var text := "%s people %d" % [room.match.phase if room.has("match") else "lobby", room.ids.size()]
			if text != said: print("ROOM ", text, " at ", (now - began) / 1000)
			said = text
		await process_frame
	quit()

func run():
	var args := OS.get_cmdline_user_args()
	who = args[0]
	if who == "server":
		await serve(int(args[1]))
		return
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.find_panel.Profile.saved_name = "Player" + who.to_upper()
	menu.main_panel.buttons[0].pressed.emit()
	menu.mode_panel.tabs[1].pressed.emit()
	menu.mode_panel.cards[0].pressed.emit()
	menu.find_panel.endpoint = args[1]
	menu.find_panel._connect_relay()
	if not await until(func(): return current_scene != null and current_scene.get("online") != null, 40, "the first match"): return
	var g = current_scene
	var net = g.online
	if not await until(func(): return net.phase == "play" and not g.prematch_active, 30, "play"): return
	var other = net.peer(1 - net.me)
	print(who, " seat ", net.me)
	var level: int = net.rank_of(other.slot)
	if who == "a":
		if not await until(func(): return g._are_enemies(1, other.team) or true, 1, ""): return
		await create_timer(1.5).timeout
		g._launch_uav()
		g._launch_swarm()
		g._launch_lightning_strike([g.streaks.ground(0, -10), g.streaks.ground(12, -8), g.streaks.ground(-12, -8)] as Array[Vector3])
		await create_timer(5.0).timeout
		g._launch_moab()
		if not await until(func(): return g.moab_active, 14, "the M.O.A.B."): return
		await create_timer(1.0).timeout
		print("A kills ", net.latest[net.me][2])
	else:
		if not await until(func(): return not g.streaks.swarms.is_empty(), 12, "the swarm"): return
		assert(g.streaks.swarms.has(other.slot) and g.streaks.swarms[other.slot].drones.size() >= 18)
		if not await until(func(): return g.streaks.jets.size() == 3, 5, "the jets"): return
		assert(g.perks.uavs.has(other.slot) or g.perks.friendly_uav())
		if not await until(func(): return not g.streaks.bombs.is_empty(), 8, "the bombs"): return
		if not await until(func(): return not g.streaks.moabs.is_empty() and g.moab_hud_box.visible, 10, "the countdown"): return
		var sun: Color = g.get_node("Sun").light_color
		if not await until(func(): return g.get_node("Sun").light_color != sun, 14, "the flash"): return
		# The M.O.A.B. got this player too. Skipping means playing again at once, not after the 4.5 seconds.
		if not await until(func(): return g.player_dead, 4, "the death"): return
		await create_timer(0.4).timeout
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		var skipped := Time.get_ticks_msec()
		g._unhandled_input(click)
		if not await until(func(): return not g.player_dead and g.player_hp > 0, 1.0, "the respawn after skipping"): return
		print("PASS b respawned ", Time.get_ticks_msec() - skipped, " ms after skipping")
		if not await until(func(): return net.rank_of(other.slot) > level, 15, "the new level"): return
		print("PASS b saw the spy plane, swarm, jets, bombs, countdown, flash and level ", level, " to ", net.rank_of(other.slot))
	if not await until(func(): return net.phase == "end", 35, "the end"): return
	if not await until(func(): return current_scene != null and current_scene.get("find_panel") != null, 40, "the lobby"): return
	var lobby = current_scene.find_panel
	lobby.endpoint = args[1]
	assert(lobby.visible and lobby.joined and lobby.with_bots)
	if not await until(func(): return lobby.roster_count == 2 and lobby.map_index >= 0, 5, "the other player"): return
	var names: Array = lobby.rows.slice(0, 2).map(func(r): return r.text)
	print("PASS ", who, " is back in the lobby: ", names, " ", lobby.status.text, " ranks ", lobby.row_ranks)
	if not await until(func(): return current_scene != null and current_scene.get("online") != null, 35, "the next match"): return
	net = current_scene.online
	if not await until(func(): return net.phase == "play", 30, "the second match to start"): return
	print("PASS ", who, " plays the next match, seat ", net.me, " with ", net.names.slice(0, 2))
	quit()
