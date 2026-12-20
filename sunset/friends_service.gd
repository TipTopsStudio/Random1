extends Node

const Profile = preload("res://sunset/player_profile.gd")
const Config = preload("res://sunset/loadout.gd")
const OnlinePlay = preload("res://sunset/online_play.gd")

const SAVE_PATH := "user://friends.cfg"
const GOLD := Color("ffc361")

signal friends_changed
signal online_updated
signal party_updated
signal party_view_changed(view: String)

var friends: Array[Dictionary] = [] # [{"id": account_id, "name": nickname}]
var online_ids: Array[String] = []
var online_names: Array[String] = []

var endpoint := ""
var social_ws: WebSocketPeer
var social_joined := false
var social_name := ""
var social_retry := 0
var social_ping := 0

var party_ws: WebSocketPeer
var party_joined := false
var party_confirmed := false
var party_code := ""
var party_host := false
var party_members: Array[String] = []
var party_ranks := []
const Progress = preload("res://sunset/progress.gd")
var party_host_name := ""
var party_ping := 0
var party_told := -1 # the rank the party knows
var played := {} # the party that went into a custom game
var party_pending_cfg := ""
var party_view := ""
var party_settings := {}
var pending_party_invites: Array[String] = []

var pending_invite := {}
var ui_layer: CanvasLayer
var invite_card: PanelContainer
var invite_title: Label
var invite_body: Label
var invite_sub: Label
var party_banner: PanelContainer
var party_banner_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_friends()
	if DisplayServer.get_name() == "headless" or "--sunset-export-test" in OS.get_cmdline_user_args() or "--lobby-relay" in OS.get_cmdline_user_args():
		set_process(false)
		return
	_build_ui()
	_load_endpoint()
	_connect_social()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if party_ws != null:
			party_ws.close()
		if social_ws != null:
			social_ws.close()


func _exit_tree() -> void:
	leave_custom_party()
	if social_ws != null:
		social_ws.close()
		social_ws = null


func _load_endpoint() -> void:
	var path := OS.get_executable_path().get_base_dir().path_join("lobby.txt")
	if FileAccess.file_exists(path.get_base_dir().path_join("host-lobby.flag")):
		endpoint = "ws://127.0.0.1:28746"
	elif FileAccess.file_exists(path):
		endpoint = FileAccess.get_file_as_string(path).strip_edges()
	if not endpoint.begins_with("wss://") and not endpoint.begins_with("ws://127.0.0.1:"):
		endpoint = ""


func _load_friends() -> void:
	friends.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var saved = cfg.get_value("social", "friends", [])
		if saved is Array:
			for f in saved:
				if f is Dictionary:
					var fid := str(f.get("id", "")).strip_edges()
					var fnm := str(f.get("name", "")).strip_edges()
					if (not fid.is_empty() or not fnm.is_empty()) and not is_friend(fnm, fid):
						friends.append({"id": fid, "name": fnm})
				else:
					var s := str(f).strip_edges()
					if not s.is_empty() and not is_friend(s):
						friends.append({"id": "", "name": s})


func _save_friends() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("social", "friends", friends)
	cfg.save(SAVE_PATH)


func is_friend(nick: String, acc_id := "") -> bool:
	var cid := acc_id.strip_edges()
	var low := nick.strip_edges().to_lower()
	for f in friends:
		if not cid.is_empty() and str(f["id"]) == cid:
			return true
		if not low.is_empty() and str(f["name"]).to_lower() == low:
			return true
	return false


func is_online(nick: String, acc_id := "") -> bool:
	var cid := acc_id.strip_edges()
	if not cid.is_empty() and cid in online_ids:
		return true
	return nick.strip_edges().to_lower() in online_names


func add_friend(nick: String, acc_id := "") -> bool:
	var clean := nick.strip_edges()
	var cid := acc_id.strip_edges()
	if clean.is_empty() and cid.is_empty():
		return false
	for f in friends:
		if (not cid.is_empty() and str(f["id"]) == cid) or (not clean.is_empty() and str(f["name"]).to_lower() == clean.to_lower()):
			if not cid.is_empty() and str(f["id"]).is_empty():
				f["id"] = cid
				_save_friends()
			return false
	friends.append({"id": cid, "name": clean})
	_save_friends()
	friends_changed.emit()
	show_toast("ADDED %s AS FRIEND" % clean.to_upper())
	request_online_list()
	return true


