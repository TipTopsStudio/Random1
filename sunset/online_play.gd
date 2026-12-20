extends RefCounted

const Config = preload("res://sunset/loadout.gd")
const Attach = preload("res://sunset/attachment_play.gd")
const Camo = preload("res://sunset/camo.gd")
static var pending := []
var socket: WebSocketPeer
var g
var me: int
var names: Array
var peers := []
var targets := {}
var lives := []
var phase := "load"
var sent_ready := false
var frames := 0
var next_send := 0
var last_rx := 0
var remaining := 0
var view_clock := 0.0
const ChamberView = preload("res://sunset/chamber_view.gd")
var applying := false
var leaving := false
var weapons := Config.PRIMARY_WEAPONS + Config.SECONDARY_WEAPONS
var latest := []
var flags := []

var player_team := 1
var team_map: Array = []
var ai := [] # seats played by the computer
var driver := 0 # the seat whose computer moves them
const Career = preload("res://sunset/career.gd")
var career: Career
var find_game := false
var with_bots := false

func is_bot_host() -> bool:
	return me == driver and not ai.is_empty()

func is_bot_slot(slot: int) -> bool:
	return slot >= 0 and slot < peers.size() and ai.has(peers[slot])

func bot_damage(attacker_slot: int, victim_slot: int, amount: int, head: bool, melee := false, projectile := "") -> void:
	if not is_bot_host(): return
	var ai: int = peers[attacker_slot]
	var v: int = me if victim_slot < 0 else peers[victim_slot]
	var source := Config.Party.MELEE if melee else 0
	if not projectile.is_empty() and not melee:
		source = weapons.find_custom(func(w):return w.key==projectile)+2
	send([14, ai, v, lives[v], amount, int(head), source])

func _init(game):
	g=game
	socket=pending[0]
	var setup: Array=pending[1]
	find_game = pending.size() > 2 and pending[2] == "find_game"
	with_bots = pending.size() > 3 and pending[3]
	if find_game:
		career = Career.new()
	pending.clear()
	me=int(setup[0])
	names=setup[1]
	g.game_mode=setup[2]
	g.score_limit=int(setup[4])
	g.bots_enabled=true
	g.match_time_left=600.0
	if setup.size() >= 6 and setup[5] is Array and setup[5].size() == names.size():
		team_map = setup[5]
	else:
		team_map = []
		for k in names.size():
			team_map.append(k % 2 + 1)
	if setup.size() >= 9 and setup[7] is Array:
		ai = setup[7].map(func(i): return int(i))
		driver = int(setup[8])
	elif setup.size() >= 7 and int(setup[6]) >= 0:
		ai = range(int(setup[6]),names.size())
	if setup.size() >= 10: take_ranks(setup[9])
	g.kit_seed = int(setup[10]) if setup.size() >= 11 else hash(names)
	player_team = int(team_map[me])
	for i in names.size():
		lives.append(0)
		if i!=me: peers.append(i)
	last_rx=Time.get_ticks_msec()

func teams() -> Array[int]:
	var result: Array[int]=[]
	for i in peers:
		result.append(0 if g.game_mode in Config.Party.SOLO else relative(int(team_map[i])))
	return result

var ranks := [] # seat -> prestige * 100 + level

func take_ranks(list) -> void:
	ranks = list.map(func(n): return int(n) if n is float or n is int else 0) if list is Array else []

func rank_of(slot: int) -> int:
	var seat: int = peers[slot] if slot < peers.size() else -1
	return ranks[seat] if seat in range(ranks.size()) and not ai.has(seat) else 0

func relative(t: int) -> int:
	return t if player_team==1 or t==0 else 3-t

var told_rank: int = Config.Progress.rank()

func tell_rank() -> void:
	if Config.Progress.rank()==told_rank or not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	told_rank=Config.Progress.rank()
	socket.send_text("RANK %d" % told_rank)

# The connection stays open behind the killcam and the results. What the lobby says meanwhile is for its screen.
var lobby_mail := []

func after_match() -> void:
	if not socket: return
	socket.poll()
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		socket=null
		return
	tell_rank()
	var now:=Time.get_ticks_msec()
	if now>=next_send:
		next_send=now+3000
		socket.send_text("ping")
	while socket.get_available_packet_count():
		var raw:=socket.get_packet().get_string_from_utf8()
		if raw.begins_with("seats "): seat_ranks(JSON.parse_string(raw.substr(6)))
		elif raw.begins_with("start "): lobby_mail.append(raw)
		elif raw.begins_with("[") and not raw.begins_with("[\""):
			lobby_mail=lobby_mail.filter(func(m): return m.begins_with("start "))
			lobby_mail.push_front(raw)

func seat_ranks(data) -> void:
	if data is Array and data.size()==4: take_ranks(data[3])
	g.board.queue_redraw()

