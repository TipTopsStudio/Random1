extends Node
# Run with --headless -- --lobby-relay. Only a local reverse proxy can reach this port.
const Progress = preload("res://sunset/progress.gd")
const Profile = preload("res://sunset/player_profile.gd")
const Accounts = preload("res://sunset/accounts.gd")
const PORT := 28746
const LIMIT := 12
const Config = preload("res://sunset/loadout.gd")
const MIN_PLAYERS := 6
const MAX_CONNECTIONS := 96
const BOT_WAIT := 25000 # With Bots: how long the lobby waits for players
const BOT_COUNTDOWN := 10000
const REST := 45000 # between two matches of the same lobby
var last_map := {} # each lobby type goes through the maps in turn
var server := TCPServer.new()
var clients := {}
var social := {}
var rooms := []
var serial := 0
var room_serial := 0
var custom_serial := 0
var events: FileAccess
var accounts: Accounts

# --lobby-port=n tries a server beside the one that is running.
static func port() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lobby-port="): return int(arg.get_slice("=",1))
	return PORT

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	if server.listen(port(),"127.0.0.1") != OK:
		push_error("Lobby port already in use")
		if "--lobby-relay" in OS.get_cmdline_user_args():
			get_tree().quit(1)
		queue_free()
		return
	if "--watch-events" in OS.get_cmdline_user_args():
		events = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("matchmaking-events.log"),FileAccess.WRITE)
		if events == null:
			push_error("Could not create matchmaking-events.log")
			get_tree().quit(1)
			return
	accounts = Accounts.new()
	print("Lobby relay ready on 127.0.0.1:",port())

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for room in rooms.duplicate():
		if room.has("match"):
			room.match.tick(now)
			if room.match.phase == "end" and now > room.match.until+1000:
				_again(room,now)
			continue
		if room.get("bots",false) and not room.fill_bots:
			var wait := ceili((room.fill_at-now)/1000.0)
			if wait<=0 or room.ids.size()>=_limit(room):
				room.fill_bots=true
				room.wait=-1
				_publish(room)
			elif wait!=room.wait:
				room.wait=wait
				_publish(room)
		if room.online and not room.get("private",false) and _can_start(room) and not room.pending and not room.mode.is_empty():
			if room.start_at==0: room.start_at=maxi(room.get("rest",0),now+(BOT_COUNTDOWN if room.get("bots",false) else (30000 if room.ids.size()<MIN_PLAYERS else 8000)))
			var left := ceili((room.start_at-now)/1000.0)
			if left<=0:
				room.match = preload("res://sunset/online_round.gd").new(room,clients,now)
			elif left!=room.left:
				room.left=left
				_publish(room)
		else:
			room.start_at=0
			if room.left!=-1:
				room.left=-1
				_publish(room)
		if room.pending and now > room.pick_timeout:
			_drop(room.ids[0])
	for i in 8:
		if not server.is_connection_available():
			break
		var stream := server.take_connection()
		if clients.size() >= MAX_CONNECTIONS:
			stream.disconnect_from_host()
			continue
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = 131072 # a saved game of an account
		ws.outbound_buffer_size = 262144
		ws.max_queued_packets = 128
		if ws.accept_stream(stream) == OK:
			serial += 1
			clients[serial] = {"ws":ws,"room":{},"expires":now+8000,"last_vote":-1000}
	for id in clients.keys():
		var c: Dictionary = clients[id]
		var ws: WebSocketPeer = c.ws
		ws.poll()
		if ws.get_ready_state() in [WebSocketPeer.STATE_CLOSED,WebSocketPeer.STATE_CLOSING] or now > c.expires:
			_drop(id)
			continue
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		for i in mini(24,ws.get_available_packet_count()):
			var packet := ws.get_packet()
			if ws.was_string_packet() and packet.size() <= Accounts.MAX_PACKET and c.room.is_empty() and not c.get("social",false) and packet.slice(0,8).get_string_from_ascii() == "ACCOUNT ":
				var reply: Dictionary = accounts.handle(packet.slice(8).get_string_from_utf8(),now)
				reply.online = social.size()
				ws.send_text(JSON.stringify(reply))
				c.asked = c.get("asked",0)+1
				if c.asked > 20: _drop(id)
				else: c.expires = now+8000
				if c.asked > 20: break
				continue
			if not ws.was_string_packet() or packet.size() > 180:
				_drop(id)
				break
			var msg := packet.get_string_from_ascii()
			if msg.begins_with("RANK ") and not c.room.is_empty():
				_rank(c,msg.substr(5))
			elif c.get("social", false):
				_handle_social(id, msg, now)
			elif c.room.is_empty():
				if msg.begins_with("SOCIAL "):
					var srest := msg.substr(7).strip_edges()
					var sp := srest.split(" ", true, 1)
					var said := ""
					var sname := srest
					if sp.size() == 2 and sp[0].begins_with("#") and sp[0].length() >= 9 and sp[0].length() <= 25:
						said = sp[0].substr(1)
						sname = sp[1].strip_edges()
					if sname.is_empty() or not Profile.valid(sname):
						_drop(id)
						break
					c.social = true
					c.account_id = said
					c.nickname = sname
					social[id] = c
					c.expires = now + 45000
					ws.send_text("SOCIAL_OK")
					continue
				# The rank goes before the other marks: name ~rank #account @party
				var mark := msg.find(" ~")
				if mark >= 0:
					var tail := msg.substr(mark+2)
					var code := tail.get_slice(" ",0)
					c.rank = int(code) if code.length() <= 4 and code.is_valid_int() and Progress.valid_rank(int(code)) else 0
					msg = msg.substr(0,mark)+tail.substr(code.length())
				if msg.begins_with("MASH3_PRIV "):
					var parts := msg.substr(11).split(" ", true, 1)
					if parts.size() != 2 or parts[0].is_empty() or not Profile.valid(parts[1]):
						_drop(id)
						break
					c.online = true
					c.named = true
					c.nickname = parts[1]
					_join_private(id, parts[0])
					continue
				c.key = ""
				# MASH4 <mode> <with bots> <name...> picks a lobby. MASH3 is the older random one.
				if msg.begins_with("MASH4 "):
					var ask := msg.split(" ",true,3)
					if ask.size() != 4 or ask[1] not in Config.Party.FIND or ask[2] not in ["0","1"]:
						_drop(id)
						break
					c.key = ask[1]+" "+ask[2]
					msg = "MASH3 "+ask[3]
				c.online = msg.begins_with("MASH3 ")
				c.named = c.online or msg.begins_with("MASH2 ")
				var raw_nick := msg.substr(6) if c.named else ""
				c.party_code = ""
				c.account_id = ""
				var at_i := raw_nick.find(" @")
				if at_i >= 0:
					c.party_code = raw_nick.substr(at_i + 2).strip_edges()
					raw_nick = raw_nick.substr(0, at_i)
				var hash_i := raw_nick.find(" #")
				if hash_i >= 0:
					c.account_id = raw_nick.substr(hash_i + 2).strip_edges()
					raw_nick = raw_nick.substr(0, hash_i)
				c.nickname = raw_nick
				if (not c.named and msg != "MASH1") or (not c.nickname.is_empty() and not Profile.valid(c.nickname)):
					_drop(id)
					break
				_join(id)
			elif c.room.has("match"):
				c.room.match.receive(id,msg,now)
			elif msg == "ping":
				ws.send_text("pong")
			elif (msg in ["PARTY_FIND","PARTY_CUSTOM","PARTY_MAIN"] or _is_find(msg)) and c.room.get("private",false) and id == c.room.ids[0]:
				c.room.view = msg
				_publish(c.room)
			elif msg == "custom_start" and c.room.get("private", false) and id == c.room.ids[0] and not c.room.mode.is_empty():
				c.room.host = id
				c.room.match = preload("res://sunset/online_round.gd").new(c.room, clients, now)
			elif msg.begins_with("custom_cfg ") and c.room.get("private", false) and id == c.room.ids[0]:
				var cf := msg.split(" ")
				if cf.size() >= 3 and cf[1] in preload("res://sunset/custom_lobby.gd").MODES and cf[2].is_valid_int() and int(cf[2]) in range(Config.MAPS.size()):
					c.room.mode = cf[1]
					c.room.level = int(cf[2])
					if cf.size() >= 4 and cf[3].is_valid_int():
						c.room.score_limit = clampi(int(cf[3]), 1, 9999)
					if cf.size() >= 5 and cf[4].is_valid_int():
						c.room.match_minutes = clampi(int(cf[4]), 1, 60)
					if cf.size() >= 6 and cf[5].is_valid_int():
						c.room.custom_bots = clampi(int(cf[5]),0,8 if c.room.mode in Config.Party.SOLO else Config.Party.seats(c.room.mode)-1)
						if cf.size()>=9 and cf[7].is_valid_int() and cf[8].is_valid_int():
							c.room.team_bots = clampi(int(cf[7]),0,5)
							c.room.enemy_bots = clampi(int(cf[8]),0,6)
							if not Config.Party.sideless(c.room.mode):
								c.room.custom_bots = c.room.team_bots+c.room.enemy_bots
					if cf.size() >= 7 and cf[6].is_valid_int():
						c.room.bot_difficulty = clampi(int(cf[6]), 0, 3)
					c.room.pending = false
					_publish(c.room)
			elif msg in ["fill_bots","remove_bots"] and not c.room.get("bots",false) and not c.room.get("private",false) and id == c.room.ids[0]:
				c.room.fill_bots = msg == "fill_bots"
				if not _can_start(c.room):
					c.room.start_at=0
					c.room.left=-1
				_publish(c.room)
			elif msg == "vote" and now-c.last_vote >= 500:
				c.last_vote = now
				if not c.room.votes.has(id):
					c.room.votes.append(id)
					_publish(c.room)
			elif msg.begins_with("pick ") and id == c.room.ids[0] and c.room.pending:
				var fields := msg.split(" ")
				if fields.size() == 3 and fields[1] in preload("res://sunset/party_modes.gd").PUBLIC and fields[2].is_valid_int() and int(fields[2]) in range(preload("res://sunset/loadout.gd").MAPS.size()):
					c.room.mode = fields[1]
					c.room.level = int(fields[2])
					c.room.pending = false
					c.room.votes.clear()
					_publish(c.room)
			if c.room.has("match") and c.room.match.joining.has(id):
				c.expires = now+75000 # silent while its map loads
				continue
			c.expires = now + (10000 if c.room.get("private", false) else 30000)