func remove_friend(nick: String, acc_id := "") -> void:
	var cid := acc_id.strip_edges()
	var low := nick.strip_edges().to_lower()
	for i in range(friends.size() - 1, -1, -1):
		var f: Dictionary = friends[i]
		if (not cid.is_empty() and str(f["id"]) == cid) or (not low.is_empty() and str(f["name"]).to_lower() == low):
			friends.remove_at(i)
	_save_friends()
	friends_changed.emit()
	if not nick.strip_edges().is_empty():
		show_toast("REMOVED %s FROM FRIENDS" % nick.strip_edges().to_upper())


func _sync_friend_name(acc_id: String, live_name: String) -> bool:
	var cid := acc_id.strip_edges()
	var clean := live_name.strip_edges()
	if cid.is_empty() or clean.is_empty():
		return false
	var changed := false
	for f in friends:
		if str(f["id"]) == cid:
			if str(f["name"]) != clean:
				f["name"] = clean
				changed = true
		elif str(f["id"]).is_empty() and str(f["name"]).to_lower() == clean.to_lower():
			f["id"] = cid
			f["name"] = clean
			changed = true
	return changed


func request_online_list() -> void:
	if social_ws and social_joined and social_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		social_ws.send_text("WHO")


func _my_name() -> String:
	var n := Profile.saved_name.strip_edges()
	if n.is_empty() or not Profile.valid(n):
		return Profile.display()
	return n


func _connect_social() -> void:
	if endpoint.is_empty():
		return
	if social_ws:
		social_ws.close()
	social_ws = WebSocketPeer.new()
	social_joined = false
	if social_ws.connect_to_url(endpoint) != OK:
		social_ws = null
		social_retry = Time.get_ticks_msec() + 4000


func ensure_custom_party(mode: String, map_idx: int) -> String:
	if endpoint.is_empty():
		_load_endpoint()
	if endpoint.is_empty():
		return ""
	if not party_ws or not party_host or party_code.is_empty():
		leave_custom_party()
		party_host = true
		party_host_name = _my_name()
		party_code = "c%d_%d" % [Time.get_ticks_msec() % 100000, randi() % 9000 + 1000]
		party_members = [_my_name()]
		party_ws = WebSocketPeer.new()
		update_custom_cfg(mode,map_idx)
		party_ws.inbound_buffer_size = 524288
		party_ws.max_queued_packets = 256
		party_joined = false
		if party_ws.connect_to_url(endpoint) != OK:
			party_ws = null
			party_code = ""
			return ""
	else:
		update_custom_cfg(mode, map_idx)
	party_updated.emit()
	return party_code


func update_custom_cfg(mode: String, map_idx: int, score_limit := -1, match_minutes := -1, bot_count := -1, bot_diff := -1) -> void:
	if not party_host or party_ws == null:
		return
	var sl: int = score_limit if score_limit > 0 else Config.get_active_score_limit()
	var tm: int = match_minutes if match_minutes > 0 else Config.match_minutes
	var bc: int = bot_count if bot_count >= 0 else Config.bot_count
	var bd: int = bot_diff if bot_diff >= 0 else Config.bot_difficulty
	var cmd := "custom_cfg %s %d %d %d %d %d %d %d" % [mode, map_idx, sl, tm, bc, bd, Config.team_bots, Config.enemy_bots]
	if party_joined and party_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		party_ws.send_text(cmd)
	else:
		party_pending_cfg = cmd


func send_party_invite(friend_name: String, friend_id := "") -> bool:
	return send_invite(friend_name, "party", Config.selected_map_idx, friend_id)

func set_party_view(view: String) -> void:
	if not party_host or view==party_view: return
	party_view=view
	if view=="PARTY_CUSTOM": update_custom_cfg(Config.game_mode,Config.selected_map_idx)
	if party_ws and party_joined and party_ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
		party_ws.send_text(view)

func _follow_party(data: Array) -> void:
	if party_host or data.size()<9 or not data[8] is Array or data[8].size()!=7: return
	var cfg: Array=data[8]
	var view:=str(cfg[0])
	if view not in ["PARTY_MAIN","PARTY_CUSTOM"] and not view.begins_with("PARTY_FIND"): return
	if data[2] not in preload("res://sunset/custom_lobby.gd").MODES or int(data[3]) not in range(Config.MAPS.size()): return
	party_settings={"mode":str(data[2]),"map":int(data[3]),"score":int(cfg[1]),"minutes":int(cfg[2]),
		"bots":int(cfg[3]),"difficulty":int(cfg[4]),"team":int(cfg[5]),"enemy":int(cfg[6])}
	if party_banner_lbl:
		party_banner_lbl.text="IN %s'S PARTY  •  %s" % [party_host_name.to_upper(),{"PARTY_MAIN":"WAITING FOR HOST","PARTY_CUSTOM":"CUSTOM GAME","PARTY_FIND":"FIND GAME"}[view.get_slice(" ",0)]]
	if party_view!=view:
		party_view=view
		party_view_changed.emit(view)


