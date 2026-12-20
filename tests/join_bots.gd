extends SceneTree
# Whole games on a local relay: "server <port>", then "first" and "second" <url> [mode].
# The first player starts With Bots, the second takes over a bot during play, the first leaves.
const Config = preload("res://sunset/loadout.gd")
var who := ""
var began := Time.get_ticks_msec()

func _initialize(): run.call_deferred()

func until(check: Callable, limit: int, what: String) -> bool:
	var stop := Time.get_ticks_msec()+limit*1000
	while not check.call():
		if Time.get_ticks_msec() > stop:
			print("FAIL ",who," waited for ",what)
			quit(1)
			return false
		await process_frame
	return true

func serve(relay):
	assert(relay.server.listen(int(OS.get_cmdline_user_args()[1]),"127.0.0.1") == OK)
	var said := ""
	while Time.get_ticks_msec()-began < 100000:
		relay._process(0.0)
		for room in relay.rooms:
			# The same steps as always with shorter waits.
			if room.get("bots",false) and not room.has("match"):
				room.fill_at = mini(room.fill_at,Time.get_ticks_msec()+1500)
				if room.start_at > 0: room.start_at = mini(room.start_at,Time.get_ticks_msec()+1500)
			elif room.has("match") and room.match.phase == "warmup": room.match.until = mini(room.match.until,Time.get_ticks_msec()+1500)
			var now := "%s driver %s bots %s" % [room.match.phase,room.match.driver,room.match.bots()] if room.has("match") else "lobby"
			if now != said: print("ROOM ",now)
			said = now
		await process_frame
	quit()

# How many bots moved over a second, seen from this game.
func moving(g, net) -> int:
	var at := {}
	for b in g.bots: at[b.slot] = b.body.position
	await create_timer(1.2).timeout
	return g.bots.filter(func(b): return net.is_bot_slot(b.slot) and b.alive and b.body.visible and b.body.position.distance_to(at[b.slot]) > 0.4).size()

func roamed(g, net) -> int:
	var at := {}
	var far := {}
	for b in g.bots: at[b.slot] = b.body.position
	for i in 25:
		await create_timer(0.2).timeout
		for b in g.bots:
			if net.is_bot_slot(b.slot) and b.body.position.distance_to(at[b.slot]) > 0.8: far[b.slot] = true
	return far.size()

# Infected: everybody is told the same, and bots and this player carry what they should.
func sickness(g, net) -> bool:
	if not await until(func(): return g.infection.started,25,"the first infected"): return false
	await create_timer(0.6).timeout
	var ill := []
	for row in net.latest: ill.append(int(row[8]))
	for seat in ill.size():
		var b = net.peer(seat)
		assert(g.infection.is_ill(b) == (ill[seat] > 0) and g.infection.armed.has(-1 if b == null else b.slot) == (ill[seat] == 2))
		if b: assert((b.team == 1) == ((ill[seat] > 0) == (ill[net.me] > 0)))
	assert((ill.has(1) or ill.has(2)) and g.slot_defs[0].key == g.infection.outfit(null).primary or g.player_dead or g.killcam_active)
	print("PASS ",who," infected ",ill.size()-ill.count(0)," survivors ",ill.count(0)," class ",g.infection.CLASSES[absi(g.kit_seed)%15].primary," me ",ill[net.me]," scores ",g.allies_score," ",g.axis_score)
	return true

func g_weapon(b) -> String:
	return current_scene.online.weapons[b.replay_gun].key

func guns(b) -> int:
	# The AN-94 is part of the body, and its attachments hang on another bone.
	if g_weapon(b) == "an94": return 1
	return b.skel.get_children().filter(func(n): return n is BoneAttachment3D and n.bone_name.begins_with("tag_weapon") and n.get_children().any(func(c): return c.is_visible_in_tree())).size()

