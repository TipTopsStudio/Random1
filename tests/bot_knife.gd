extends SceneTree
# A bot's knife: the swing shows, lands once and late enough to beat, and the killcam shows it too.
# godot [--headless] --script tests/bot_knife.gd [-- pictures]
const Net = preload("res://sunset/online_play.gd")
const C = preload("res://sunset/loadout.gd")
var g
var shots := false
var bot

func _initialize(): run.call_deferred()

func settle(seconds: float):
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until: await process_frame

func picture(name: String):
	if not shots: return
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image(); shot.resize(640, 360)
	shot.save_png("res://build/match/knife_%s.png" % name)

# Face to face on open ground.
func meet():
	var ahead: Vector3 = -g.actor.global_basis.z; ahead.y = 0
	bot.body.position = g.actor.position + ahead.normalized() * 1.5
	bot.body.rotation.y = g.actor.rotation.y + PI
	bot.body.velocity = Vector3.ZERO
	bot.body.reset_physics_interpolation()
	bot.target_bot = null
	bot.melee_wait = 0.0; bot.melee_timer = 0.0; bot.melee_hit = 0.0
	g.player_hp = 100

func run():
	shots = "pictures" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 3; C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g); current_scene = g
	g._begin_prematch(); g.prematch_timer = 0.01
	await settle(1.2)
	bot = g.bots.filter(func(b): return b.team != 1)[0]
	for b in g.bots: # nobody else joins in
		if b != bot:
			b.alive = false; b.respawn_timer = 1e9; b.body.hide(); b.body.collision_layer = 0
	for turn in 8: # spawns may face a fence
		var ahead: Vector3 = -g.actor.global_basis.z
		var from: Vector3 = g.actor.position + Vector3.UP
		if g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 3.0, 1)).is_empty(): break
		g.actor.rotate_y(PI / 4)
		await physics_frame
	# The bot's own brain decides to swing.
	meet()
	bot.ammo = 0; bot.reload_timer = 99.0
	var limit := Time.get_ticks_msec() + 6000
	while bot.melee_timer <= 0.0:
		meet()
		for i in 4: await physics_frame
		assert(Time.get_ticks_msec() < limit, "the bot never swings")
	print("PASS the bot decides to swing")
	# One swing, one hit, after the wind up.
	bot.melee_timer = 0.0
	meet()
	g._bot_swing(bot)
	var swung: float = g.record_time
	var n := 0; var hits := []; var moves := {}
	while g.record_time - swung < 0.95:
		await physics_frame
		moves[bot.torso_clip] = maxf(moves.get(bot.torso_clip, 0.0), bot.torso_time)
		var record: Dictionary = g.party_equipped[bot.slot]
		var sliding: bool = bot.melee_timer > 0.0
		if sliding and g.record_time - swung > 0.05:
			assert(record.blade.visible and not record.attach.visible, "no knife in the hand")
		if absf(g.record_time - swung - 0.33) < 0.03: print("at %.2f: %.2f m, faces %s, hit in %.2f" % [g.record_time - swung, bot.body.position.distance_to(g.actor.position), g._bot_faces(bot, g.actor.position), bot.melee_hit])
		if hits.is_empty() and g.player_hp < 100:
			hits.append(g.record_time - swung)
			assert(g.player_hp == 50)
		if n < 6 and g.record_time - swung >= n * 0.11:
			await picture("swing%d" % n); n += 1
	assert(hits.size() == 1 and hits[0] > 0.3 and hits[0] < 0.45, "hit at %s, bot %.2f m away, facing %s, target %s, time %.2f, alive %s" % [hits, bot.body.position.distance_to(g.actor.position), g._bot_faces(bot, g.actor.position), bot.target_bot, g.record_time - swung, bot.alive])
	assert(moves.keys().any(func(k): return k.begins_with("pt_melee")) and moves.get("pt_melee_left2right", 1.0) > 0.25, "no animation %s" % moves)
	assert(not g.party_equipped[bot.slot].blade.visible and g.party_equipped[bot.slot].attach.visible, "the gun comes back")
	assert(g.player_hp >= 50)
	print("PASS one hit %.2f s into the swing" % hits[0])
	# Both at once: yours is faster.
	for tactical in [false, true]:
		if tactical:
			C.secondary_weapon = "Desert Eagle"; C.secondary_attachments = ["tactical"]
			g._rebuild_guns(); g.active_weapon = 1; g.view_anim = g.deagle_anim
			await settle(0.3)
		bot.alive = true; bot.hp = 100; g._finish_bot_life(bot); bot.body.show(); bot.body.collision_layer = g.ENEMY_MASK
		await physics_frame
		meet()
		g.swapping = false; g.player_melee_cooldown = 0.0
		g._bot_swing(bot)
		g._start_player_melee()
		assert(g.player_melee_active)
		while g.player_melee_active: await physics_frame
		assert(not bot.alive and g.player_hp == 100, "you lost: bot %s, health %d" % [bot.alive, g.player_hp])
		await settle(0.3)
	print("PASS your knife beats a swing that starts together")
	# Step back and it misses.
	bot.alive = true; bot.hp = 100; g._finish_bot_life(bot); bot.body.show()
	await physics_frame
	meet(); g._bot_swing(bot)
	await settle(0.1)
	bot.body.position += (bot.body.position - g.actor.position).normalized() * 3.0
	await settle(0.5)
	assert(g.player_hp == 100, "hit from afar")
	print("PASS a swing out of reach misses")
	# Dying to it, then the killcam.
	meet(); g.player_hp = 50
	g._bot_swing(bot)
	limit = Time.get_ticks_msec() + 9000
	while not g.killcam_active:
		await process_frame
		assert(Time.get_ticks_msec() < limit, "no killcam")
	var seen := 0; n = 0
	while g.killcam_active and Time.get_ticks_msec() < limit:
		await process_frame
		if g.kc_knife:
			assert(g.knife_vm_node.visible and not g.kc_vm.visible)
			if seen % 8 == 2 and n < 4:
				await picture("killcam%d" % n); n += 1
			seen += 1
	assert(seen > 2, "the killcam shows no knife")
	await settle(0.4)
	assert(not g.knife_vm_node.visible)
	print("PASS killcam")
	g.free()
	await remote()
	print("PASS bot knife")
	quit()

