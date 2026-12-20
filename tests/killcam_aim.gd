extends SceneTree
# What a victim and everybody else see in a killcam and the final killcam: the killer aims down the sights, as on their own screen.
const Net = preload("res://sunset/online_play.gd")
const C = preload("res://sunset/loadout.gd")
var g
var net
var left := 500000
var mine := [[0, 0, 0, 0, 0, 0, 0, 0, 156], 100, 0, 0, 0, 0, 0, true]
var theirs := [[], 100, 0, 0, 0, 0, 0, true]
var gun := 0
var seen := DisplayServer.get_name() != "headless"

func _initialize(): run.call_deferred()

func picture(called: String):
	if not seen: return
	for i in 3: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/aim_%s.png" % called)

func frame(events := [], phase := "play", winner := 0):
	left -= 45
	net.apply_frame(JSON.parse_string(JSON.stringify([phase, left, [mine, theirs], [0, 0, 0], [], events, winner])))

# Two seconds of somebody who runs, stops and aims, then shoots.
func aims(key: String, zoom: float):
	gun = net.weapons.find_custom(func(w): return w.key == key)
	for i in 60:
		var aim := clampf((i - 30) / 6.0, 0.0, 1.0)
		theirs[0] = [-900 + mini(i, 30) * 6, -50, -900, -1570 + i * 2, 20, 4 * roundi(aim * 100), 8 | int(aim > 0.0) | roundi(lerpf(75.0, zoom, aim) * 10) << 5, gun, 156]
		frame()
		for n in 11:
			g.record_time += 1.0 / 240
			net.animate(1, 1.0 / 240)
			g._record_killcam_frame()

func dies():
	mine[1] = 0
	mine[3] += 1
	theirs[2] += 1
	frame([[1, 1], [2, 1, 0, 0, false, gun]])
	g.death_timer = 0.0

func lives():
	mine[1] = 100
	mine[6] += 1
	frame()

func run():
	C.game_mode = "ffa"
	C.bot_count = 1
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 5: await physics_frame
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(), [0, ["Local", "Remote"], "ffa", 0, 30]]
	net = Net.new(g)
	g.online = net
	g.bots[0].bot_name = "Remote"
	g.prematch_active = false
	g.actor.position = Vector3(-4, -0.5, -9)
	mine[0] = [-400, -50, -900, 0, 0, 0, 8, 0, 156]
	for test in [["acr", 50.0, false], ["dsr50", 22.0, true]]:
		await aims(test[0], test[1])
		dies()
		g._begin_killcam()
		var ready := 0.0
		for i in 200:
			g._update_killcam(1.0 / 60)
			if g._span(g.kc_play_frames) - g.kc_cursor < 0.4:
				ready = g.kc_vm_ads
				break
		assert(ready > 0.99 and absf(g.cam.fov - test[1]) < 0.2, "%s %s" % [ready, g.cam.fov])
		assert(g.sniper_scope_overlay.visible == test[2] and g.kc_vm.visible != test[2])
		await process_frame
		await picture(test[0])
		lives()
		assert(not g.sniper_scope_overlay.visible)
	print("PASS killcam shows the sights and the scope")
	# The last kill, seen by somebody who is dead while it happens.
	await aims("acr", 50.0)
	dies()
	g._check_result(0.0)
	frame([], "end", 2)
	for i in 130:
		if g.finale.is_empty(): g._check_result(1.0 / 60)
	assert(not g.finale.is_empty() and g.finale.k == 0 and g.finale.views.size() > 30)
	var span: float = g._span(g.finale.frames)
	var till := 0
	while g.final_elapsed < span - 0.4 and till < 2000:
		g._play_final(1.0 / 60)
		till += 1
	assert(g.kc_vm_ads > 0.99 and absf(g.cam.fov - 50.0) < 0.2)
	# The arms have to be in the aiming pose in the picture, not only in the numbers.
	for i in 4: await process_frame
	var tracks: Array = g.kc_vm_ads_cache.up_tracks
	var clip: Animation = g.kc_vm_ads_cache.up_anim
	for t in tracks:
		if int(t.type) == Animation.TYPE_POSITION_3D:
			var want: Vector3 = clip.position_track_interpolate(t.track, clip.length)
			assert(g.kc_vm_ads_cache.skel.get_bone_pose_position(t.bone).distance_to(want) < 0.01, "the idle animation won")
			break
	await picture("final")
	print("PASS final killcam aims")
	print("PASS KILLCAM AIM")
	quit()
