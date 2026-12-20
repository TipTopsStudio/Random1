extends SceneTree
# Nobody begins a match inside somebody else, whatever the teams are, and every computer agrees on the places.
const Net = preload("res://sunset/online_play.gd")
const C = preload("res://sunset/loadout.gd")
var fails := 0

func _initialize(): run.call_deferred()

func check(ok: bool, why: String):
	if not ok:
		fails += 1
		print("Assertion failed ", why)

func places(g) -> Array:
	return ([g.actor] + g.bots.map(func(b): return b.body)).map(func(n): return n.position)

func closest(at: Array) -> float:
	var best := INF
	for i in at.size():
		for j in i: best = minf(best, at[i].distance_to(at[j]))
	return best

func run():
	for mode in ["tdm", "dom", "infected", "ffa", "gun"]:
		C.game_mode = mode
		var size: int = C.Party.seats(mode)
		C.bot_count = size - 1
		var g = load("res://sunset/play.tscn").instantiate()
		root.add_child(g)
		current_scene = g
		for i in 5: await physics_frame
		g.set_physics_process(false)
		var near := closest(places(g))
		check(near > 1.0, "%s offline %s" % [mode, near])
		var names := range(size).map(func(i): return "P%d" % i)
		for teams in [[1,2,1,2,1,2,1,2,1,2,1,2], [1,1,1,1,2,2,2,2,1,2,1,2], [2,2,1,2,2,1,1,2,1,1,2,1], [1,1,1,1,1,1,1,1,1,2,2,2]]:
			var seats: Array = teams if size == 12 else (range(size).map(func(_i): return 1) if mode == "infected" else range(size).map(func(_i): return 0))
			var first := []
			for me in [0, 1, size - 1]:
				Net.pending = [WebSocketPeer.new(), [me, names, mode, 0, 100, seats, 3, range(3, size), 0, range(size).map(func(_i): return 1)]]
				var net := Net.new(g)
				g.online = net
				net.place()
				var at := range(size).map(func(i): return g.actor.position if i == me else net.peer(i).body.position)
				check(closest(at) > 1.0, "%s %s me %d: %s" % [mode, seats, me, closest(at)])
				if size == 12:
					for i in size: check(at[i].x * (1 if seats[i] == 1 else -1) > 15.0, "%s wrong end %d" % [mode, i])
					check(g.team_spawns.allies_end == (1 if seats[me] == 1 else -1), "end")
				if first: check(range(size).all(func(i): return at[i].distance_to(first[i]) < 0.001), "%s differs for %d" % [mode, me])
				first = at
			print(mode, " ", seats, " closest ", closest(first))
			if size != 12: break
		g.online = null
		g.free()
	print("PASS STARTS" if fails == 0 else "FAIL %d" % fails)
	quit()