# Another player's knife, from the pose the server passes on.
func remote():
	C.game_mode = "ffa"; C.bot_count = 1
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g); current_scene = g
	g.set_physics_process(false)
	Net.pending = [WebSocketPeer.new(), [0, ["Local", "Remote"], "ffa", 0, 30]]
	var net := Net.new(g)
	g.online = net
	var pose := [0, 0, 0, 0, 0, 0, 8, 1, 152]
	var row := [pose, 100, 0, 0, 0, 0, 0, true]
	net.apply_frame(["play", 500000, [row, row], [0, 0, 0], [], [], 0])
	var b = g.bots[0]
	var limit := Time.get_ticks_msec() + 8000
	while net.equipped.get(1, {}).get("index", -1) < 0:
		net.animate(1, 1.0 / 60); await process_frame
		assert(Time.get_ticks_msec() < limit)
	pose[6] = 8 + 6
	var starts := 0; var last := 0.0
	for i in 60:
		if i == 35: pose[6] = 8
		net.animate(1, 1.0 / 60)
		if b.melee_timer > last: starts += 1
		last = b.melee_timer
		if i == 20:
			assert(net.equipped[1].blade.visible and not net.equipped[1].attach.visible and b.torso_clip == "pt_melee_left2right" and b.torso_time > 0.1)
			g._record_killcam_frame()
			assert((int(g.kc_frames.back().bots[0].bits) & 6) == 6)
	assert(starts == 1 and not net.equipped[1].blade.visible and net.equipped[1].attach.visible and b.torso_clip.is_empty())
	g.online = null
	g.free()
	print("PASS knives of other players")
