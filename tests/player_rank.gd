extends SceneTree
# Player levels 1 to 80 and ten prestiges: the curve, the save, the menus, matches with bots and other players.
const C = preload("res://sunset/loadout.gd")
const P = preload("res://sunset/progress.gd")
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const Career = preload("res://sunset/career.gd")
const Badge = preload("res://sunset/rank_badge.gd")
const Profile = preload("res://sunset/player_profile.gd")
const WANT := [0, 800, 1900, 3100, 4900, 7100, 9600, 12400, 15600, 19200, 23100, 27500, 32400, 37800, 43700, 50100, 57000, 64400, 72300, 80700,
	89600, 99000, 108900, 119300, 130200, 141600, 153500, 165900, 178800, 192200, 206200, 220800, 236000, 251800, 268200, 285200, 302800, 321000, 339800, 359200,
	379200, 399800, 421000, 442800, 465200, 488200, 511800, 536000, 560800, 586200, 612350, 639250, 666900, 695300, 724450, 754350, 785000, 816400, 848550, 881450,
	915100, 949500, 984650, 1020550, 1057200, 1094600, 1132750, 1171650, 1211300, 1251700, 1292850, 1334500, 1377150, 1420300, 1464450, 1509100, 1554750, 1600900, 1648050, 1695700]
var g

func _initialize(): run.call_deferred()

func shot(label: String):
	if DisplayServer.get_name() == "headless": return
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/rank_%s.png" % label)

func clean(xp := 0, prestige := 0):
	P.fetch()
	P.guns = {}
	P.pro = {}
	P.player = {"xp": xp, "prestige": prestige}

func rules():
	assert(P.RANKS == WANT and WANT.size() == 80 and P.PRESTIGE_XP == 1746200 and P.TOP_PRESTIGE == 10)
	for prestige in 11:
		for i in 80:
			clean(WANT[i], prestige)
			assert(P.player_level() == i + 1 and P.rank() == prestige * 100 + i + 1 and P.player_toward()[0] == 0)
			assert(P.valid_rank(P.rank()) and not P.can_prestige())
			clean((WANT[i + 1] if i < 79 else 1746200) - 1, prestige)
			assert(P.player_level() == i + 1 and P.player_toward()[1] - P.player_toward()[0] == 1)
	for code in [0, -5, 81, 100, 181, 1081, 1101, 99999]: assert(not P.valid_rank(code), str(code))
	# The whole way, in kills
	clean()
	var ups := 0
	var total := 0
	for prestige in 11:
		assert(P.player.prestige == prestige and P.player.xp == 0 and P.player_level() == 1 and not P.prestige_up())
		while P.player.xp < P.PRESTIGE_XP:
			for item in P.add_player_xp(100): ups += int(item.title == "LEVEL UP")
			total += 100
		assert(P.player_level() == 80 and P.lifetime_xp() == total)
		assert(P.add_player_xp(5000).is_empty() and P.lifetime_xp() == total, "nothing counts past the last level")
		if prestige < 10:
			P.guns["an94"] = {"xp": 7500, "basic": 50}
			P.pro["ninja"] = 75
			assert(P.can_prestige() and P.prestige_up())
			assert(P.level("an94") == 1 and P.earned("an94", "red_tiger") and P.has_pro("ninja") and P.lifetime_xp() == total and not P.has_item("an94"))
	assert(ups == 79 * 11 and total == 19208200 and P.rank() == 1080 and not P.can_prestige() and not P.prestige_up())
	# Several levels at once
	clean()
	var news := P.add_player_xp(10000)
	assert(news[0].rank == 7 and news.slice(1).all(func(n): return n.kind == "item") and news.size() == 2 + P.UNLOCKS.values().filter(func(at): return at in range(2, 8)).size())
	clean(1746199)
	news = P.add_player_xp(100)
	assert(news.size() == 1 and news[0].title == "PRESTIGE AVAILABLE" and P.player.xp == 1746200)
	# Player and weapon XP leave each other alone.
	clean()
	P.add_player_xp(5000)
	assert(P.guns.is_empty())
	P.add_xp("m4a1", 5000)
	assert(P.player.xp == 5000 and P.done("m4a1", "xp") == 5000)
	P.save()
	P.loaded_from = ""
	assert(P.lifetime_xp() == 5000 and P.player_level() == 5 and P.done("m4a1", "xp") == 5000)
	var f := FileAccess.open(P.path, FileAccess.WRITE)
	f.store_string("[player]\nxp=99999999\nprestige=55\nhack=3\n")
	f.close()
	P.loaded_from = ""
	assert(P.rank() == 1080 and P.lifetime_xp() == 19208200 and P.player.size() == 2)
	print("PASS curve, prestiges and save")

