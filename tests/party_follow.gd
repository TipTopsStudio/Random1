extends SceneTree
# Headless loopback only. Simulate distinct friends with independent WebSocket connections.
var relay=preload("res://sunset/lobby_relay.gd").new()
var sockets: Array[WebSocketPeer]=[]
var packets: Array=[]
var menu
var fs
var url: String

func _initialize(): run.call_deferred()

func pump():
	for n in 12:
		relay._process(0.01)
		fs._process(0.01)
		for i in sockets.size():
			var ws=sockets[i]
			ws.poll()
			while ws.get_available_packet_count(): packets[i].append(ws.get_packet().get_string_from_utf8())
		await process_frame

func join(message: String):
	var ws=WebSocketPeer.new()
	assert(ws.connect_to_url(url)==OK)
	sockets.append(ws)
	packets.append([])
	await pump()
	ws.send_text(message)
	await pump()
	return ws

func run():
	assert(DisplayServer.get_name()=="headless")
	assert(relay.server.listen(0,"127.0.0.1")==OK)
	url="ws://127.0.0.1:%d"%relay.server.get_local_port()
	fs=root.get_node("FriendsService")
	menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	var host=await join("MASH3_PRIV testparty Alpha")
	host.send_text("custom_cfg dom 0 175 7 3 2 1 2")
	host.send_text("PARTY_CUSTOM")
	await pump()
	fs.endpoint=url
	fs._join_party_as_guest("Alpha","testparty")
	fs.endpoint=""
	await pump()
	var panel=menu.custom_panel
	assert(menu.current_screen==menu.Screen.CUSTOM_GAME and panel.start.disabled)
	assert(panel.count.text=="5 / 12" and panel.mode_badge.text=="DOMINATION")
	host.send_text("custom_cfg tdm 0 100 15 0 1 0 0")
	await pump()
	assert(panel.count.text=="2 / 12" and panel.roster.get_child_count()==2)
	host.send_text("custom_cfg chamber 0 0 10 6 1 0 0")
	await pump()
	assert(panel.count.text=="8 / 12" and panel.mode_badge.text=="ONE IN THE CHAMBER")
	print("PASS late join, host menu, guest settings and bot add/remove")
	host.send_text("PARTY_MAIN")
	await pump()
	assert(menu.current_screen==menu.Screen.MAIN)
	var leader=await join("MASH4 tdm 0 Alpha @testparty")
	host.send_text("PARTY_FIND tdm 0")
	await pump()
	assert(menu.current_screen==menu.Screen.FIND_GAME)
	var find=menu.find_panel
	find.endpoint=url
	find._connect_relay()
	await pump()
	assert(find.roster_count==2 and not find.host)
	assert(find.mode=="tdm" and not find.with_bots)
	var room=relay.rooms[1]
	assert(room.start_at==0)
	leader.send_text("fill_bots")
	await pump()
	assert(find.fill_bots_active and find.count.text=="12 / 12" and room.start_at>0)
	leader.send_text("remove_bots")
	await pump()
	assert(not find.fill_bots_active and room.start_at==0 and find.count.text=="2 / 12")
	print("PASS public follow, bot sync and cancellation below six")
	host.send_text("PARTY_CUSTOM")
	await pump()
	assert(menu.current_screen==menu.Screen.CUSTOM_GAME and not find.active)
	fs.leave_custom_party()
	await pump()
	for i in 6: await join("MASH4 tdm 0 Player%d"%i)
	assert(room.ids.size()==7 and room.start_at>0)
	leader.send_text("fill_bots")
	await pump()
	assert(room.fill_bots and room.left>0)
	room.start_at=1
	await pump()
	assert(room.match.names.size()==12 and room.match.bot_start==7)
	for i in range(1,8): sockets[i].send_text("loaded")
	await pump()
	room.match.next_tick=0
	await pump()
	assert(room.match.phase=="warmup")
	room.match.until=0
	room.match.next_tick=0
	await pump()
	assert(room.match.phase=="play")
	print("PASS 7 humans plus 5 bots entered play")
	var small=await join("MASH3 Bravo")
	small.send_text("pick ffa 0")
	small.send_text("fill_bots")
	await pump()
	var other=relay.rooms.back()
	assert(other.start_at>0)
	other.start_at=1
	await pump()
	small.send_text("loaded")
	await pump()
	other.match.next_tick=0
	await pump()
	assert(other.match.phase=="warmup" and other.match.names.size()==8)
	other.match.until=0
	other.match.next_tick=0
	await pump()
	assert(other.match.phase=="play")
	print("PASS filled FFA entered play with 8 seats")
	for ws in sockets: ws.close()
	relay.server.stop()
	relay.free()
	menu.free()
	quit()
