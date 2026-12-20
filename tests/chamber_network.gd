extends SceneTree
# Exercise the relay on an ephemeral loopback port without touching the user's server.
var relay = preload("res://sunset/lobby_relay.gd").new()
var sockets := []
var received := []

func _initialize(): run.call_deferred()

func pump():
	for n in 10:
		relay._process(0.01)
		for i in sockets.size():
			var ws: WebSocketPeer=sockets[i]
			ws.poll()
			while ws.get_available_packet_count(): received[i].append(ws.get_packet().get_string_from_utf8())
		await process_frame

func run():
	assert(relay.server.listen(0,"127.0.0.1")==OK)
	for i in 4:
		var ws=WebSocketPeer.new()
		assert(ws.connect_to_url("ws://127.0.0.1:%d"%relay.server.get_local_port())==OK)
		sockets.append(ws)
		received.append([])
		await pump()
		ws.send_text("MASH3 Public" if i==0 else "MASH3_PRIV TestRoom Peer%d"%i)
		await pump()
	for mode in ["gun","chamber","sticks"]:
		sockets[0].send_text("pick "+mode+" 0")
		await pump()
		assert(relay.rooms[0].mode=="")
	sockets[0].send_text("pick ffa 0")
	sockets[1].send_text("custom_cfg chamber 0 0 10 0 1")
	await pump()
	assert(relay.rooms[0].mode=="ffa" and relay.rooms[1].mode=="chamber")
	sockets[1].send_text("custom_start")
	await pump()
	var r=relay.rooms[1].match
	for i in [1,2,3]: sockets[i].send_text("loaded")
	await pump()
	r.phase="play"
	r.until=Time.get_ticks_msec()+20000
	r.rows[1][3]=2
	sockets[1].send_text("[1,0]")
	sockets[1].send_text("[2,0,1,0,8,0,0]")
	sockets[3].send_text("[15,0,120,2000,390,24,0,0,7000,0,600,0,0,4,0,0,0,0,15708,0,0]")
	await pump()
	assert(r.rows[1][3]==3 and r.rows[0][4]==10 and r.rows[0][8]==1)
	sockets[2].send_text("[2,0,0,0,150,0,-1]")
	await pump()
	assert(r.rows[0][1]==100)
	r.next_tick=0
	await pump()
	var frame=JSON.parse_string(received[2].back())
	assert(frame[2][2][9][0]==120 and frame[2][1][1]==0)
	print("PASS loopback public filters, private chamber, one-hit kill, spectator isolation and camera")
	for s in sockets: s.close()
	relay.server.stop()
	relay.free()
	quit()