func menus():
	clean(30000, 2)
	var menu = load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await shot("home")
	menu.main_panel.buttons[4].pressed.emit()
	var b = menu.barracks
	b.rank_tab.pressed.emit()
	await process_frame
	assert(b.rank_page.visible and not b.body.visible and not b.stats.visible and b.prestige_button.disabled)
	await shot("barracks")
	b.stats_tab.pressed.emit()
	assert(b.stats.visible and not b.rank_page.visible)
	# Prestige takes two presses, and leaving the page forgets the first.
	clean(1746200, 2)
	P.guns = {"an94": {"xp": 7500, "basic": 50}}
	C.select_class(0)
	assert(C.primary_weapon == "AN-94")
	b.rank_tab.pressed.emit()
	assert(not b.prestige_button.disabled)
	b.prestige_button.pressed.emit()
	assert(P.player.prestige == 2 and b.sure)
	await shot("sure")
	b.stats_tab.pressed.emit()
	b.rank_tab.pressed.emit()
	b.prestige_button.pressed.emit()
	assert(P.player.prestige == 2)
	b.prestige_button.pressed.emit()
	assert(P.player == {"xp": 0, "prestige": 3} and P.level("an94") == 1 and C.primary_weapon == "M27" and P.tokens() == 3 and b.prestige_button.disabled)
	P.loaded_from = ""
	assert(P.rank() == 301 and P.level("an94") == 1 and P.has_camo("an94", "red_tiger") and not P.has_camo("an94", "red"), "saved at once")
	# A lobby of others
	menu._show_screen(menu.Screen.FIND_GAME)
	var find = menu.find_panel
	find.set_process(false)
	find._sync_room(JSON.stringify([7, [5, 7, 9], "tdm", 0, [], ["Alpha", "Me", "Echo"], -1, ["", "", ""], false, -1, [1080, 301, 0]]))
	assert(find.row_ranks == [1080, 301, 0], str(find.row_ranks))
	await shot("lobby")
	find._sync_room(JSON.stringify([7, [5, 7], "tdm", 0, [], ["Alpha", "Me"], -1, ["", ""], false, -1, ["x", 301]]))
	assert(find.row_ranks == [0, 301])
	menu.free()
	await process_frame
	print("PASS menus")

func start(mode: String, public: bool, online := []):
	C.game_mode = mode
	C.bot_count = 4
	if online: Net.pending = online
	elif public: root.get_node("VideoConfig").solo_find_game = true
	g = load("res://sunset/play.tscn").instantiate()
	if online: g.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(g)
	current_scene = g
	for i in 20: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.prematch_active = false
	g.prematch_class_picked = true
	g.picker.hide()
	g.score_limit = 100000
	g.tally.clock = 50.0

func leave():
	current_scene = null
	g.queue_free()
	for i in 3: await process_frame

func kill(bot, head := false, key := ""):
	bot.alive = true
	bot.hp = 100
	bot.body.position = g.actor.position + Vector3(6, 0, 0)
	for i in 2:
		g.tally.fired()
		g._damage_bot(bot, 50, head, null, Vector3.ZERO, 4.0, Vector3.ZERO, key.is_empty(), key)

func gained(what: Callable) -> int:
	var before := P.lifetime_xp()
	what.call()
	return P.lifetime_xp() - before

func calm():
	g.multikill_timer = 0.0
	g.gun_killstreak = 0
	g.current_killstreak = 0
	g.tally.nemesis = -1
	g.medal_queue.clear()

