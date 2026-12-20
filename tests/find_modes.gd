extends SceneTree
# Find Game: the mode page, the With Bots lobby, and players who take over bots while a match runs.
# Loopback only, on a free port.
const Config = preload("res://sunset/loadout.gd")
var relay = preload("res://sunset/lobby_relay.gd").new()
var sockets := []
var got := []
var rendered := DisplayServer.get_name() != "headless"

func _initialize(): run.call_deferred()

func pump(times := 12):
	for n in times:
		relay._process(0.01)
		for i in sockets.size():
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
	return sockets.size()-1

func last(i: int, prefix := "[") -> Variant:
	var texts: Array = got[i].filter(func(t): return t.begins_with(prefix))
	return JSON.parse_string(texts.back().substr(0 if prefix=="[" else prefix.length())) if texts else null

func step(round):
	round.next_tick = 0
	await pump()

func picture(called: String):
	if not rendered: return
	for i in 20: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/find_%s.png" % called)

func run():
	await menus()
	assert(relay.server.listen(0,"127.0.0.1") == OK)
	await lobbies()
	await running()
	await party()
	for ws in sockets: ws.close()
	relay.server.stop()
	relay.free()
	print("PASS find modes")
	quit()

func menus():
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	var page = menu.mode_panel
	var lobby = menu.find_panel
	menu.main_panel.buttons[0].pressed.emit()
	assert(page.visible and not lobby.active)
	assert(Config.Party.FIND == ["tdm","ffa","dom","gun","sticks","chamber","infected"])
	assert(page.tabs[1].text == "WITH BOTS" and page.tabs[1].get_index() == page.tabs[0].get_index()+1)
	await picture("players")
	for i in 6:
		page.cards[i].pressed.emit()
		assert(lobby.visible and lobby.active and not lobby.with_bots and lobby.mode == Config.Party.FIND[i])
		assert(lobby.layout.title.text == Config.get_mode_display_name(Config.Party.FIND[i]))
		assert(lobby.bots_at_ms == 0 and lobby.count.text == "1 / 12")
		if i == 3: await picture("lobby")
		lobby.leave.emit()
		assert(page.visible and not lobby.active)
	page.tabs[1].pressed.emit()
	await picture("bots")
	for i in 6:
		var mode: String = Config.Party.FIND[i]
		var size := 18 if mode == "infected" else 8 if mode in ["ffa","gun","sticks","chamber"] else 12
		page.cards[i].pressed.emit()
		assert(lobby.with_bots and lobby.mode == mode and lobby.count.text == "1 / %d" % size)
		assert(lobby.status.text == "BOTS JOIN IN 25",lobby.status.text)
		assert(lobby.rows.filter(func(r): return r.visible).size() == size)
		var now := Time.get_ticks_msec()
		lobby._tick_local(now+24000)
		assert(not lobby.fill_bots_active)
		if mode == "tdm": await picture("waiting")
		lobby._tick_local(now+25100)
		assert(lobby.fill_bots_active and lobby.count.text == "%d / %d" % [size,size] and lobby.status.text == "MATCH STARTS IN 10",lobby.status.text)
		if mode == "tdm": await picture("filled")
		lobby.leave.emit()
		assert(not lobby.active and lobby.bots_at_ms == 0 and lobby.solo_fill_end_ms == 0)
	menu.free()
	await process_frame
	print("PASS mode page, six lobbies on both tabs, offline clock")

func lobbies():
	var a: int = await join("MASH4 tdm 1 Alpha #aaaaaaaa")
	var b: int = await join("MASH4 tdm 0 Bravo")
	var c: int = await join("MASH4 gun 1 Charlie")
	var d: int = await join("MASH3 Delta")
	assert(relay.rooms.size() == 4)
	var room = relay.rooms[0]
	assert(last(a)[2] == "tdm" and last(a)[9] == 25 and last(a)[8] == false and last(b)[9] == -1 and last(c)[2] == "gun")
	assert("roll" in got[d] and "roll" not in got[a])
	sockets[a].send_text("fill_bots")
	await pump()
	assert(not room.fill_bots)
	room.fill_at = 1
	await pump()
	assert(room.fill_bots and last(a)[8] == true and last(a)[6] == 10 and last(a)[9] == -1)
	var e: int = await join("MASH4 tdm 1 Echo")
	assert(room.ids.size() == 2 and last(e)[6] >= 8 and last(a)[1].size() == 2)
	room.start_at = 1
	await pump()
	var setup = last(e,"start ")
	assert(setup[0] == 1 and setup[1].slice(0,2) == ["Alpha","Echo"] and setup[1].size() == 12 and setup[7].size() == 10 and setup[8] == 0)
	for i in [b,c,d]: sockets[i].close()
	await pump()
	print("PASS separate lobbies, 25 second fill, 10 second countdown, a player in place of a bot")

