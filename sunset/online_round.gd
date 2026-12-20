extends RefCounted
# One independent simulation per locked room. The relay owns health, teams, scores and time.
const Config = preload("res://sunset/loadout.gd")
const Party = preload("res://sunset/party_modes.gd")
const WEAPONS := Config.PRIMARY_WEAPONS + Config.SECONDARY_WEAPONS
const LIMITS := {"tdm":100,"ffa":30,"dom":200,"sticks":0,"gun":20,"chamber":0,"infected":0}
const FLAGS := [Vector3(-1406.5,-65.5,-342.5)*0.0254,Vector3(38.5,-68.5,-868.8)*0.0254,Vector3(1516.5,-64.8,-398.8)*0.0254]
const RADII := [4.064,2.794,4.064]
var mode: String
var score_limit: int = 100
var match_ms: int = 600000
var rows := []
var loaded := {}
var damaged := []
var respawn := []
var flags := [[0,0,0,false],[0,0,0,false],[0,0,0,false]]
var scores := [0,0,0]
var events := []
var phase := "load"
var until := 0
var next_tick := 0
var last_tick := 0
var next_score := 0
var winner := -1
var ids: Array
var clients: Dictionary
var names := []
var teams_list := []
var relaxed := false
var bot_start := -1
var driver := 0 # the seat whose computer moves the bots
var open := false # players may take over bots while the match runs
var joining := {} # connection: the seat it gets once its map has loaded
var next_bot := -200
const BOT_NAMES := ["Mason", "Woods", "Hudson", "Harper", "Salazar", "Section", "Menendez", "Farid", "Hendricks", "Crosby", "Anderson", "Weaver", "Bowman", "Lynch", "Briggs", "Reyes", "Foster"]
const INFECT_MS := 15000
var infect_at := 0 # when somebody falls ill, 0 once that has happened
var shots := []
var kits := randi() % 1000000 # the random classes of the bots follow from it
var budgets := [] # hits the last shot may still claim
const THROUGH := 4

func _init(room: Dictionary, peers: Dictionary, now: int):
	mode = room.mode
	score_limit = clampi(int(room.get("score_limit", LIMITS[mode])), 1, 9999)
	match_ms = clampi(int(room.get("match_minutes", 10)), 1, 60) * 60000
	if mode == "sticks":
		score_limit = 0
		match_ms = 300000
	elif mode == "chamber":
		score_limit = 0
	elif mode == "infected":
		score_limit = 0
		match_ms = 600000
	elif mode == "gun":
		score_limit = Party.LADDER.size()
	relaxed = bool(room.get("private", false))
	open = bool(room.get("bots", false))
	ids = room.ids.duplicate()
	clients = peers
	until = now+75000
	for id in ids:
		var c: Dictionary = peers[id]
		names.append(c.nickname if c.nickname else "Player %d" % id)
		c.expires = until
		# pose, health, kills, deaths, points, captures, life, connected
		rows.append([[],100,0,0,0,0,0,true])
		damaged.append(0)
		respawn.append(0)
		shots.append(0)
		budgets.append(0)
		teams_list.append(0)
	# If fill_bots is enabled, add virtual AI bot seats driven by one player
	var target_total := Party.seats(mode)
	var custom_bots: int = int(room.get("custom_bots", 0)) if bool(room.get("private", false)) else 0
	var want_total: int = target_total if bool(room.get("fill_bots", false)) else mini(maxi(12, target_total), ids.size() + custom_bots)
	if (bool(room.get("fill_bots", false)) or custom_bots > 0) and ids.size() < want_total:
		bot_start = ids.size()
		var k := 0
		while ids.size() < want_total:
			var bid := -100 - k
			ids.append(bid)
			names.append(BOT_NAMES[k % BOT_NAMES.size()])
			loaded[bid] = true
			rows.append([[],100,0,0,0,0,0,true])
			damaged.append(0)
			respawn.append(0)
			shots.append(0)
			budgets.append(0)
			teams_list.append(0)
			k += 1
	if mode == "chamber":
		for row in rows:
			row.append(1) # 8: remaining rounds
			row.append([]) # 9: current first-person camera sample
	if mode == "infected":
		for row in rows: row.append(0) # 8: ill, 2 for the first one while the guns last
	# Keep players in the same party on the exact same team!
	var party_team := {}
	var t_counts := [0, 0, 0]
	var human_cnt := bot_start if bot_start >= 0 else ids.size()
	for i in human_cnt:
		var pc: String = str(peers[ids[i]].get("party_code", ""))
		if not pc.is_empty():
			if not party_team.has(pc):
				party_team[pc] = 1 if t_counts[1] <= t_counts[2] else 2
			var pt: int = int(party_team[pc])
			teams_list[i] = pt
			t_counts[pt] += 1
	# Assign custom bots to the sides selected by the host.
	if relaxed and bot_start>=0 and mode not in Party.SOLO and room.has("team_bots"):
		for i in range(bot_start,ids.size()):
			teams_list[i] = 1 if i-bot_start < room.team_bots else 2
	for i in ids.size():
		if teams_list[i] == 0:
			var t := 1 if t_counts[1] <= t_counts[2] else 2
			teams_list[i] = t
			t_counts[t] += 1
	if mode == "infected": teams_list.fill(1)
	for i in human_cnt:
		send(i,opening(i,room.level))