# Back to the menu with everybody else.
func keep_lobby() -> void:
	if find_game:
		preload("res://sunset/find_game.gd").again={"mode":g.game_mode,"bots":with_bots,"socket":socket,"mail":lobby_mail}
	else:
		g.get_node("/root/FriendsService").come_back(socket,lobby_mail)
	socket=null

# The killcam was skipped or is over. The server need not wait any longer.
func ask_respawn() -> void:
	if phase=="play": send([15,lives[me]])

func close():
	if socket: socket.close()
	socket=null

func leave():
	if leaving: return
	leaving=true
	close()
	g.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	g.get_tree().change_scene_to_file.call_deferred("res://sunset/main_menu.tscn")

func send(payload: Array):
	if not applying and phase=="play" and socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(payload))

func damage(slot: int,amount: int,head: bool,kind: int,projectile := ""):
	var v: int=me if slot<0 else peers[slot]
	if not projectile.is_empty():
		var cause: int = Config.Party.CAUSES.find(projectile)
		# The server takes 2 off, also one from before these numbers.
		kind = 2 + (Config.Party.FIRST_CAUSE - cause if cause >= 0 else weapons.find_custom(func(w):return w.key==projectile))
	send([2,lives[me],v,lives[v],amount,int(head),kind])

func effect(kind: int,pos: Vector3,normal:=Vector3.ZERO):
	send([kind,lives[me],roundi(pos.x*100),roundi(pos.y*100),roundi(pos.z*100),roundi(normal.x*100),roundi(normal.y*100),roundi(normal.z*100)])

# Everybody stands on a spot of their own. Every computer works out the same list, and the one with the bots puts them there too.
func place():
	if g.team_spawns: g.team_spawns.allies_end = 1 if player_team==1 else -1 # teams are seen from this player
	for side in ([0] if Config.Party.sideless(g.game_mode) else [1,2]):
		var seats := range(names.size()).filter(func(i): return side==0 or int(team_map[i])==side)
		var spots := _apart(seats.size()) if side==0 else g.team_spawns.grid(side,seats.size()) as Array
		for k in mini(seats.size(),spots.size()): g._put_at_start(peer(seats[k]),spots[k])
	g.actor.velocity=Vector3.ZERO

# Without teams they begin as far from each other as the map allows.
func _apart(people: int) -> Array:
	var valid: Array = g.ffa_spawns.filter(func(p): return p.valid)
	valid.sort_custom(func(a,b):return a.pos<b.pos)
	var chosen := []
	while chosen.size()<people and valid:
		var best := -1.0
		var index := 0
		for j in valid.size():
			var dist := INF
			for point in chosen: dist=minf(dist,point.pos.distance_squared_to(valid[j].pos))
			if dist>best:
				best=dist
				index=j
		chosen.append(valid.pop_at(index))
	return chosen

func send_pose() -> void:
	if not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	var p: Vector3=g.actor.position
	var camo:=Config.camo_index(g._carry(g.active_weapon).camo)
	# Sprinting and reloading at once means the knife.
	var knife: bool=g.player_melee_active and g.player_melee_phase!="pullout"
	var bits:=int(g.ads_held)+2*int(knife or (g.sprinting and not g.reloading))+4*int(knife or g.reloading)+8*int(g.actor.is_on_floor())
	# Upper bits preserve first-person FOV, including scope zoom.
	bits |= clampi(roundi(g.cam.fov * 10),1,1500) << 5
	var key: String=g.slot_defs[g.active_weapon].key
	var gun:=weapons.find_custom(func(w):return w.key==key)
	socket.send_text(JSON.stringify([0,lives[me],roundi(p.x*100),roundi(p.y*100),roundi(p.z*100),roundi((g.actor.rotation.y+g.viewkick.y)*1000),Attach.CAMO_STEP*camo+roundi(clampf(g.pitch+g.viewkick.x,-1.42,1.42)*1000),g.stance+4*roundi(100*g.shown_aim()),bits,gun,Attach.to_wire(roundi(g.eye_height*100),g.attach.code(g.active_weapon))]))