func _handle_social(id: int, msg: String, now: int) -> void:
	var c: Dictionary = clients[id]
	var ws: WebSocketPeer = c.ws
	c.expires = now + 45000
	if msg == "ping":
		ws.send_text("pong")
	elif msg.begins_with("RENAME "):
		var nn := msg.substr(7).strip_edges()
		if Profile.valid(nn):
			c.nickname = nn
			var aid: String = str(c.get("account_id", ""))
			if not aid.is_empty():
				var note := "RENAMED " + JSON.stringify([aid, nn])
				for sid in social.keys():
					if sid != id and social[sid].ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
						social[sid].ws.send_text(note)
	elif msg == "WHO":
		var online_list: Array = []
		for sid in social.keys():
			if sid != id and social[sid].ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				online_list.append([str(social[sid].get("account_id", "")), str(social[sid].nickname)])
		ws.send_text("ONLINE " + JSON.stringify(online_list))
	elif msg.begins_with("INVITE "):
		var payload = JSON.parse_string(msg.substr(7))
		if not payload is Array or payload.size() < 4:
			return
		var target_name := str(payload[0]).strip_edges()
		var code := str(payload[1]).strip_edges()
		var mode := str(payload[2])
		var map_idx := int(payload[3])
		var target_id := str(payload[4]).strip_edges() if payload.size() >= 5 else ""
		if (target_name.is_empty() and target_id.is_empty()) or code.is_empty() or not mode in Config.Party.FIND+["party"]:
			return
		var delivered := false
		for sid in social.keys():
			var sc: Dictionary = social[sid]
			var sc_id: String = str(sc.get("account_id", ""))
			var id_match := (not target_id.is_empty()) and (sc_id == target_id)
			var name_match := target_id.is_empty() and str(sc.nickname).to_lower() == target_name.to_lower()
			if (id_match or name_match) and sc.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				sc.ws.send_text("INVITE_IN " + JSON.stringify([c.nickname, code, mode, map_idx]))
				delivered = true
		ws.send_text("INVITE_SENT " + ("1" if delivered else "0"))

