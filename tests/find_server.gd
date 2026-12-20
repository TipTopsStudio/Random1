extends SceneTree
# Find Game against a real server: -- port=<port> [old]. "old" expects one that does not know the request.
func _initialize(): run.call_deferred()
func run():
	var args := OS.get_cmdline_user_args()
	var old := "old" in args
	var port := "28746"
	for a in args:
		if a.begins_with("port="): port = a.get_slice("=", 1)
	root.unfocusable = true
	for bots in [false, true]:
		for mode in ["tdm", "infected"]:
			var find = load("res://sunset/find_game.gd").new()
			root.add_child(find)
			find.choose(mode, bots)
			find.search()
			find.endpoint = "ws://127.0.0.1:" + port
			find._close()
			find._connect_relay()
			var end := Time.get_ticks_msec() + 6000
			while Time.get_ticks_msec() < end and not ("NEW VERSION" in find.offline.text if old else find.answered and find.joined and find.server_wait >= (0 if bots else -1)):
				await process_frame
			print("%s bots=%s: %s / %s" % [mode, bots, find.offline.text, find.status.text])
			assert("NEW VERSION" in find.offline.text if old else find.answered and "UNAVAILABLE" not in find.offline.text and "VERSION" not in find.offline.text)
			find.disconnect_lobby()
			find.free()
	print("PASS FIND SERVER")
	quit()