func run():
	var args := OS.get_cmdline_user_args()
	who = args[0]
	if who == "server":
		await serve(preload("res://sunset/lobby_relay.gd").new())
		return
	var mode: String = args[2] if args.size() > 2 else "tdm"
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.find_panel.Profile.saved_name = who.capitalize()
	menu.main_panel.buttons[0].pressed.emit()
	menu.mode_panel.tabs[1].pressed.emit()
	menu.mode_panel.cards[Config.Party.FIND.find(mode)].pressed.emit()
	menu.find_panel.endpoint = args[1] # a test port, which the lobby itself would refuse
	menu.find_panel._connect_relay()
	var page: int = menu.get_instance_id()
	if not await until(func(): return not is_instance_id_valid(page) and current_scene != null,30,"the map"): return
	var g = current_scene
	var net = g.online
	print(who," seat ",net.me," ",g.game_mode," bots ",net.ai)
	print("KITS ",hash(str(g.bots.filter(func(b): return net.peers[b.slot] >= 2).map(func(b): return [net.peers[b.slot],b.kit]))))
	if not await until(func(): return net.phase == "play" and not g.prematch_active,30,"play"): return
	var seats := Config.Party.seats(mode)
	assert(net.names.size() == seats)
	if who == "first":
		assert(net.is_bot_host() and net.ai.size() == seats-1)
		assert(await moving(g,net) >= 3)
		print("first: ",await roamed(g,net)," of ",net.ai.size()," bots moved in five seconds")
		print("PASS first plays with ",net.ai.size()," moving bots")
		if not await until(func(): return net.ai.size() == seats-2,40,"a second player"): return
		var seat: int = range(seats).filter(func(i): return i != net.me and not net.ai.has(i))[0]
		var b = net.peer(seat)
		assert(b.bot_name == "Second" and not net.is_bot_slot(b.slot))
		if not await until(func(): return b.alive and b.body.visible and net.targets.has(seat),15,"the second player's body"): return
		await create_timer(1.0).timeout
		assert(guns(b) <= 1 and net.equipped.has(seat) and not g.party_equipped.has(b.slot))
		assert(await moving(g,net) >= 2)
		print("PASS first sees ",b.bot_name," with ",net.weapons[b.replay_gun].key)
		if mode == "infected" and not await sickness(g,net): return
		await create_timer(3.0).timeout
		quit()
		return
	assert(not net.ai.has(net.me) and net.ai.size() == seats-2 and net.driver != net.me and not net.is_bot_host())
	assert(g.player_hp > 0 and not g.player_dead and g.prematch_class_picked)
	assert(g.actor.position.y > -5 and g.actor.position.y < 12)
	assert(await moving(g,net) >= 2)
	print("PASS second took seat ",net.me," at ",g.actor.position.snappedf(0.1))
	if not await until(func(): return net.is_bot_host(),30,"the bots"): return
	assert(net.ai.size() == seats-1 and net.phase == "play")
	await create_timer(2.5).timeout
	for b in g.bots:
		var held: Array = b.skel.get_children().filter(func(n): return n is BoneAttachment3D and n.get_child_count() > 0).map(func(n): return [n.bone_name,n.get_children()])
		assert(guns(b) <= 1 and not net.equipped.has(net.peers[b.slot]),"slot %d %s %s %s" % [b.slot,held,net.equipped.has(net.peers[b.slot]),net.weapons[b.replay_gun].key])
	var moved := 0
	for i in 4: moved = maxi(moved,await moving(g,net))
	assert(moved >= 3,"%d moving" % moved)
	print("second: ",await roamed(g,net)," of ",net.ai.size()," bots moved in five seconds")
	assert(g.bots.any(func(b): return g.party_equipped.has(b.slot)))
	print("PASS second moves ",moved," bots, names ",net.names)
	if mode == "infected" and not await sickness(g,net): return
	# They still fight: somebody scores without the player doing anything.
	var total := func(): return net.latest.reduce(func(sum,row): return sum+row[2],0)
	var kills: int = total.call()
	var since := Time.get_ticks_msec()
	if not await until(func(): return total.call() > kills,60,"a kill"): return
	print("PASS second sees the bots fight on, a kill after %.1f s" % ((Time.get_ticks_msec()-since)/1000.0))
	quit()
