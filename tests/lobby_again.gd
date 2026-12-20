extends SceneTree
# After a Find Game match everybody is in the same lobby, and levels are the same for everybody. Loopback only.
const Config = preload("res://sunset/loadout.gd")
const Find = preload("res://sunset/find_game.gd")
const Net = preload("res://sunset/online_play.gd")
var relay = preload("res://sunset/lobby_relay.gd").new()
var sockets := []
var got := []

func _initialize(): run.call_deferred()

func pump(times := 12):
	for n in times:
		relay._process(0.01)
		for i in sockets.size():
			if sockets[i] == null: continue
			sockets[i].poll()
			while sockets[i].get_available_packet_count(): got[i].append(sockets[i].get_packet().get_string_from_utf8())
		await process_frame

func join(hello: String) -> int:
	var ws := WebSocketPeer.new()
	assert(ws.connect_to_url("ws://127.0.0.1:%d" % relay.server.get_local_port()) == OK)
	sockets.append(ws)
	got.append([])
	await pump()
	ws.send_text(hello)
	await pump()
	return sockets.size() - 1

func last(i: int, prefix := "[") -> Variant:
	var texts: Array = got[i].filter(func(t): return t.begins_with(prefix))
	return JSON.parse_string(texts.back().substr(0 if prefix == "[" else prefix.length())) if texts else null

func run():
	assert(relay.server.listen(0, "127.0.0.1") == OK)
	# A party of two, and somebody else
	var pa: int = await join("MASH3_PRIV c1 Alpha ~5")
	var pb: int = await join("MASH3_PRIV c1 Bravo ~3")
	var a: int = await join("MASH4 tdm 1 Alpha ~5 #aaaaaaaa @c1")
	var b: int = await join("MASH4 tdm 1 Bravo ~3 #bbbbbbbb @c1")
	var c: int = await join("MASH4 tdm 1 Carol ~9")
	assert(last(pa)[9] == [5.0, 3.0])
	sockets[pb].send_text("RANK 4")
	sockets[b].send_text("RANK 4")
	await pump()
	assert(last(pa)[9] == [5.0, 4.0] and last(a)[10] == [5.0, 4.0, 9.0], "level in party and lobby")
	sockets[b].send_text("RANK 99999")
	sockets[b].send_text("RANK x")
	await pump()
	assert(last(a)[10] == [5.0, 4.0, 9.0])
	var room: Dictionary = relay.rooms.filter(func(r): return r.get("key", "") == "tdm 1")[0]
	room.fill_at = 1
	await pump()
	room.start_at = 1
	await pump()
	assert(last(c, "start ")[9].slice(0, 3) == [5.0, 4.0, 9.0])
	sockets[b].send_text("RANK 6")
	await pump()
	assert(last(a, "seats ")[3].slice(0, 3) == [5.0, 6.0, 9.0], "level in the match")
	print("PASS levels in party, lobby and match")
	# The match ends, one of the party leaves, the others stay.
	var before: int = room.level
	var now := Time.get_ticks_msec()
	room.match.finish(now)
	await pump()
	sockets[b].close()
	await pump()
	room.match.until = now - 2000
	for i in [a, c]: got[i].clear()
	await pump()
	assert(not room.has("match") and room.ids.size() == 2 and relay.rooms.has(room))
	assert(room.level == (before + 1) % Config.MAPS.size() and room.fill_bots)
	assert(last(a)[5] == ["Alpha", "Carol"] and last(a)[6] in [44.0, 45.0] and last(a)[2] == "tdm", str(last(a)))
	var d: int = await join("MASH4 tdm 1 Dave")
	assert(room.ids.size() == 3 and last(a)[5].size() == 3)
	print("PASS same lobby with a new countdown")

	# The screen picks the open connection up.
	var menu = load("res://sunset/main_menu.tscn")
	Find.again = {"mode": "tdm", "bots": true, "socket": sockets[a], "mail": [got[a].filter(func(t): return t.begins_with("[")).back()]}
	sockets[a] = null
	Config.return_to_lobby = true
	menu = menu.instantiate()
	root.add_child(menu)
	current_scene = menu
	var lobby = menu.find_panel
	lobby.endpoint = "ws://127.0.0.1:%d" % relay.server.get_local_port()
	assert(lobby.visible and lobby.active and lobby.joined and lobby.with_bots and lobby.roster_count == 3 and Find.again.is_empty())
	await pump(20)
	assert(lobby.status.text.begins_with("MATCH STARTS IN"), lobby.status.text)
	assert(lobby.socket.get_ready_state() == WebSocketPeer.STATE_OPEN and room.ids.size() == 3)
	if DisplayServer.get_name() != "headless":
		for i in 20: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/lobby_again.png")
	# And the next match starts by itself.
	room.start_at = 1
	var page: int = menu.get_instance_id()
	var stop := Time.get_ticks_msec() + 25000
	while is_instance_id_valid(page) or current_scene == null:
		assert(Time.get_ticks_msec() < stop, "the next match did not load: %s %s %s %s %s" % [is_instance_id_valid(page), current_scene, Net.pending.size(), room.has("match"), [lobby.status.text, lobby.active, lobby.socket, lobby.roster_count, lobby.mode, lobby.is_processing(), got[c].slice(-2)] if is_instance_valid(lobby) else ""])
		await pump(1)
	assert(current_scene.online != null and current_scene.online.find_game and current_scene.online.with_bots and room.has("match"))
	var g = current_scene
	print("PASS the next match loads by itself, seat ", g.online.me, " of ", g.online.names.size())
	# The game hands its connection back.
	g.online.phase = "end"
	g.online.keep_lobby()
	assert(Find.again.socket.get_ready_state() == WebSocketPeer.STATE_OPEN and g.online.socket == null)
	Find.again = {}

	# A party after a custom game
	sockets[pa].send_text("custom_start")
	await pump()
	var private: Dictionary = relay.rooms.filter(func(r): return r.get("private", false))[0]
	assert(private.has("match") and last(pb, "start ") != null)
	private.match.finish(now)
	private.match.until = 0
	await pump()
	assert(not private.has("match") and private.ids.size() == 2 and last(pb)[5] == ["Alpha", "Bravo"])
	var fs = root.get_node("FriendsService")
	fs.played = {"code": "c1", "host": false, "host_name": "Alpha"}
	fs.come_back(sockets[pb], [got[pb].filter(func(t): return t.begins_with("[")).back()])
	assert(fs.party_code == "c1" and fs.party_members.size() == 2 and not fs.party_host)
	print("PASS party after a custom game")
	fs.leave_custom_party()
	g.free()
	relay.server.stop()
	relay.free()
	print("PASS LOBBY AGAIN")
	quit()