func send_invite(friend_name: String, mode: String, map_idx: int, friend_id := "") -> bool:
	if party_ws and not party_host:
		show_toast("ONLY THE PARTY HOST CAN INVITE")
		return false
	var cfg_mode := Config.game_mode if mode == "party" else mode
	var code := ensure_custom_party(cfg_mode, map_idx)
	if code.is_empty():
		show_toast("RELAY NOT CONFIGURED")
		return false
	if social_ws and social_joined and social_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		if mode!="party": set_party_view("PARTY_CUSTOM")
		elif party_view.is_empty(): set_party_view("PARTY_MAIN")
		var invite := "INVITE " + JSON.stringify([friend_name, code, mode, map_idx, friend_id])
		if party_members.size()>1 or party_confirmed:
			social_ws.send_text(invite)
		else:
			pending_party_invites.append(invite)
		show_toast("INVITE SENT TO %s" % friend_name.to_upper())
		return true
	show_toast("CONNECTING TO RELAY...")
	return false


func start_custom_party() -> bool:
	if party_host and party_ws and party_joined and party_members.size() >= 2 and party_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		update_custom_cfg(Config.game_mode, Config.selected_map_idx)
		party_ws.send_text("custom_start")
		return true
	return false


# A custom game is over and the party goes on.
func come_back(socket: WebSocketPeer, mail: Array) -> void:
	if played.is_empty() or socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	party_ws = socket
	party_joined = true
	party_confirmed = true
	party_code = played.code
	party_host = played.host
	party_host_name = played.host_name
	party_members = [_my_name()]
	party_view = "PARTY_CUSTOM"
	party_told = -1
	party_ping = 0
	played = {}
	if party_banner and not party_host:
		party_banner.visible = true
	for msg in mail: _party_room(msg)


func leave_custom_party() -> void:
	var following := not party_host and not party_view.is_empty()
	party_view=""
	party_settings.clear()
	party_confirmed=false
	pending_party_invites.clear()
	if party_ws:
		party_ws.close()
		party_ws = null
	party_joined = false
	party_code = ""
	party_host = false
	party_host_name = ""
	party_members.clear()
	party_pending_cfg = ""
	if party_banner != null:
		party_banner.visible = false
	if following: party_view_changed.emit("PARTY_MAIN")
	party_updated.emit()


func _join_party_as_guest(host_name: String, code: String) -> void:
	if endpoint.is_empty():
		_load_endpoint()
	if endpoint.is_empty():
		show_toast("RELAY NOT CONFIGURED")
		return
	leave_custom_party()
	party_host = false
	party_host_name = host_name
	party_code = code
	party_ws = WebSocketPeer.new()
	party_ws.inbound_buffer_size = 524288
	party_ws.max_queued_packets = 256
	party_joined = false
	if party_ws.connect_to_url(endpoint) != OK:
		leave_custom_party()
		show_toast("FAILED TO JOIN PARTY")
		return
	if party_banner != null:
		party_banner_lbl.text = "IN %s'S PARTY  •  WAITING FOR HOST" % host_name.to_upper()
		party_banner.visible = true


func show_toast(msg: String) -> void:
	if toast_panel == null or toast_lbl == null:
		return
	toast_lbl.text = msg
	toast_panel.visible = true
	toast_timer = 2.6


func _show_invite_popup(from_name: String, code: String, mode: String, map_idx: int) -> void:
	pending_invite = {"from": from_name, "code": code, "mode": mode, "map_idx": map_idx}
	if invite_card == null:
		return
	var map_txt: String = str(Config.MAPS[clampi(map_idx, 0, Config.MAPS.size() - 1)]["name"])
	if mode == "party":
		invite_title.text = "PARTY INVITE"
		invite_body.text = from_name
		invite_sub.text = "FIND GAME & CUSTOM GAME   •   SAME TEAM"
	else:
		var mode_txt := Config.get_mode_display_name(mode)
		invite_title.text = "GAME INVITE"
		invite_body.text = from_name
		invite_sub.text = "%s   •   %s" % [mode_txt, map_txt]
	invite_card.visible = true
	invite_card.modulate.a=0.25
	create_tween().tween_property(invite_card,"modulate:a",1.0,0.16)