func opening(i: int, level: int) -> String:
	return "start "+JSON.stringify([i,names,mode,level,score_limit,teams_list,bot_start,bots(),driver,ranks(),kits])

func ranks() -> Array:
	return ids.map(func(id): return clients[id].get("rank",0) if clients.has(id) else 0)

func is_bot(i: int) -> bool:
	return i >= 0 and i < ids.size() and ids[i] < 0

func bots() -> Array:
	return range(ids.size()).filter(is_bot)

# Too late to send somebody in.
func closing(now: int) -> bool:
	if phase != "play": return phase == "end"
	if mode == "chamber":
		return rows.filter(func(row): return row[3]<Party.LIVES).size() <= 3
	if until-now < 60000: return true
	if mode == "infected": return scores[1] <= 2 and infect_at == 0
	if mode == "gun": return rows.any(func(row): return row[4] >= Party.LADDER.size()-3)
	if mode == "ffa": return rows.any(func(row): return row[2] >= score_limit*0.9)
	return mode != "sticks" and maxi(scores[1],scores[2]) >= score_limit*0.9

func free_seats(now: int) -> Array:
	if not open or closing(now): return []
	return bots().filter(func(i): return i not in joining.values())

func has_party(code: String) -> bool:
	return not code.is_empty() and (ids+joining.keys()).any(func(id): return clients.has(id) and clients[id].get("party_code","")==code)

# The player loads while the bot plays on.
func join(id: int, level: int, now: int) -> void:
	var free := free_seats(now)
	var code: String = clients[id].get("party_code","")
	if mode not in Party.SOLO:
		var side := 0
		var players := [0,0,0]
		for i in ids.size():
			var who: int = ids[i]
			if who < 0:
				for other in joining:
					if joining[other] == i: who = other
			if who < 0 or not clients.has(who): continue
			players[team(i)] += 1
			if not code.is_empty() and clients[who].get("party_code","")==code: side = team(i)
		if side == 0: side = 1 if players[1] <= players[2] else 2
		var wanted := free.filter(func(i): return team(i)==side)
		if wanted: free = wanted
	elif mode == "chamber":
		var alive := free.filter(func(i): return rows[i][3]<Party.LIVES)
		if alive: free = alive
	var seat: int = free[0]
	joining[id] = seat
	var before := names.duplicate()
	names[seat] = player_name(id)
	var setup := JSON.parse_string(opening(seat,level).substr(6)) as Array
	names = before
	setup[7].erase(float(seat))
	setup[9][seat] = clients[id].get("rank",0)
	clients[id].ws.send_text("start "+JSON.stringify(setup))

func player_name(id: int) -> String:
	return clients[id].nickname if clients[id].nickname else "Player %d" % id

# A fresh start in the same seat and on the same side. Spent lives stay spent.
func take(i: int, id: int, nickname: String) -> void:
	loaded.erase(ids[i])
	ids[i] = id
	names[i] = nickname
	loaded[id] = true
	var deaths: int = mini(rows[i][3],Party.LIVES-1) if mode == "chamber" else 0
	var ill: int = rows[i][8] if mode == "infected" else 0
	rows[i] = [[],100,0,deaths,0,0,rows[i][6]+int(phase=="play"),true]
	if mode == "chamber": rows[i].append_array([1,[]])
	if mode == "infected": rows[i].append(ill)
	for list in [damaged,respawn,shots,budgets]: list[i] = 0