func tick(delta: float) -> bool:
	if leaving: return false
	# Once the server locks the result, finish playback on the local clock.
	if phase == "end":
		after_match()
		return true
	var now:=Time.get_ticks_msec()
	socket.poll()
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN or now-last_rx>18000:
		leave()
		return false
	frames+=1
	if frames==6:
		place()
		socket.send_text("loaded")
		sent_ready=true
	while socket.get_available_packet_count():
		var raw:=socket.get_packet().get_string_from_utf8()
		if raw.begins_with("seats "):
			seat_players(JSON.parse_string(raw.substr(6)))
			continue
		if not raw.begins_with("["): continue
		var frame=JSON.parse_string(raw)
		if not frame is Array or frame.size()!=7 or not frame[2] is Array or frame[2].size()!=names.size(): continue
		last_rx=now
		apply_frame(frame)
	if phase=="end": return true
	tell_rank()
	if now>=next_send and sent_ready:
		next_send=now+40
		if g.player_dead or g.killcam_active:
			socket.send_text("ping")
		else:
			send_pose()
		if g.game_mode=="chamber" and not g.player_dead:
			send(ChamberView.sample(g,lives[me]))
		if phase=="play":
			if not g._eliminated(): send_props()
			if is_bot_host():
				for b in g.bots:
					if not is_bot_slot(b.slot) or not b.alive: continue
					var bi: int = peers[b.slot]
					var bp: Vector3 = b.body.position * 100.0
					var bbits := int(b.ads) + 8 + 6 * int(b.melee_timer > 0.0)
					var bstance := int(b.crouch)+4*roundi(100*b.aim)
					send([12, bi, roundi(bp.x), roundi(bp.y), roundi(bp.z), roundi(b.body.rotation.y * 1000.0), Attach.CAMO_STEP*(b.replay_bits>>26&31)+roundi(b.aim_pitch * 1000.0), bstance, bbits, b.replay_gun, Attach.to_wire(156 if not b.crouch else 118,b.replay_bits>>16&1023)])
	tick_fx(now,delta)
	for i in targets:
		animate(i,delta)
	if phase=="load":
		g.prematch_timer=16.0
		if g.prematch_hud_num: g.prematch_hud_num.text="..."
	elif phase=="warmup":
		g.prematch_timer=maxf(0.1,remaining*0.001)
	elif g.prematch_active:
		g.prematch_timer=0.0
	return true

# Somebody took over from a bot, or a bot filled in for somebody who left.
func seat_players(data) -> void:
	if not data is Array or data.size() not in [3,4] or not data[0] is Array or data[0].size()!=names.size() or not data[1] is Array: return
	var before := names
	var were := ai
	var was_host := is_bot_host()
	names = data[0].map(func(n): return str(n).left(24))
	ai = data[1].map(func(i): return int(i)).filter(func(i): return i in range(names.size()))
	driver = int(data[2])
	if data.size()==4: take_ranks(data[3])
	for b in g.bots:
		var seat: int = peers[b.slot]
		var turned: bool = ai.has(seat)!=were.has(seat)
		b.bot_name = names[seat]
		if b.nametag: b.nametag.text = "▼ "+b.bot_name
		if turned:
			g.perks.forget(b.slot)
			g.tally.forget(b.slot,seat)
			g.gear.forget(b.slot)
			g.streaks.forget(b.slot)
			b.hand = {}
			if not ai.has(seat): b.kit = {}
			elif Config.Party.classes(g.game_mode): g._give_class(b,seat)
			g._push_killfeed("%s joined the match" % names[seat] if were.has(seat) else "%s left the match" % before[seat],Color("ffda89"))
		var mine: bool = ai.has(seat) and is_bot_host()
		if mine == (were.has(seat) and was_host): continue
		drop_gun(g.party_equipped,b.slot,b)
		drop_gun(equipped,seat,b)
		targets.erase(seat)
		if not mine: continue
		# This computer moves the bot from here on.
		var shape: CollisionShape3D = b.body.get_child(0)
		shape.shape.height = 1.72
		shape.position.y = 0.86
		b.crouch = false
		b.knife_out = false
		b.torso_clip = ""
		b.prev_pos = b.body.position
		b.body.velocity = Vector3.ZERO
		b.nav_repath_timer = 0.0
		b.burst_left = 0
		b.reload_timer = 0.0
		if Config.Party.classes(g.game_mode):
			if turned: g._arm_bot(b)
			else: b.weapon = weapons[b.replay_gun].key
		if g.game_mode != "chamber": b.ammo = g._bot_clip(b)

	if g.infection: g.infection.regroup()

# The next gun starts from an empty hand.
static func drop_gun(store: Dictionary, key: int, b) -> void:
	if not store.has(key): return
	var record: Dictionary = store[key]
	store.erase(key)
	for part in ["attach","left","blade"]:
		if record.has(part): record[part].free()
	for mesh in record.baked: mesh.show()
	if b.sound and record.has("volume"): b.sound.volume_db = record.volume

func peer(i: int):
	return null if i==me else g.bots[peers.find(i)]