func _on_accept_invite() -> void:
	if invite_card != null:
		invite_card.visible = false
	if pending_invite.is_empty():
		return
	var inv := pending_invite.duplicate()
	pending_invite.clear()
	_join_party_as_guest(str(inv["from"]), str(inv["code"]))


func _on_deny_invite() -> void:
	if invite_card != null:
		invite_card.visible = false
	pending_invite.clear()


const Social = preload("res://sunset/social_ui.gd")
var popup: PanelContainer
var root_ui: Control

func _notice(width: int, y: int, strong := false) -> PanelContainer:
	var card := PanelContainer.new()
	root_ui.add_child(card)
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -width-24
	card.offset_right = -24
	card.offset_top = y
	card.offset_bottom = y
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.add_theme_stylebox_override("panel",Social.glass(strong,13))
	card.hide()
	return card

func _build_ui() -> void:
	ui_layer=CanvasLayer.new()
	ui_layer.layer=125
	add_child(ui_layer)
	root_ui=Control.new()
	root_ui.theme=preload("res://sunset/interface.gd").make_theme()
	root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	invite_card=_notice(354,24,true)
	var vb:=VBoxContainer.new()
	invite_card.add_child(vb)
	vb.add_theme_constant_override("separation",7)
	invite_title=Social.text(vb,"GAME INVITE",13,GOLD)
	invite_body=Social.text(vb,"",21)
	invite_body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	invite_sub=Social.text(vb,"",13)
	Social.line(vb)
	var options:=HBoxContainer.new()
	vb.add_child(options)
	Social.action(options,"ACCEPT",_on_accept_invite,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Social.action(options,"DECLINE",_on_deny_invite).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	party_banner=_notice(388,16)
	var bar:=HBoxContainer.new()
	party_banner.add_child(bar)
	party_banner_lbl=Social.text(bar,"",13,GOLD)
	party_banner_lbl.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	party_banner_lbl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Social.action(bar,"LEAVE",leave_custom_party)
	toast_panel=_notice(354,24)
	toast_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast_lbl=Social.text(toast_panel,"",14,GOLD)
	toast_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	invite_card.visibility_changed.connect(_arrange)
	party_banner.visibility_changed.connect(_arrange)
	popup=PanelContainer.new()
	root_ui.add_child(popup)
	popup.add_theme_stylebox_override("panel",Social.glass(true,12))
	popup.hide()

func _arrange():
	party_banner.position.y=196 if invite_card.visible else 16
	toast_panel.position.y=party_banner.position.y+(70 if party_banner.visible else 0)

func player_menu(nick: String, id: String, point: Vector2, custom:=false):
	if popup==null or nick.is_empty(): return
	for ch in popup.get_children():
		popup.remove_child(ch)
		ch.queue_free()
	var stack:=VBoxContainer.new()
	stack.custom_minimum_size.x=210
	popup.add_child(stack)
	var name_label:=Social.text(stack,nick,18,Social.GOLD)
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Social.line(stack)
	var invite:=Social.action(stack,"INVITE TO GAME" if custom else "INVITE TO PARTY",func():
		popup.hide()
		if custom: send_invite(nick,Config.game_mode,Config.selected_map_idx,id)
		else: send_party_invite(nick,id))
	invite.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var saved:=is_friend(nick,id)
	var toggle:=Social.action(stack,"REMOVE FRIEND" if saved else "ADD FRIEND",func():
		popup.hide()
		if saved: remove_friend(nick,id)
		else: add_friend(nick,id))
	toggle.alignment=HORIZONTAL_ALIGNMENT_LEFT
	popup.show()
	popup.reset_size()
	popup.position=point.clamp(Vector2.ZERO,(root_ui.size-Vector2(250,160)).max(Vector2.ZERO))

func _input(event: InputEvent) -> void:
	if not popup or not popup.visible: return
	if event.is_action_pressed("ui_cancel"):
		popup.hide()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not popup.get_global_rect().has_point(event.position):
		popup.hide()

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
		if toast_timer <= 0.0 and toast_panel != null:
			toast_panel.visible = false

	# Poll social WebSocket
	if social_ws == null:
		if not endpoint.is_empty() and now >= social_retry:
			_connect_social()
	else:
		social_ws.poll()
		var st := social_ws.get_ready_state()
		if st == WebSocketPeer.STATE_CLOSED:
			social_ws = null
			social_joined = false
			social_retry = now + 4000
		elif st == WebSocketPeer.STATE_OPEN:
			var cur_name := _my_name()
			if not social_joined:
				social_name = cur_name
				social_ws.send_text("SOCIAL #%s %s" % [Profile.get_account_id(), social_name])
				social_joined = true
				social_ping = now + 12000
			elif cur_name != social_name:
				social_name = cur_name
				social_ws.send_text("RENAME " + social_name)
			if now >= social_ping:
				social_ws.send_text("ping")
				social_ping = now + 12000
			while social_ws.get_available_packet_count() > 0:
				var msg := social_ws.get_packet().get_string_from_utf8()
				if msg == "SOCIAL_OK":
					request_online_list()
				elif msg.begins_with("ONLINE "):
					var arr = JSON.parse_string(msg.substr(7))
					if arr is Array:
						online_ids.clear()
						online_names.clear()
						var any_renamed := false
						for entry in arr:
							if entry is Array and entry.size() >= 2:
								var eid := str(entry[0])
								var enm := str(entry[1])
								if not eid.is_empty(): online_ids.append(eid)
								online_names.append(enm.to_lower())
								if _sync_friend_name(eid, enm):
									any_renamed = true
							else:
								online_names.append(str(entry).to_lower())
						if any_renamed:
							_save_friends()
							friends_changed.emit()
						online_updated.emit()
				elif msg.begins_with("RENAMED "):
					var rdata = JSON.parse_string(msg.substr(8))
					if rdata is Array and rdata.size() >= 2:
						if _sync_friend_name(str(rdata[0]), str(rdata[1])):
							_save_friends()
							friends_changed.emit()
				elif msg.begins_with("INVITE_IN "):
					var inv = JSON.parse_string(msg.substr(10))
					if inv is Array and inv.size() == 4:
						_show_invite_popup(str(inv[0]), str(inv[1]), str(inv[2]), int(inv[3]))

	# Poll private Custom Game party WebSocket
	if party_ws != null:
		party_ws.poll()
		var pst := party_ws.get_ready_state()
		if pst == WebSocketPeer.STATE_CLOSED:
			leave_custom_party()
		elif pst == WebSocketPeer.STATE_OPEN:
			if not party_joined:
				party_ws.send_text("MASH3_PRIV %s %s ~%d" % [party_code, _my_name(), Progress.rank()])
				party_joined = true
				party_told = Progress.rank()
				party_ping = now + 4000
				if party_host and not party_pending_cfg.is_empty():
					party_ws.send_text(party_pending_cfg)
					party_pending_cfg = ""
				if party_host and party_view!="": party_ws.send_text(party_view)
			if party_told != Progress.rank():
				party_told = Progress.rank()
				party_ws.send_text("RANK %d" % party_told)
			if now >= party_ping:
				party_ws.send_text("ping")
				party_ping = now + 4000
			while party_ws.get_available_packet_count() > 0:
				var pmsg := party_ws.get_packet().get_string_from_utf8()
				if pmsg == "PARTY_FIND":
					party_view_changed.emit("PARTY_FIND")
				elif pmsg.begins_with("start "):
					var setup = JSON.parse_string(pmsg.substr(6))
					if setup is Array and setup.size() >= 5:
						OnlinePlay.pending = [party_ws, setup]
						played = {"code":party_code,"host":party_host,"host_name":party_host_name}
						party_ws = null
						party_view=""
						leave_custom_party()
						if party_banner != null:
							party_banner.visible = false
						var m_def: Dictionary = Config.MAPS[clampi(int(setup[3]), 0, Config.MAPS.size() - 1)]
						get_node("/root/VideoConfig").load_map_scene(str(m_def["scene"]), str(setup[2]), str(m_def["name"]))
						return
				elif pmsg.begins_with("["):
					_party_room(pmsg)
					if party_ws == null: return

func _party_room(pmsg: String) -> void:
					var data = JSON.parse_string(pmsg)
					if data is Array and data.size() >= 6 and data[5] is Array:
						party_members.clear()
						for nm in data[5]:
							party_members.append(str(nm))
						party_ranks = data[9].map(func(n): return int(n) if n is float else 0) if data.size() >= 10 and data[9] is Array else []
						if not party_host and party_members.size() <= 1:
							leave_custom_party()
							show_toast("HOST LEFT THE PARTY")
							return
						party_confirmed=true
						if party_host and social_ws and social_ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
							for invite in pending_party_invites: social_ws.send_text(invite)
							pending_party_invites.clear()
						_follow_party(data)
						party_updated.emit()