func matches():
	# A custom game gives nothing.
	clean()
	await start("tdm", false)
	var b = g.bots.filter(func(bot): return g._are_enemies(1, bot.team))[0]
	kill(b, true)
	g.tally.player("capture")
	g.tally.match_over("allies")
	assert(P.lifetime_xp() == 0 and g.medal_queue.all(func(m): return not "XP" in m.sub), str(g.medal_queue))
	await leave()

	await start("tdm", true)
	b = g.bots.filter(func(bot): return g._are_enemies(1, bot.team))[0]
	g.match_time_left = 600.0
	g.tally.first_time = -1.0
	g.tally.update(0.01)
	var got := gained(kill.bind(b))
	assert(got == 200, "first blood: %d %s" % [got, g.medal_queue])
	calm()
	assert(gained(kill.bind(b)) == 100)
	calm()
	assert(gained(kill.bind(b, true)) == 150)
	# The M27 of the basic class opens at level 23. Until then only the player gets XP for it.
	assert(g.medal_queue.any(func(m): return m.title == "HEADSHOT" and m.sub == "+50 XP") and P.done("m27", "xp") == 0, str(g.medal_queue))
	calm()
	P.permanent["m27"] = 1
	var opened_xp := gained(kill.bind(b, true))
	assert(opened_xp == 150 and P.done("m27", "xp") > 0, "%d %s %s %s" % [opened_xp, P.guns, P.permanent, g.tally.kill])
	assert(g.medal_queue.any(func(m): return m.title == "HEADSHOT" and m.sub == "+50 XP  •  +25 WEAPON XP"), str(g.medal_queue))
	P.permanent.erase("m27")
	calm()
	var chain := range(4).map(func(_i): return gained(kill.bind(b)))
	assert(chain == [100, 150, 175, 200], str(chain))
	calm()
	assert(gained(kill.bind(b, false, "throwingknife")) == 100 and gained(func(): g.tally.player("capture")) == 200)
	assert(gained(func(): g.tally.assisted("an94")) == 20)
	# Ten minutes at level 1 to 5 and a win
	g.match_time_left = 0.0
	var at := P.player_level()
	got = gained(func(): g.tally.match_over("allies"))
	assert(got == floori(10 * (3.0 + at * 0.5) * 10) and g.tally.bonus == got, "%d at %d from %f, over %s" % [got, at, g.tally.first_time, g.tally.over])
	assert(gained(func(): g.tally.match_over("allies")) == 0, "once")
	assert(g.tally.match_xp == P.lifetime_xp() and not P.dirty)
	g.board.show()
	g.board.queue_redraw()
	await shot("board")
	g.board.hide()
	# The card
	g.tally.feed.waiting.clear()
	g.tally.feed.cards.clear()
	g.tally.feed.blocked = Callable()
	P.player.xp = 4800
	g.flash_blind_timer = 0.0
	kill(b)
	P.player.xp = 7000
	kill(b)
	assert(g.tally.feed.waiting.filter(func(n): return n.kind == "rank").map(func(n): return n.rank) == [6], str(g.tally.feed.waiting))
	for i in 6: g.tally.feed._process(0.1)
	g.tally.feed.set_process(false)
	await shot("card")
	await leave()
	# A loss pays half, a draw three quarters.
	for result in [["axis", 0.5], ["draw", 0.75]]:
		clean()
		await start("tdm", true)
		g.match_time_left = 600.0
		g.tally.first_time = -1.0
		g.tally.update(0.01)
		g.match_time_left = 300.0
		g.tally.match_over(result[0])
		assert(P.player.xp == floori(5 * 3.5 * 10 * result[1]), str(P.player))
		await leave()
	print("PASS matches")