func apply_frame(frame: Array):
	applying=true
	phase=frame[0]
	var passed := (remaining-int(frame[1]))*0.001
	# Packets arrive in bunches. The server's clock says when each one was sent.
	view_clock += passed
	if passed<0 or absf(view_clock-g.record_time)>0.25: view_clock=g.record_time
	view_clock = lerpf(view_clock,g.record_time,0.08)
	remaining=int(frame[1])
	latest=frame[2]
	for row in latest:
		if row[0].size()==9: Attach.from_wire(row[0])
	if career:
		career.observe(frame,me,me+1 if g.game_mode in Config.Party.SOLO else player_team,weapons)
	flags=frame[4]
	if g.infection: g.infection.from_server(frame)
	if phase=="play": g.match_time_left=maxf(0,remaining*0.001)
	g.allies_score=int(frame[3][player_team])
	g.axis_score=int(frame[3][3-player_team])
	for i in names.size():
		var row: Array=latest[i]
		var respawn: bool=int(row[6])!=lives[i]
		lives[i]=int(row[6])
		if i==me:
			if respawn: g._end_killcam_and_respawn()
			g.player_hp=int(row[1])
			g.player_kills=int(row[2])
			g.player_deaths=int(row[3])
			g.player_score=int(row[4])
			g.player_caps=int(row[5])
			continue
		var b=peer(i)
		b.kills=int(row[2])
		b.deaths=int(row[3])
		b.points=int(row[4])
		b.caps=int(row[5])
		if g.game_mode=="chamber" and row.size()>=10 and (respawn or not is_bot_slot(b.slot) or not is_bot_host()):
			b.ammo=int(row[8])
		var was_alive: bool = b.alive
		b.hp=int(row[1])
		var host_ai := is_bot_host() and ai.has(i)
		var placed: bool = row[0].size()==9
		b.alive=b.hp>0 and row[7] and (host_ai or placed)
		if was_alive and not b.alive: g._detach_bolts(b)
		if respawn or (b.alive and not was_alive):
			g._finish_bot_life(b)
			if host_ai: g._respawn_online_bot(b)
		b.body.collision_layer=g.ENEMY_MASK if b.alive else 0
		if b.nametag: b.nametag.visible=b.alive and not g.killcam_active
		if host_ai:
			b.body.visible = row[7] and (b.alive or b.hp<=0)
			continue
		if not row[7] or not placed:
			b.body.hide()
			targets.erase(i)
			continue
		var pose: Array=row[0]
		if pose.size() != 9: continue
		var weapon_id := int(pose[7])
		if weapon_id >= 0 and weapon_id < weapons.size():
			b.replay_gun = weapon_id
		b.replay_bits = int(pose[6])
		b.replay_eye = clampf(float(pose[8])*0.01,0.35,1.8)
		var pos:=Vector3(pose[0],pose[1],pose[2])*0.01
		# Dead rows still contain the last standing pose. Leave the ragdoll alone.
		if b.alive and (not targets.has(i) or respawn or b.body.position.distance_to(pos)>4):
			b.body.position=pos
			b.body.rotation.y=pose[3]*0.001
			b.body.reset_physics_interpolation()
			b.current_anim=""
		b.body.show()
		targets[i]=[pos,pose]
		if b.alive: g.keep_view(b.slot,pose,view_clock,respawn)
	for e in frame[5]:
		event(e)
	g.tally.after_frame(latest)
	if phase=="end" and g.match_winner.is_empty():
		if g.picker.visible: g.picker.hide()
		g.pause_root.hide()
		var win:=int(frame[6])
		if g.game_mode in Config.Party.SOLO:
			g.match_winner = "draw" if win == 0 else ("you" if win == me + 1 else names[win - 1])
		else:
			g.match_winner = "draw" if win == 0 else ("allies" if win == player_team else "axis")
		if g.killcam_active:
			g._end_killcam_and_respawn()
		g._check_result(0.0)
	applying=false

