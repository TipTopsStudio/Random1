extends SceneTree
# How often bots hit. "play" lets twelve bots fight for a minute of game time, otherwise one bot shoots at the player from
# several distances, at somebody who stands and somebody who runs sideways.
const C = preload("res://sunset/loadout.gd")
const SPREAD := [5.2, 3.2, 1.8, 1.2] # bo2_bots.gsc
var g

func _initialize(): run.call_deferred()

func rate(rank: int, dist: float, speed: float) -> float:
	var b = g.bots[0]
	b.ads = true
	b.crouch = false
	b.spread_deg = SPREAD[rank]
	var hits := 0
	var shots := 0
	var victim = g.bots[1]
	for spray in 70:
		victim.body.position = Vector3(300, 50, 0)
		victim.body.velocity = Vector3(speed, 0, 0)
		b.body.position = Vector3(300, 50, dist)
		b.target_bot = victim
		if b.get("aim_time") != null: b.aim_time = 0.0
		for shot in 8:
			victim.body.velocity = Vector3(speed if spray % 2 else -speed, 0, 0)
			victim.body.move_and_slide()
			victim.body.position = Vector3(300, 50, 0)
			victim.body.force_update_transform()
			if b.get("aim_time") != null: b.aim_time += 0.1
			victim.hp = 100000
			victim.alive = true
			victim.body.collision_layer = g.ENEMY_MASK
			b.ammo = 30
			g._bot_fire_raycast(b, 0)
			shots += 1
			hits += int(victim.hp < 100000)
		if spray % 10 == 0: await physics_frame
	return hits * 100.0 / shots

var got := [{}, {}, {}, {}]

func note(rank: int, dist: float, speed: float) -> int:
	var r := roundi(await rate(rank, dist, speed))
	got[rank]["%d %d" % [dist, speed]] = r
	return r

func run():
	var play := "play" in OS.get_cmdline_user_args()
	C.game_mode = "tdm"
	C.bot_count = 11
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 8: await physics_frame
	g.prematch_active = false
	if play:
		g._set_bot_difficulty(1)
		var fired := 0
		var landed := 0
		var ammo := {}
		var hp := {}
		var start: float = Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 60000:
			await physics_frame
			g.player_hp = 100
			for b in g.bots:
				if b.ammo < ammo.get(b.slot, b.ammo): fired += 1
				if b.hp < hp.get(b.slot, b.hp): landed += 1
				ammo[b.slot] = b.ammo
				hp[b.slot] = b.hp
		print("MEASURE one minute: shots ", fired, " hits on bots ", landed, " score ", g.allies_score, " ", g.axis_score)
		quit()
		return
	g.set_physics_process(false)
	for b in g.bots: b.hp = 100
	g.bots[0].team = 1
	g.bots[1].team = 2
	g.bots[0].weapon = "m4a1" if C.get_weapon_def("m4a1") else g.bots[0].weapon
	# The chosen difficulty reaches the bots' aim.
	g.set_physics_process(true)
	for rank in [3, 0, 1]:
		g._set_bot_difficulty(rank)
		for i in 60: await physics_frame
		for b in g.bots: assert(not b.alive or is_equal_approx(b.spread_deg, SPREAD[rank]), "%d %f" % [rank, b.spread_deg])
	g.set_physics_process(false)
	# Somebody who lies down is hit too, by a bot who stands, also another player with the hitbox of a prone body.
	var body: CollisionShape3D = g.bots[1].body.get_child(0)
	var upright: float = body.shape.height
	body.shape.height = 0.56
	body.position.y = 0.28
	g.bots[1].crouch = true
	for d in [4.0, 10.0, 20.0]:
		var low := roundi(await rate(1, d, 0.0))
		print("MEASURE prone at %dm %d%%" % [d, low])
		assert(low >= {4.0: 35, 10.0: 18, 20.0: 8}[d], "lying down makes them miss: %d" % low)
	body.shape.height = upright
	body.position.y = upright * 0.5
	g.bots[1].crouch = false
	# The same for the player on this computer, lying, crouching and standing.
	var seen := {}
	for stance in [g.Stance.PRONE, g.Stance.CROUCH, g.Stance.STAND]:
		g.stance = stance
		for i in 240: g.move_player(1.0 / 60.0, Vector3.ZERO, false)
		var b = g.bots[0]
		b.team = 2
		b.target_bot = null
		b.crouch = false
		b.spread_deg = SPREAD[1]
		g.actor.position = Vector3(300, 50, 0)
		g.actor.velocity = Vector3.ZERO
		g.actor.force_update_transform()
		b.body.position = Vector3(300, 50, 10)
		await physics_frame
		await physics_frame
		var hits := 0
		for shot in 560:
			if shot % 8 == 0: b.aim_time = 0.0
			b.aim_time += 0.1
			b.ammo = 30
			g.player_dead = false
			g.player_hp = 100000
			g._bot_fire_raycast(b, 0)
			hits += int(g.player_hp < 100000)
		seen[stance] = hits * 100.0 / 560.0
		print("MEASURE player stance %d eye %.2f hit %d%%" % [stance, g.eye_height, seen[stance]])
		g.actor.transform = g.spawn
	assert(seen[g.Stance.PRONE] >= 18.0 and seen[g.Stance.PRONE] < seen[g.Stance.STAND] + 5.0, str(seen))
	g.bots[0].team = 1
	for rank in 4:
		var line := "MEASURE rank %d" % rank
		for d in [4.0, 10.0, 20.0, 32.0]:
			line += "   %dm still %d%% running %d%%" % [d, await note(rank, d, 0.0), await note(rank, d, 6.0)]
		print(line)
	# Easier with every step down, harder to hit on the move, and Regular misses more than it hits beyond a few metres.
	for k in got[1]:
		assert(got[0][k] < got[2][k] + 3.0 and got[1][k] < got[3][k] + 3.0, k)
	for rank in 4: assert(got[rank]["10 6"] < got[rank]["10 0"])
	assert(got[1]["10 0"] in range(20, 56) and got[1]["10 6"] < 30, str(got[1]))
	print("PASS BOT AIM")
	quit()