func running():
	var room = relay.rooms[0]
	var r = room.match
	for i in [0,4]: sockets[i].send_text("loaded")
	await pump()
	await step(r)
	assert(r.phase == "warmup")
	r.until = 0
	await step(r)
	assert(r.phase == "play")
	r.scores = [0,12,9]
	# Foxtrot picks the same lobby type while the match runs.
	var x: int = await join("MASH4 tdm 1 Foxtrot")
	var setup = last(x,"start ")
	var seat := int(setup[0])
	assert(relay.rooms.size() == 1 and seat >= 2 and setup[1][seat] == "Foxtrot" and float(seat) not in setup[7] and setup[7].size() == 9)
	assert(r.is_bot(seat) and r.names[seat] != "Foxtrot" and last(0,"seats ") == null)
	sockets[0].send_text("[12,%d,100,0,100,0,0,0,8,1,156]" % seat)
	await pump()
	assert(r.rows[seat][0].size() == 9) # the bot plays on meanwhile
	r.rows[seat][2] = 5
	var life: int = r.rows[seat][6]
	sockets[x].send_text("loaded")
	await pump()
	assert(not r.is_bot(seat) and r.names[seat] == "Foxtrot" and r.rows[seat][2] == 0 and r.rows[seat][6] == life+1 and r.rows[seat][1] == 100)
	for i in [0,4,x]:
		var seats = last(i,"seats ")
		assert(seats[0][seat] == "Foxtrot" and seats[1].size() == 9 and seats[2] == 0)
	await step(r)
	assert(last(x)[0] == "play" and str(last(x)[3].map(func(n): return int(n))) == "[0, 12, 9]" and r.rows.size() == 12)
	# The old driver may no longer move that seat, its player may.
	sockets[0].send_text("[12,%d,900,0,100,0,0,0,8,1,156]" % seat)
	sockets[x].send_text("[0,%d,200,0,100,0,0,0,8,1,156]" % (life+1))
	await pump()
	assert(r.rows[seat][0][0] == 200)
	print("PASS join during the match, fresh life, same score")
	# The first player leaves: a bot sits down and the next player moves the bots.
	sockets[0].close()
	await pump()
	assert(r.is_bot(0) and r.driver == 1 and r.bots().size() == 10 and r.rows[0][7] and r.phase == "play")
	assert(last(x,"seats ")[2] == 1 and r.names[0] != "Alpha" and r.names.count(r.names[0]) == 1)
	sockets[4].send_text("[12,0,300,0,100,0,0,0,8,1,156]")
	await pump()
	assert(r.rows[0][0][0] == 300)
	# The last player who is in leaves while another still loads.
	var y: int = await join("MASH4 tdm 1 Golf")
	sockets[4].close()
	sockets[x].close()
	await pump()
	await step(r)
	assert(r.phase == "play")
	sockets[y].send_text("loaded")
	await pump()
	assert(r.ids[r.driver] > 0 and last(y,"seats ")[2] == r.driver)
	# Nobody is sent into the last minute.
	r.until = Time.get_ticks_msec()+30000
	var z: int = await join("MASH4 tdm 1 Hotel")
	assert(relay.rooms.size() == 2 and last(z)[2] == "tdm" and last(z)[9] == 25)
	# One who is still loading at the end is let go, one who quits loading leaves the bot alone.
	r.until = Time.get_ticks_msec()+300000
	sockets[z].close()
	await pump()
	var q: int = await join("MASH4 tdm 1 India")
	var v: int = await join("MASH4 tdm 1 Juliet")
	assert(r.joining.size() == 2 and r.joining.values()[0] != r.joining.values()[1])
	sockets[q].close()
	await pump()
	assert(r.joining.size() == 1 and r.bots().size() == 11)
	r.finish(Time.get_ticks_msec())
	await step(r)
	await pump(30)
	assert(r.joining.is_empty() and sockets[v].get_ready_state() == WebSocketPeer.STATE_CLOSED)
	sockets[y].close()
	await pump(20)
	assert(relay.rooms.is_empty(),str(relay.rooms.size()))
	print("PASS leaving, new driver, late and cancelled joins")

func party():
	var a: int = await join("MASH4 dom 1 Alpha")
	var room = relay.rooms[0]
	room.fill_at = 1
	await pump()
	room.start_at = 1
	await pump()
	sockets[a].send_text("loaded")
	await pump()
	var r = room.match
	r.phase = "play"
	r.until = Time.get_ticks_msec()+400000
	r.next_score = r.until
	var p1: int = await join("MASH3_PRIV club Kilo")
	var p2: int = await join("MASH3_PRIV club Lima")
	sockets[p1].send_text("PARTY_FIND dom 1")
	await pump()
	assert(last(p2)[8][0] == "PARTY_FIND dom 1")
	sockets[p1].send_text("PARTY_FIND nonsense 1")
	await pump()
	assert(last(p2)[8][0] == "PARTY_FIND dom 1")
	var k: int = await join("MASH4 dom 1 Kilo @club")
	var l: int = await join("MASH4 dom 1 Lima @club")
	var one := int(last(k,"start ")[0])
	var two := int(last(l,"start ")[0])
	assert(one != two and r.team(one) == r.team(two) and r.team(one) != r.team(0))
	# Eight seats in the one player modes, then the next lobby opens.
	for i in 9: await join("MASH4 chamber 1 P%d" % i)
	var rooms: Array = relay.rooms.filter(func(q): return q.get("key","") == "chamber 1")
	assert(rooms.size() == 2 and rooms[0].ids.size() == 8 and rooms[0].fill_bots)
	print("PASS a party shares a team, eight seat lobbies")