func animate(i: int,delta: float):
	var b=peer(i)
	if not b.alive:
		if b.ragdoll_active:
			g._update_bot_ragdoll(b, delta)
		return
	if is_bot_host() and ai.has(i): return
	b.muzzle_timer=maxf(0,b.muzzle_timer-delta)
	if b.muzzle_timer<=0: b.muzzle.light_energy=0
	var pose: Array=targets[i][1]
	var body: CharacterBody3D=b.body
	var pos: Vector3=targets[i][0]
	var blend:=1.0-exp(-24.0*delta)
	body.velocity=(pos-body.position)*20
	body.position=body.position.lerp(pos,blend)
	body.rotation.y=lerp_angle(body.rotation.y,pose[3]*0.001,blend)
	b.aim_pitch=lerp_angle(b.aim_pitch,pose[4]*0.001,blend)
	var stance:=int(pose[5])
	var bits:=int(pose[6])
	equip(i,b,int(pose[7]),bits>>26&31,bits>>16&1023)
	b.crouch=stance!=0
	b.ads=(bits&1)!=0
	var knife:=(bits&6)==6
	if knife: bits&=~6
	g.perks.remote_steps(b,(bits&2)!=0,(bits&8)!=0)
	if knife and not b.knife_out:
		b.melee_timer=g.BOT_SWING
		g._swing_effects(b)
	b.knife_out=knife
	b.melee_timer=maxf(0,b.melee_timer-delta)
	if b.melee_timer>0: g._swing_torso(b,delta)
	elif b.torso_clip.begins_with("pt_melee"): b.torso_clip=""
	draw_knife(equipped.get(i,{}),b,b.melee_timer>0)
	var shape: CollisionShape3D=body.get_child(0)
	var height:=clampf(pose[8]*0.01+0.18,0.55,1.74)
	if absf(shape.position.y-height*0.5)>0.005:
		shape.shape.height=height
		shape.position.y=height*0.5
		if b.nametag: b.nametag.position.y=height+0.36
	b.shoot_timer=maxf(0,b.shoot_timer-delta)
	if b.anim:
		var anim: String=g._pick_body_anim(body.global_basis.inverse()*body.velocity,stance,(bits&2)!=0,b.ads,b.shoot_timer>0,(bits&4)!=0,(bits&8)!=0,int(pose[7])>=Config.PRIMARY_WEAPONS.size())
		if equipped.get(i,{}).get("pair",false): anim=g.PAIR_POSES.get(anim,anim)
		b.prone_blend_left = g._play_body_pose(b.anim,anim,b.prone_blend_left,delta,0.12)
		b.current_anim = b.anim.current_animation