func online():
	clean()
	await start("dom", true, [WebSocketPeer.new(), [0, ["Local", "Friend", "Enemy", "Bot"], "dom", 0, 100, [1, 1, 2, 2], 3, [3], 2, [1, 1080, 455, 77]], "find_game"])
	var net = g.online
	assert([0, 1, 2].map(net.rank_of) == [1080, 455, 0], "bots have no rank")
	var an94: int = net.weapons.find_custom(func(w): return w.key == "an94")
	var rows := range(4).map(func(i): return [[i * 300, -150, -600, 0, 0, 0, 0, an94, 155], 100, 0, 0, 0, 0, 0, true])
	var frame := func(events := []): net.apply_frame(["play", 500000, rows.duplicate(true), [0, 0, 0], [[0, 0, 0, false], [0, 0, 0, false], [0, 0, 0, false]], events, 0])
	frame.call()
	var got := gained(frame.bind([[2, 0, 2, 0, true, an94]]))
	assert(got == 350, "kill, headshot, one shot, longshot, first blood: %d %s" % [got, g.medal_queue])
	rows[0][5] = 1
	assert(gained(frame) == 200 and gained(frame) == 0)
	g.board.show()
	g.board.queue_redraw()
	await shot("online_board")
	net.seat_players([["Local", "Friend", "Enemy", "Late"], [], 2, [1, 1080, 455, 12]])
	assert([0, 1, 2].map(net.rank_of) == [1080, 455, 12] and net.ai.is_empty(), "a late player")
	net.take_ranks("junk")
	assert(net.rank_of(0) == 0)
	await leave()
	# The server hands ranks on, also when somebody takes a bot's seat.
	var peers := {5: {"nickname": "A", "ws": WebSocketPeer.new(), "rank": 301}, 6: {"nickname": "B", "ws": WebSocketPeer.new()}}
	var relay := Round.new({"ids": [5, 6], "mode": "ffa", "level": 0, "fill_bots": true}, peers, 0)
	assert(relay.ranks().slice(0, 3) == [301, 0, 0] and JSON.parse_string(relay.opening(0, 0).substr(6))[9].slice(0, 3) == [301.0, 0.0, 0.0])
	peers[9] = {"nickname": "C", "ws": WebSocketPeer.new(), "rank": 12}
	relay.take(2, 9, "C")
	assert(relay.ranks().slice(0, 3) == [301, 0, 12])
	print("PASS online")

func lobby():
	# The real lobby server: the rank in the greeting reaches everybody, and a made up one does not.
	var relay = load("res://sunset/lobby_relay.gd").new()
	root.add_child(relay)
	var sockets := []
	for text in ["MASH4 tdm 1 Alpha ~1080 #aaaaaaaaaa @club", "MASH4 tdm 1 Bravo ~999", "MASH4 tdm 1 Charlie #bbbbbbbbbb", "MASH3_PRIV room Delta ~45"]:
		var ws := WebSocketPeer.new()
		ws.connect_to_url("ws://127.0.0.1:28746")
		for i in 200:
			await process_frame
			ws.poll()
			if ws.get_ready_state() == WebSocketPeer.STATE_OPEN: break
		ws.send_text(text)
		sockets.append(ws)
	var heard := [null, null, null, null]
	for i in 60:
		await process_frame
		for k in 4:
			sockets[k].poll()
			while sockets[k].get_available_packet_count():
				var got = JSON.parse_string(sockets[k].get_packet().get_string_from_utf8())
				if got is Array: heard[k] = got
	assert(heard[0][5] == ["Alpha", "Bravo", "Charlie"] and heard[0][10] == [1080.0, 0.0, 0.0] and heard[0][7][0] == "aaaaaaaaaa", str(heard))
	assert(heard[3][5] == ["Delta"] and heard[3][9] == [45.0], str(heard[3]))
	print("PASS lobby")

func run():
	root.unfocusable = true
	P.path = "user://test_rank_%d.cfg" % OS.get_process_id()
	Career.path = "user://test_rank_stats_%d.cfg" % OS.get_process_id()
	P.open_all = false
	if "online" in OS.get_cmdline_user_args():
		await online()
		await lobby()
	else:
		rules()
		await menus()
		await matches()
	for file in [P.path, P.path + ".bak", P.path + ".new", Career.path]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS ALL RANKS")
	quit()