func announce() -> void:
	if not (ids[driver] >= 0 and rows[driver][7]):
		var able := range(ids.size()).filter(func(i): return ids[i]>=0 and rows[i][7])
		var ready := able.filter(func(i): return loaded.has(ids[i]))
		if able: driver = (ready if ready else able)[0]
	var text := "seats "+JSON.stringify([names,bots(),driver,ranks()])
	for i in ids.size(): send(i,text)

func send(i: int, text: String):
	if rows[i][7] and clients.has(ids[i]):
		var socket: WebSocketPeer = clients[ids[i]].ws
		if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			socket.send_text(text)

func leave(id: int):
	if joining.erase(id): return
	var i := ids.find(id)
	if i < 0: return
	if open and phase != "end":
		var spare := BOT_NAMES.filter(func(n): return n not in names)
		next_bot -= 1
		take(i,next_bot,spare[0] if spare else "Bot")
	else:
		rows[i][7] = false
		rows[i][1] = 0
		loaded.erase(id)
	if not bots().is_empty() and phase != "end": announce()

func team(i: int) -> int:
	if i >= 0 and i < teams_list.size():
		return int(teams_list[i])
	return i%2+1

func chamber_over() -> bool:
	return rows.filter(func(row): return row[7] and row[3]<Party.LIVES).size() <= 1

func chamber_shot(i: int, now: int) -> bool:
	if rows[i][8] < 1 or phase != "play": return false
	rows[i][8] -= 1
	shots[i] = now
	budgets[i] = THROUGH # one bullet can go through several players
	return true