func event(e: Array):
	var i:=int(e[1])
	var b=peer(i)
	match int(e[0]):
		1:
			if b:
				b.shoot_timer=0.12
				var shots: Dictionary=equipped.get(i,{}).get("stats",{})
				# A suppressed rifle shows no flash and stays off the radar.
				if not shots.get("silenced",false):
					b.muzzle_timer=0.05
					b.muzzle.light_energy=3.5
					b.radar_ping = 2.2
					b.radar_ping_pos = b.body.position
				if not shots.has("flame") or not b.sound.playing: b.sound.play()
				var b_eye: Vector3 = b.body.position + Vector3.UP * b.replay_eye
				var direction := -Basis.from_euler(Vector3(b.aim_pitch,b.body.rotation.y,0)).z
				var pose: Array = latest[i][0]
				if pose.size()==9:
					b_eye = Vector3(pose[0],pose[1],pose[2])*0.01 + Vector3.UP*b.replay_eye
					direction = -Basis.from_euler(Vector3(pose[4]*0.001,pose[3]*0.001,0)).z
				if shots.has("flame"): g.attach.spray(b_eye+direction*0.8-Vector3.UP*0.15,direction,Attach.FLAME_REACH)
				g.kc_pending_shots.append({"bot_slot": b.slot, "start": b_eye, "end": b_eye + direction * 18.0, "hit_player": false})
		2:
			var v:=int(e[2])
			var target=peer(v)
			var lethal:=int(e[3])==0
			var gun: int=int(latest[i][0][7]) if latest[i][0].size()==9 else -1
			if lethal and g.drops.enabled():
				g.drops.from_row(v,latest[v],weapons)
			if lethal and b and e.size()>5 and int(e[5]) in range(weapons.size()):
				gun = int(e[5])
				b.replay_gun = gun
			var label: String=weapons[gun].name if gun in range(weapons.size()) else "Weapon"
			if e.size()>5 and int(e[5])==Config.Party.MELEE: label="MELEE"
			if e.size()>5 and int(e[5])==Config.Party.THROW: label="Throwing Knife"
			if e.size()>5 and Config.Party.FIRST_CAUSE-int(e[5]) in range(Config.Party.CAUSES.size()): label=Config.Party.CAUSE_NAMES[Config.Party.FIRST_CAUSE-int(e[5])]
			if v==me:
				g.player_hurt_timer=0.5
				if b:
					g._trigger_damage_indicator(b.body.position)
					for n in range(g.kc_pending_shots.size()-1,-1,-1):
						if g.kc_pending_shots[n].bot_slot == b.slot:
							g.kc_pending_shots[n].hit_player = true
							break
				if lethal: g._start_player_death(b,label,e[4])
			elif target:
				g._spawn_blood_burst(target.body.position+Vector3.UP*(1.55 if e[4] else 1.0),Vector3.UP,e[4],lethal)
				if lethal:
					if g.drops.enabled():
						empty_hands((g.party_equipped.get(target.slot,{}) if is_bot_host() and ai.has(v) else equipped.get(v,{})))
						if is_bot_slot(target.slot): g._arm_bot(target)
					if g._are_enemies(1, target.team):
						g._spawn_scavenger_pack(target.body.position,target)
					var kpos: Vector3 = g.actor.position if i == me else (b.body.position if b != null else target.body.position + Vector3.BACK)
					var imp: Vector3 = (target.body.position - kpos)
					imp.y = 0.0
					imp = imp.normalized() if imp.length_squared() > 0.01 else Vector3.BACK
					target.ragdoll_active = true
					target.ragdoll_time = 0.0
					target.ragdoll_dir = imp
					target.ragdoll_vel = imp * (4.6 if e[4] else 3.6) + Vector3(0.0, randf_range(1.6, 2.6), 0.0)
					target.ragdoll_spin = randf_range(-4.2, 4.2)
					if target.skel != null:
						if target.fall_pose == null:
							target.fall_pose = preload("res://sunset/fall_pose.gd").new()
							target.skel.add_child(target.fall_pose)
						target.fall_pose.elapsed = 0.0
						target.fall_pose.headshot = bool(e[4])
						target.fall_pose.seed_value = randf_range(-1.0, 1.0)
						target.fall_pose.active = true
					if target.anim and target.anim.has_animation("death"):
						target.anim.play("death", 0.08)
			var by_gun := int(e[5]) if e.size()>5 else -1
			g.tally.hit_online(i,v,by_gun)
			if target and i==me: g.perks.hit_by_player(target,1,Config.Party.cause(by_gun,weapons))
			if target and lethal: g.perks.bot_died(target,i==me)
			if i==me and v!=me:
				g.hitmarker_timer=0.22
				g.hitmarker_max_t=0.22
				g.hitmarker.modulate=Color.RED if lethal else Color.WHITE
				g._play_sound("cod_hitmarker",-10.0)
				if lethal:
					g.score_popup_label.text="+150  HEADSHOT" if e[4] else "+100"
					g.score_popup_timer=1.4
					var source := int(e[5]) if e.size() > 5 else -1
					var gun_kill: bool = source >= 0 and source < weapons.size() and not g.FLIGHT_SCENES.has(weapons[source].key)
					var used: String = weapons[source].key if source in range(weapons.size()) else ""
					var by_streak: bool = Config.Party.cause(source,weapons) in Config.Party.STREAKS
					g.tally.killed(target,used,bool(e[4]),g.tally.one_shot_online(v,used),by_streak)
					g._on_player_killstreak_progress(e[4],gun_kill,by_streak)
					if g.infection:
						g.score_popup_label.text="+100   •   INFECTED" if g.infection.is_ill(null) else "+100"
					elif g.game_mode=="chamber":
						g.score_popup_label.text="+10   •   +1 ROUND"
					elif g.game_mode=="sticks":
						g.score_popup_label.text="+5   BANKRUPT" if source==Config.Party.THROW else "+10"
					elif g.game_mode=="gun":
						g.score_popup_label.text="DEMOTION" if source==Config.Party.MELEE else "WEAPON ADVANCED"
			if lethal:
				if g.game_mode=="chamber" and i!=v and (i==me or (is_bot_host() and ai.has(i))):
					g._award_round(b)
				g._save_elimination(null if i == me else b, null if v == me else target)
				var with: String = Config.Party.cause(int(e[5]) if e.size()>5 else gun,weapons)
				g.killfeed.kill([] if i==v else g._feed_name(b,i==me),g._feed_name(target,v==me),with,bool(e[4]))
		3: g._shatter_window(int(e[2]))
		4: g._damage_car(int(e[2]),float(e[3]))
		8:
			if i!=me:
				if int(e[3])>=g.hands.HAND: g.hands.receive(i,e)
				elif int(e[3])>=g.streaks.LIGHTNING: g.streaks.receive(i,e)
				elif int(e[3])>=g.gear.BROKEN: g.gear.receive(i,e)
				elif int(e[3])>=g.perks.STATE: g.perks.receive(i,e)
				elif int(e[3])>=g.drops.TAKEN: g.drops.receive(e,weapons)
				else: receive_prop(i,e)
		7,9,10,11:
			if i!=me: tactical(int(e[0]),Vector3(e[2],e[3],e[4])*0.01,i)
		5,6:
			if i==me: return
			var pos:=Vector3(e[2],e[3],e[4])*0.01
			var normal:=Vector3(e[5],e[6],e[7]).normalized()
			if int(e[0])==5:
				g.tally.boom(pos)
				# Explosion events reuse the unused normal field for the blast type.
				var kind := "crossbow" if normal.x > 0.9 else ("rpg7" if normal.y > 0.9 else "grenade")
				g._blast_visual(pos,kind)
				g._play_destruction("mw3_equip_explode",pos,-8.0,40.0,4.0)
			elif normal.length_squared()>0.9:
				g._spawn_bullet_hole(pos,normal,null)