# Somebody went up a level. The match, the lobby and the party hear about it at once.
func _rank(c: Dictionary, code: String) -> void:
	if code.length() > 4 or not code.is_valid_int() or not Progress.valid_rank(int(code)) or int(code) == c.get("rank",0): return
	c.rank = int(code)
	if c.room.has("match"): c.room.match.announce()
	else: _publish(c.room)

# The match is over. Its players stay together in the same lobby, which counts down to the next one.
func _again(room: Dictionary, now: int) -> void:
	if not room.get("private",false) and room.get("key","") == "":
		for peer in room.ids.duplicate(): _drop(peer)
		return
	room.met = room.ids.map(func(id): return clients[id].get("party_code","")).filter(func(code): return code != "")
	var host_left: bool = room.get("private",false) and room.ids[0] != room.get("host",room.ids[0])
	room.erase("match")
	if host_left:
		for peer in room.ids.duplicate(): _drop(peer)
		return
	room.votes.clear()
	room.start_at = 0
	room.rest = now+REST
	room.left = -1
	room.pending = false
	if not room.get("private",false): _next_map(room)
	for id in room.ids:
		clients[id].expires = maxi(clients[id].expires,now+30000)
	_publish(room)

func _join_private(id: int, code: String) -> void:
	var room := {}
	for r in rooms:
		if not r.has("match") and r.get("private", false) and str(r.get("code", "")) == code and r.ids.size() < LIMIT:
			room = r
			break
	if room.is_empty():
		room_serial += 1
		room = {"start_at":0,"left":-1,"online":true,"private":true,"code":code,"number":room_serial,"ids":[],"votes":[],"mode":"tdm","level":0,"pending":false}
		rooms.append(room)
	room.ids.append(id)
	clients[id].room = room
	_event("JOIN",id,room,clients[id].nickname)
	_publish(room)