func receive(id: int, text: String, now: int):
	var i := ids.find(id)
	if joining.has(id) and text == "loaded" and phase != "end":
		var seat: int = joining[id]
		joining.erase(id)
		take(seat,id,player_name(id))
		announce()
		return
	if phase == "end" or i < 0:
		return
	if text == "loaded":
		loaded[id] = true
		return
	if not loaded.has(id) or text.length() > 180 or not text.begins_with("["):
		return
	var a = JSON.parse_string(text)
	if not a is Array or a.size() < 2 or a.size() > (21 if mode == "chamber" else 12):
		return
	for j in a.size():
		if not a[j] is float or not is_finite(a[j]) or absf(a[j]) > 100000:
			return
		a[j] = int(a[j])
	var r: Array = rows[i]
	# Host-driven synced AI bot updates 
	if i == driver:
		if a[0] == 12 and a.size() == 11:
			var bi := int(a[1])
			if is_bot(bi) and rows[bi][1] > 0:
				rows[bi][0] = a.slice(2)
			return
		elif a[0] == 13 and a.size() == 2:
			var bi := int(a[1])
			if is_bot(bi) and rows[bi][1] > 0 and events.size() < 96:
				if mode == "chamber" and not chamber_shot(bi,now): return
				events.append([1, bi])
			return
		elif a[0] == 14 and a.size() == 7:
			var bi := int(a[1])
			var v := int(a[2])
			if is_bot(bi) and (rows[bi][1] > 0 or a[6] == 1) and v in range(rows.size()) and int(a[3]) == rows[v][6] and rows[v][1] > 0 and (mode in Party.SOLO or team(v) != team(bi)):
				var source := int(rows[bi][0][7]) if rows[bi][0].size()==9 else -1
				if mode == "chamber" and a[6] != Party.MELEE:
					if a[6] != 0 or budgets[bi] < 1 or now-shots[bi]>650: return
					budgets[bi] -= 1
					a[4] = 100
				if a[6] == Party.MELEE: source = Party.MELEE
				if a[6] == 1: source = -1 # a grenade or claymore, also after its owner died
				if a[6] >= 2: source = int(a[6])-2
				elif mode == "gun" and source != Party.MELEE:
					source = WEAPONS.find_custom(func(w):return w.key==Party.gun(rows[bi][4]))
				hit(bi, v, mini(int(a[4]), 300), int(a[5]) != 0, now,source)
			return
	# Whoever skips the killcam or has seen it comes back with the next tick.
	if a[0] == 15 and a.size() == 2:
		if phase == "play" and a[1] == r[6] and r[1] <= 0: respawn[i] = mini(respawn[i],now)
		return
	# The bots' equipment goes on while the player whose computer moves them is dead.
	var gear: bool = phase == "play" and i == driver and a.size() == 10 and a[0] == 8 and ((a[3] in [96, 97, 99, 107] and is_bot(int(a[2]))) or (a[3] == 100 and is_bot(int(a[4]))))
	# So do killstreaks and the things somebody threw or put down before they died.
	var late: bool = phase == "play" and a[1] in [r[6]-1,r[6]] and ((a[0] == 8 and a.size() == 10 and (a[3] in range(101,107) or a[3] in range(0,32)))
		or (a[0] == 5 and a.size() == 8)
		or (a[0] == 2 and a.size() == 7 and Party.cause(a[6]-2,WEAPONS) in Party.STREAKS) or (a[0] in [3,4] and a.size() == 4))
	if not gear and not late and (a[1] != r[6] or r[1] <= 0):
		return
	if mode == "chamber" and a[0] == 15 and a.size() == 21:
		r[9] = a.slice(2)
		return
	if a[0] == 0 and a.size() == 11:
		var pos := Vector3(a[2],a[3],a[4])*0.01
		if absf(pos.x)>75 or absf(pos.z)>65 or absf(pos.y)>25 or a[7] < 0 or a[7] > 403:
			return
		r[0] = a.slice(2)
		return
	if phase != "play" or events.size() >= 128:
		return
	match a[0]:
		1: # trigger
			if now-shots[i] >= 25:
				if mode == "chamber":
					if not chamber_shot(i,now): return
				else:
					shots[i] = now
					budgets[i] = 36 # pellets that each go through more than one player
				events.append([1,i])
		2: # locally traced hit, including a life number to reject stale damage
			if a.size()!=7 or a[2] not in range(rows.size()):
				return
			var v: int = a[2]
			if v != i and mode not in Party.SOLO and team(v)==team(i):
				return
			if a[3]!=rows[v][6] or rows[v][1]<=0 or a[4]<1:
				return
			if mode == "chamber" and a[6] not in [0,-1,1]: return
			if a[6] == 0:
				if mode == "chamber": a[4]=100
				if now-shots[i]>650 or budgets[i]<=0:
					return
				budgets[i]-=1
			# Kind 0 is a traced shot, 1 is equipment, 2+ is a projectile weapon index.
			var gun := int(a[6])-2
			if a[6] == Party.THROW: gun = Party.THROW
			if a[6]==0 and r[0].size()==9: gun=int(r[0][7])
			hit(i,v,mini(a[4],300),a[5]==1,now,gun)
		3,4: # breakable glass and vehicle damage
			if a.size()==4 and a[2]>=0 and a[2]<512:
				events.append([a[0],i,a[2],clampi(a[3],1,500)])
		8:
			if a.size()==10: events.append([8,i]+a.slice(2))
		5,6,7,9,10,11: # effects
			if a.size()==8:
				events.append([a[0],i]+a.slice(2))

func hit(i: int,v: int,dmg: int,head: bool,now: int,gun := -1):
	var victim: Array = rows[v]
	victim[1] = maxi(0,victim[1]-dmg)
	damaged[v] = now
	events.append([2,i,v,victim[1],head,gun])
	if victim[1]>0:
		return
	victim[3]+=1
	respawn[v]=now+4500
	if mode == "infected" and team(v)==1 and infect_at==0 and phase=="play": infect(v)
	if v!=i:
		if mode == "infected" and rows[i][8] == 2: rows[i][8] = 1
		rows[i][2]+=1
		if mode == "chamber": rows[i][8] += 1
		if mode in Party.MODES:
			var result := Party.scores(mode,rows[i][4],rows[v][4],Party.source(gun,WEAPONS))
			rows[i][4] = result.x
			rows[v][4] = result.y
			if mode=="gun" and result.x >= Party.LADDER.size(): finish(now)
			if mode=="chamber" and chamber_over(): finish(now)
			return
		rows[i][4]+=150 if head else 100
		if mode=="tdm":
			scores[team(i)]+=1
		if (mode=="ffa" and rows[i][2]>=score_limit) or (scores[team(i)]>=score_limit and mode=="tdm"):
			finish(now)