# Remote weapon meshes use the same bone and unit conversion as the local third person model.
var equipped := {}
var equipment := Config.LETHAL_EQUIPMENT + Config.TACTICAL_EQUIPMENT
var props := {}
var smoke := []
var uid := 0

func equip(i: int, b, gun: int, camo: int, code := 0):
	equip_model(g,equipped,i,b,gun,camo,weapons,code)

# The AN-94 that is part of the operator model.
static func baked_gun(body: Node) -> Array[MeshInstance3D]:
	var baked: Array[MeshInstance3D]=[]
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or mesh.mesh.get_surface_count()==0: continue
		var mat: Material=mesh.mesh.surface_get_material(0)
		if "world_mag" in mesh.name.to_lower() or (mat and "an94" in mat.resource_name.to_lower()):
			baked.append(mesh)
	return baked

# The weapon has fallen. It returns to the hands with the next life.
static func empty_hands(record: Dictionary):
	if record.is_empty(): return
	if record.has("blade"): record.blade.hide()
	record.knife=false
	record.empty=true
	record.attach.hide()
	if record.has("left"): record.left.hide()
	for mesh in record.baked: mesh.hide()

# How the left hand holds it, as in the first person knife.
const KNIFE_GRIP := Transform3D(Vector3(-0.3551, -0.9348, -0.0001), Vector3(-0.0000, 0.0001, -1.0000), Vector3(0.9348, -0.3551, -0.0000), Vector3(2.7112, -0.5389, 1.5239))

# The gun makes room for a knife while somebody swings it.
static func draw_knife(record: Dictionary, b, on: bool):
	if record.is_empty() or record.get("empty",false) or (not on and not record.get("knife",false)): return
	if on and not record.has("blade"):
		record.blade=BoneAttachment3D.new()
		record.blade.bone_name="j_wrist_le"
		b.skel.add_child(record.blade)
		var model: Node3D=load("res://sunset/cast/equip/throwingknife_world.glb").instantiate()
		model.transform=KNIFE_GRIP*Transform3D(Basis(Vector3.RIGHT,PI*0.5).scaled(Vector3.ONE/0.0254),Vector3.ZERO)
		record.blade.add_child(model)
	record.knife=on
	record.blade.visible=on
	record.attach.visible=not on
	if record.has("left"): record.left.visible=not on
	for mesh in record.baked: mesh.visible=record.shown and not on

static func equip_model(g, equipped: Dictionary, i: int, b, gun: int, camo: int, weapons: Array, code := 0):
	if not b.skel or gun not in range(weapons.size()): return
	var index:=gun+camo*100+code*10000
	if equipped.get(i,{}).get("empty",false):
		var own: Dictionary=equipped[i]
		own.empty=false
		own.attach.show()
		if own.has("left"): own.left.show()
		for mesh in own.baked: mesh.visible=own.shown
	if equipped.get(i,{}).get("index",-1)==index: return
	# Never block the simulation on a remote player's weapon. Keep the
	# previous mesh visible until the new scene is ready on the next tick.
	var def: Dictionary=weapons[gun]
	var path:="res://sunset/cast/world/%s_world.glb" % def.key
	if def.key!="an94" and not g.warm_models.has(path):
		g._request_model(path)
		if g.pending_models.has(path): return
	var seen: Dictionary=Attach.unpack(def.key,code)
	var kit: String=Attach.Parts.KIT % def.key
	if seen.fitted and not g.warm_models.has(kit):
		g._request_model(kit)
		if g.pending_models.has(kit): return
	if not equipped.has(i):
		var attach:=BoneAttachment3D.new()
		attach.bone_name="tag_weapon_right" if b.skel.find_bone("tag_weapon_right")>=0 else "tag_weapon"
		b.skel.add_child(attach)
		equipped[i]={"attach":attach,"baked":baked_gun(b.body)}
	var record: Dictionary=equipped[i]
	record.index=index
	for child in record.attach.get_children(): child.queue_free()
	if record.has("left"):
		for child in record.left.get_children(): child.queue_free()
	record.pair="akimbo" in seen.fitted
	var held: Array[Node3D]=[]
	var baked: bool=def.key=="an94" or not g.warm_models.get(path)
	for mesh in record.baked: mesh.visible=baked
	record.shown=baked
	if baked:
		for mesh in record.baked:
			for s in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(s,null)
			Camo.paint(mesh,"an94_camo",Config.camo_at(camo))
	if not baked:
		var model: Node3D=g.warm_models[path].instantiate()
		model.rotation.x=PI*0.5
		model.scale=Vector3.ONE/0.0254
		record.attach.add_child(model)
		held.append(model)
		Camo.paint(model,def.camo_filter,Config.camo_at(camo))
	if seen.fitted:
		var extras: Node3D=Attach.Parts.fit_world(record.attach,def.key,seen.fitted,g.warm_models.get(kit))
		Camo.paint(extras,def.camo_filter,Config.camo_at(camo))
		if extras: held.append(extras)
	if record.pair and b.skel.find_bone("tag_weapon_left")>=0:
		if not record.has("left"):
			record.left=BoneAttachment3D.new()
			record.left.bone_name="tag_weapon_left"
			b.skel.add_child(record.left)
		for node in held: record.left.add_child(node.duplicate())
	var shots: Dictionary=Attach.seen_stats(def.key,code)
	record.stats=shots
	var sound: String=shots.get("fire_sound","wpn_an94_fire_npc")
	if shots.has("flame"): sound="bo1_flamer_loop"
	if sound=="wpn_an94_fire_plr": sound="wpn_an94_fire_npc"
	if b.sound:
		b.sound.stream=g.sounds.get(sound,g.sounds.get("wpn_an94_fire_npc"))
		if not record.has("volume"): record.volume=b.sound.volume_db
		b.sound.volume_db=record.volume-(14.0 if shots.get("silenced",false) else 0.0)