# Hold space for the other members while their separate search sockets connect.
func _party_size(code: String) -> int:
	if not code.is_empty():
		for r in rooms:
			if r.get("code","")==code and not r.has("match"): return r.ids.size()
	return 1

func _reserved(room: Dictionary, incoming := "") -> int:
	var groups := {}
	for peer in room.ids:
		var code: String = clients[peer].get("party_code","")
		if code!="": groups[code] = int(groups.get(code,0))+1
	if incoming!="": groups[incoming] = int(groups.get(incoming,0))+1
	var waiting := 0
	for code in groups:
		if code in room.get("met",[]): continue # whoever of them is missing has left
		waiting += maxi(0,_party_size(code)-groups[code])
	return waiting

func _is_find(view: String) -> bool:
	var parts := view.split(" ")
	return parts.size()==3 and parts[0]=="PARTY_FIND" and parts[1] in Config.Party.FIND and parts[2] in ["0","1"]

func _limit(room: Dictionary) -> int:
	return Config.Party.seats(room.mode) if room.get("bots",false) or room.mode=="infected" else LIMIT

func _can_start(room: Dictionary) -> bool:
	if room.get("bots",false) and not room.fill_bots: return false
	return (room.ids.size()>=MIN_PLAYERS or room.get("fill_bots",false)) and _reserved(room)==0

func _join(id: int) -> void:
	var room := {}
	var code: String = clients[id].get("party_code","")
	var key: String = clients[id].get("key","")
	if _join_match(id,key,code,true): return
	for r in rooms:
		if r.has("match") or r.get("private",false) or r.online!=clients[id].online or r.get("key","")!=key: continue
		if not code.is_empty() and r.ids.any(func(peer): return clients[peer].get("party_code","")==code):
			if r.ids.size()>=_limit(r):
				clients[id].ws.close()
				return
			room = r
			break
		if room.is_empty() and r.ids.size()+1+_reserved(r,code)<=_limit(r):
			room = r
	if room.is_empty() and _join_match(id,key,code,false): return
	if room.is_empty():
		room_serial += 1
		room = {"start_at":0,"left":-1,"online":clients[id].online,"number":room_serial,"ids":[],"votes":[],"mode":"","level":0,"pending":false}
		if key!="":
			room.key = key
			room.mode = key.get_slice(" ",0)
			room.bots = key.ends_with("1")
			room.fill_bots = false
			room.fill_at = Time.get_ticks_msec()+BOT_WAIT
			room.wait = -1
			_next_map(room)
		rooms.append(room)
	room.ids.append(id)
	clients[id].room = room
	_event("JOIN",id,room,clients[id].nickname)
	_publish(room)