func domination(dt: int, now: int):
	for n in 3:
		var f: Array = flags[n]
		var groups := [[],[],[]]
		for i in rows.size():
			var p: Array = rows[i][0]
			if rows[i][1]<=0 or p.is_empty():
				continue
			var d: Vector3 = Vector3(p[0],p[1],p[2])*0.01-FLAGS[n]
			if absf(d.y)<2.2 and Vector2(d.x,d.z).length()<=RADII[n]:
				groups[team(i)].append(i)
		f[3] = not groups[1].is_empty() and not groups[2].is_empty()
		if f[3]: continue
		var t := 1 if groups[1] else (2 if groups[2] else 0)
		if t==0 or f[0]==t:
			f[1]=maxi(0,f[1]-dt)
		else:
			if t!=f[2]: f[1]=0
			f[2]=t
			f[1]+=dt*mini(groups[t].size(),3)
			if f[1]>=5000:
				f[0]=t
				f[1]=0
				for i in groups[t]:
					rows[i][5]+=1
					rows[i][4]+=200
	if now>=next_score:
		next_score+=5000
		for f in flags:
			if f[0]: scores[f[0]]+=1

# Survivors are team 1, the ill are team 2. Whoever dies as a survivor comes back ill.
func infect(i: int, first := false) -> void:
	teams_list[i] = 2
	rows[i][8] = 2 if first else 1

func infection(now: int) -> void:
	var here := range(rows.size()).filter(func(i): return rows[i][7])
	var ill := here.filter(func(i): return team(i) == 2)
	if ill.is_empty():
		if infect_at == 0: infect_at = now+INFECT_MS # also when the only one has left
		elif now >= infect_at:
			var able := here.filter(func(i): return rows[i][1] > 0)
			if able:
				ill = [able.pick_random()]
				infect(ill[0],true)
				infect_at = 0
	scores = [maxi(0,ceili((infect_at-now)/1000.0)) if infect_at else 0, here.size()-ill.size(), ill.size()]
	if infect_at: scores[0] = maxi(1,scores[0])
	elif scores[1] == 0: finish(now)

func finish(now: int):
	phase="end"
	until=now+13500
	winner=0
	if mode in Party.SOLO:
		var column := 4 if mode in Party.MODES else 2
		var best := -1
		for i in rows.size():
			if rows[i][column]>best:
				best=rows[i][column]
				winner=i+1
			elif rows[i][column]==best: winner=0
	elif mode == "infected":
		winner = 2 if scores[1]==0 else 1
	elif scores[1]!=scores[2]:
		winner=1 if scores[1]>scores[2] else 2

func tick(now: int):
	# Nobody should finish loading into a result.
	if phase == "end" and joining:
		for id in joining.keys(): clients[id].ws.close()
		joining.clear()
	if now<next_tick: return
	next_tick=now+45
	var count := 0
	var human_count := 0
	var teams := [0,0,0]
	for i in rows.size():
		if rows[i][7]:
			count+=1
			if ids[i] >= 0: human_count+=1
			teams[team(i)]+=1
	human_count+=joining.size()
	if phase in ["load","warmup"] and ((not relaxed and count<6) or human_count<1 or (phase=="load" and now>=until)):
		finish(now)
	elif phase=="load" and loaded.size()==count:
		phase="warmup"
		until=now+15000
	elif phase=="warmup" and now>=until:
		phase="play"
		until=now+match_ms
		next_score=now+5000
	if phase=="play":
		for i in rows.size():
			var r: Array=rows[i]
			if not r[7]: continue
			if mode=="chamber" and r[3]>=Party.LIVES: continue
			if r[1]==0 and now>=respawn[i]:
				if mode=="chamber":
					r[8]=1
					r[9]=[]
					budgets[i]=0
				r[6]+=1
				r[0]=[]
				r[1]=100
			elif r[1]>0 and now-damaged[i]>=5000:
				r[1]=100
		if mode=="dom": domination(mini(now-last_tick,200),now)
		var ended := now>=until
		if mode=="chamber":
			ended = chamber_over()
		if mode=="infected":
			infection(now)
			if phase=="end": ended = false
		var sides: bool = not Party.sideless(mode)
		if phase=="play" and (ended or (sides and maxi(scores[1],scores[2])>=score_limit) or human_count<1 or (not relaxed and (count<2 or (sides and 0 in [teams[1],teams[2]])))):
			finish(now)
	last_tick=now
	var frame := JSON.stringify([phase,until-now,rows,scores,flags,events,winner])
	for i in ids.size():
		if loaded.has(ids[i]): send(i,frame)
	events.clear()