func send_props():
	for group in [g.projectiles,g.embedded_bolts,g.active_equipment,g.attach.rounds,g.grenades]:
		for item in group:
			var node: Node3D=item.node
			if not is_instance_valid(node) or item.get("smoke_left",0)>0: continue
			var key: String=item.get("key",item.get("kind","crossbow"))
			if not item.has("online_id"):
				uid+=1
				item.online_id=uid
			var kind: int=g.FLIGHT_SCENES.keys().find(key)
			if kind<0:
				kind=equipment.size() if key=="gl" else equipment.find_custom(func(d):return d.key==key)
				if kind<0: continue
				kind+=3
			var p:=node.global_position*100
			var r:=node.rotation*1000
			send([8,lives[me],item.online_id,kind,roundi(p.x),roundi(p.y),roundi(p.z),roundi(r.x),roundi(r.y),roundi(r.z)])

func receive_prop(i:int,e:Array):
	var key:=Vector2i(i,int(e[2]))
	var kind:=int(e[3])
	if kind not in range(4+equipment.size()) or g.gear.is_broken(key): return
	var p:=Vector3(e[4],e[5],e[6])*0.01
	if not props.has(key):
		if props.size()>=96: return
		var root:=Node3D.new()
		var scene: PackedScene
		if kind==3+equipment.size():
			root.add_child(Attach.make_round())
		elif kind<3:
			scene=g.FLIGHT_SCENES.values()[kind]
		elif ResourceLoader.exists(equipment[kind-3].wm_glb):
			scene=load(equipment[kind-3].wm_glb)
		if not scene and root.get_child_count()==0:
			root.free()
			return
		var model: Node3D=scene.instantiate() if scene else Node3D.new()
		if kind<3:
			model.rotation.y=PI/2
			if kind!=2: model.scale=Vector3.ONE*0.0254
		elif scene and equipment[kind-3].key in ["claymore","scrambler","trophy","radar","betty","throwingknife","c4"]:
			model.rotation.y=PI*0.5
		root.add_child(model)
		g.add_child(root)
		root.position=p
		props[key]={"node":root,"born":Time.get_ticks_msec(),"kind":equipment[kind-3].key if kind in range(3,3+equipment.size()) else ""}
		if props[key].kind in g.gear.PLANTABLE and g._are_enemies(1,peer(i).team):
			g.gear.target(root,Vector3(0.42,0.5,0.42),"enemy_prop",key)
	props[key].node.rotation=Vector3(e[7],e[8],e[9])*0.001
	props[key].pos=p
	props[key].expire=Time.get_ticks_msec()+180

func tick_fx(now:int,delta:float):
	for key in props.keys():
		var obj: Dictionary=props[key]
		if obj.expire<now:
			obj.node.queue_free()
			props.erase(key)
		else:
			obj.node.position=obj.node.position.lerp(obj.pos,1-exp(-40*delta))
	for cloud in smoke.duplicate():
		if now>cloud.end:
			smoke.erase(cloud)
		elif now>=cloud.next:
			cloud.next=now+110
			for j in 2:
				var offset:=Vector3(randf_range(-2,2),randf_range(0.35,1.35),randf_range(-2,2))
				g._spawn_fx_sprite("__soft_smoke__",cloud.pos+offset,Vector3.UP,2.4,5.5,3.2,false,-0.08,1,Color(0.9,0.9,0.91,0.44),true)

func tactical(kind:int,pos:Vector3,i:int):
	if kind==9:
		if smoke.size()<20: smoke.append({"end":Time.get_ticks_msec()+11000,"next":0,"pos":pos})
		return
	if kind==10:
		g._spawn_emp_blast(pos)
		return
	g.gear.daze_player("flash" if kind==7 else "concussion",pos,peer(i).team)
