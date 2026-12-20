extends SceneTree
const Lobby = preload("res://sunset/find_game.gd")
var clients := []

func _initialize():
	run.call_deferred()

func add_client():
	var c = Lobby.new()
	root.add_child(c)
	c.endpoint = "ws://127.0.0.1:%d" % load("res://sunset/lobby_relay.gd").port()
	c.search()
	clients.append(c)

func until(check: Callable):
	var end := Time.get_ticks_msec()+5000
	while not check.call():
		if Time.get_ticks_msec() > end:
			for c in clients:
				print(c.count.text," ",c.offline.text," ",c.mode)
			quit(1)
			return
		await process_frame

func run():
	if not "--remote" in OS.get_cmdline_user_args():
		root.add_child(preload("res://sunset/lobby_relay.gd").new())
	add_client()
	var h = clients[0]
	await until(func(): return h.host)
	for i in 4: add_client()
	await until(func(): return clients.all(func(c):return c.count.text == "5 / 12" and c.mode == h.mode))
	assert(not h.ready_to_start)
	add_client()
	await until(func():return clients.all(func(c):return c.ready_to_start and c.mode == h.mode))
	print("PASS host, five waiting, six ready")
	var old = h.mode
	for i in 5: clients[i].vote()
	# The only map comes round again and the mode stays.
	await until(func():return clients.all(func(c):return c.skip.text == "VOTE TO SKIP MAP" and not c.skip.disabled))
	assert(h.mode == old)
	for i in 7: add_client()
	await until(func():return h.count.text == "12 / 12" and clients.filter(func(c):return c.host).size()==2)
	print("PASS five-vote skip, 12 players and overflow room")
	h.disconnect_lobby()
	clients.erase(h)
	await until(func():return clients.any(func(c):return c.host and c.count.text == "11 / 12"))
	h.search()
	await until(func():return h.count.text == "12 / 12" and not h.host)
	print("PASS host migration and rejoin")
	quit()