func _next_map(room: Dictionary) -> void:
	room.level = (int(last_map.get(room.key,-1))+1) % Config.MAPS.size()
	last_map[room.key] = room.level

# A running match with bots takes new players in, whole parties together.
func _join_match(id: int, key: String, code: String, with_party: bool) -> bool:
	if not key.ends_with("1"): return false
	var now := Time.get_ticks_msec()
	for r in rooms:
		if not r.has("match") or r.get("key","")!=key: continue
		var free: int = r.match.free_seats(now).size()
		if with_party != r.match.has_party(code) or free < (1 if with_party else _party_size(code)): continue
		r.ids.append(id)
		clients[id].room = r
		r.match.join(id,r.level,now)
		_event("JOIN",id,r,clients[id].nickname)
		return true
	return false

func _publish(room: Dictionary) -> void:
	var skip_needed := maxi(5, floori(room.ids.size() / 2.0) + 1)
	if room.get("key","")!="" and room.votes.size() >= skip_needed:
		room.votes.clear()
		room.start_at=0
		room.left=-1
		_next_map(room)
	if not room.pending and (room.mode.is_empty() or room.votes.size() >= skip_needed):
		room.start_at=0
		room.left=-1
		room.pending = true
		room.pick_timeout = Time.get_ticks_msec()+10000
		var leader: WebSocketPeer = clients[room.ids[0]].ws
		if leader.get_ready_state() == WebSocketPeer.STATE_OPEN:
			leader.send_text("roll")
	var names: Array = room.ids.map(func(peer): return clients[peer].nickname)
	var ranks: Array = room.ids.map(func(peer): return clients[peer].get("rank",0))
	var aids: Array = room.ids.map(func(peer): return str(clients[peer].get("account_id", "")))
	for id in room.ids:
		var recipient: WebSocketPeer = clients[id].ws
		if recipient.get_ready_state() == WebSocketPeer.STATE_OPEN:
			var payload := [id,room.ids,room.mode,room.level,room.votes]
			if clients[id].named:
				payload.append(names)
			if room.online:
				payload.append(room.left if _can_start(room) else -1)
				payload.append(aids)
				if room.get("private",false):
					payload.append([room.get("view","PARTY_MAIN"),room.get("score_limit",100),
						room.get("match_minutes",10),room.get("custom_bots",0),room.get("bot_difficulty",1),
						room.get("team_bots",0),room.get("enemy_bots",0)])
					payload.append(ranks)
				else:
					payload.append(room.get("fill_bots",false))
					payload.append(room.get("wait",-1))
					payload.append(ranks)
			recipient.send_text(JSON.stringify(payload))

func _drop(id: int) -> void:
	social.erase(id)
	var room: Dictionary = clients[id].room
	var nickname: String = clients[id].get("nickname","")
	clients[id].ws.close()
	clients.erase(id)
	if room.is_empty():
		return
	if room.ids[0] == id:
		room.pending = false
		if room.get("private",false) and not room.has("match"):
			for peer in room.ids.slice(1):
				clients[peer].ws.close()
	if room.has("match"): room.match.leave(id)
	room.ids.erase(id)
	_event("LEFT",id,room,nickname)
	room.votes.erase(id)
	if room.ids.is_empty():
		rooms.erase(room)
		room.erase("match")
	elif not room.has("match"):
		_publish(room)

func _event(action: String, id: int, room: Dictionary, nickname: String) -> void:
	if events == null:
		return
	var online := 0
	for r in rooms:
		online += r.ids.size()
	events.store_line("[%s]  %-4s  %s (#%d)   |   Lobby %d   %d/%d   |   Online %d" % [
		Time.get_time_string_from_system(),action,nickname if nickname else "Player",id,room.number,room.ids.size(),LIMIT,online])
	events.flush()
