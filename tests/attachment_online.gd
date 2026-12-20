extends SceneTree
# Attachments as other players see them: through the relay's checks, on their model, and in replays.
const Net = preload("res://sunset/online_play.gd")
const Round = preload("res://sunset/online_round.gd")
const C = preload("res://sunset/loadout.gd")
const Play = preload("res://sunset/attachment_play.gd")
const Parts = preload("res://sunset/attachments.gd")

func _initialize(): run.call_deferred()

func run():
	root.unfocusable = true
	C.game_mode = "ffa"
	C.bot_count = 1
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(), [0, ["Local", "Remote"], "ffa", 0, 30]]
	var net := Net.new(g)
	g.online = net
	var b = g.bots[0]
	b.bot_name = net.names[1]
	var relay := Round.new({"ids": [5, 6], "mode": "ffa", "level": 0}, {5: {"nickname": "Local", "ws": WebSocketPeer.new()}, 6: {"nickname": "Remote", "ws": WebSocketPeer.new()}}, 0)
	relay.loaded[6] = true
	var here := [[0,50,0,0,0,0,700 << 5,0,156],100,0,0,0,0,0,true]
	var checked := 0
	for gun in Parts.GUNS:
		var index: int = net.weapons.find_custom(func(w): return w.key == gun)
		var ids := Parts.available(gun)
		var sets := []
		for i in ids.size():
			sets.append([ids[i]])
			for j in range(i + 1, ids.size()):
				if Parts.conflict(gun, ids[i], ids[j]).is_empty(): sets.append([ids[i], ids[j]])
		for list in sets:
			for half in 4:
				var code := Play.pack(gun, list, half & 1, half & 2)
				var state := 1 | 1200 << 5
				# The relay must take the pose, or the player freezes for everyone else.
				relay.rows[1][0] = []
				relay.receive(6, JSON.stringify([0, relay.rows[1][6], 100, 50, 100, 0, 0, 0, state, index, Play.to_wire(156, code)]), 0)
				assert(relay.rows[1][0].size() == 9, "relay refused %s %s" % [gun, list])
				var pose: Array = JSON.parse_string(JSON.stringify(relay.rows[1][0]))
				Play.from_wire(pose)
				Play.from_wire(pose)
				assert(int(pose[8]) == 156 and int(pose[6]) & 0xffff == state and int(pose[6]) >> 16 == code)
				assert(Play.unpack(gun, code).fitted == list)
				checked += 1
	print("PASS relay carries ", checked, " combinations")
	for gun in Parts.GUNS:
		var index: int = net.weapons.find_custom(func(w): return w.key == gun)
		g._ensure_killcam_viewmodel(index, false, 0)
		for id in Parts.available(gun):
			var code := Play.pack(gun, [id], true, false)
			var pose := [100,50,100,0,0,0,1 | 700 << 5,index,Play.to_wire(156, code)]
			var frame := ["play",500000,[here.duplicate(true),[pose,100,0,0,0,0,0,true]],[0,0,0],[],[],0]
			var until := Time.get_ticks_msec() + 5000
			while Time.get_ticks_msec() < until:
				net.apply_frame(frame.duplicate(true))
				net.animate(1, 0.016)
				if net.equipped.get(1, {}).get("index", -1) == index + code * 10000: break
				await process_frame
			b.radar_ping = 0.0
			frame[5] = [[1,1]]
			net.apply_frame(frame.duplicate(true))
			assert(b.replay_gun == index and is_equal_approx(b.replay_eye, 1.56), gun)
			var worn: Dictionary = net.equipped.get(1, {})
			assert(worn.get("index", -1) == index + code * 10000, "%s %s never loaded" % [gun, id])
			if id in ["gl", "shotgun", "flamer", "reflex", "acog", "holo", "elbit", "hybrid", "thermal", "silencer", "grip", "hamr"] and gun + id != "pdw57grip":
				var parts: Array = worn.attach.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree() or b.body.visible == false)
				assert(parts.size() > 1, "%s %s missing on the other player" % [gun, id])
			if id == "akimbo": assert(worn.pair and worn.left.find_children("*", "MeshInstance3D", true, false).size() > 0, "no second gun")
			if id == "silencer": assert(worn.stats.silenced and b.radar_ping <= 0.0, "suppressed shots on the radar")
			elif id == "fmj": assert(b.radar_ping > 0.0, "normal shots off the radar")
			g._ensure_killcam_viewmodel(index, false, b.replay_bits >> 16 & 1023)
			assert(g.kc_vm_anim.has_animation("idle") and g.kc_vm_anim.has_animation("ads_up"), "%s %s replay" % [gun, id])
			if id in ["gl", "shotgun", "flamer", "silencer"]:
				assert(g.kc_vm.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.has_meta("attachment")), "%s %s replay parts" % [gun, id])
	print("PASS every attachment on other players and in replays")
	# A grenade fired by someone else.
	var kind: int = 3 + net.equipment.size()
	net.apply_frame(["play",500000,[here.duplicate(true),[[100,50,100,0,0,0,1,0,156],100,0,0,0,0,0,true]],[0,0,0],[],[[8,1,7,kind,100,150,100,0,0,0]],0])
	assert(net.props.size() == 1, "launcher round not shown")
	print("PASS launcher round of another player")
	g.free()
	quit()
