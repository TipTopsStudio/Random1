extends Control

const Profile = preload("res://sunset/player_profile.gd")
const Config = preload("res://sunset/loadout.gd")
const Sheet = preload("res://sunset/menu_sheet.gd")
const MIN_PLAYERS := 6
const MAX_PLAYERS := 12
const MOST := Config.Party.CROWD
# A With Bots lobby that has no server keeps the same times.
const BOT_WAIT := 25000
const BOT_COUNTDOWN := 10000
const REST := 45000 # between two matches

static var again := {} # after a match: the mode, and the connection to the lobby it came from

signal edit_class
signal open_settings
signal leave
signal roster_ready(mode: String, map_index: int)

var layout := Sheet.new("PUBLIC MATCH","")
var mode := "tdm"
var with_bots := false
var map_index := -1
var preview := TextureRect.new()
var caption := Label.new()
var mode_badge := Label.new()
var status := Label.new()
var count := Label.new()
var rows: Array[Label] = []
var row_raw_names: Array[String] = []
var row_account_ids: Array[String] = []

var roster_count := 1
var fill_bots_active := false
var solo_fill_end_ms := 0
var bots_at_ms := 0
var server_wait := -1 # seconds until the server adds bots
static var local_map := -1
var next_dot_ms := 0
var dev_menu: PanelContainer
var dev_fill_btn: Button
var first: Button
var ready_to_start := false
var offline := Label.new()
var skip: Button
var socket: WebSocketPeer
var endpoint := ""
var active := false
var joined := false
var next_ping := 0
var deadline := 0
var retry := 0
var host := false

const Progress = preload("res://sunset/progress.gd")
const Badge = preload("res://sunset/rank_badge.gd")
var row_ranks := []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(layout)
	layout.title.add_theme_font_size_override("font_size",29)
	first = layout.action("CREATE A CLASS",edit_class.emit)
	layout.action("SETTINGS",open_settings.emit)
	skip = layout.action("VOTE TO SKIP MAP",vote)
	skip.visible = Config.MAPS.size() > 1
	layout.action("LEAVE LOBBY    [ESC]",leave.emit,true)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.position = Vector2(52,332)
	preview.size = Vector2(300,169)
	layout.stage.add_child(preview)
	layout.stage.add_child(caption)
	caption.position = Vector2(52,467)
	caption.size = Vector2(300,34)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_theme_font_size_override("font_size",17)
	var fade := Sheet.wash(Color("101010de"),true)
	fade.content_margin_right = 12
	caption.add_theme_stylebox_override("normal",fade)
	layout.stage.add_child(mode_badge)
	mode_badge.position = Vector2(64,467)
	mode_badge.size = Vector2(180,34)
	mode_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mode_badge.add_theme_font_size_override("font_size",13)
	mode_badge.add_theme_color_override("font_color",Sheet.GOLD)
	var roster := VBoxContainer.new()
	layout.stage.add_child(roster)
	roster.position = Vector2(655,86)
	roster.custom_minimum_size.x = 424
	roster.add_theme_constant_override("separation",4)
	var header := HBoxContainer.new()
	roster.add_child(header)
	header.add_child(status)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size",17)
	header.add_child(count)
	count.add_theme_color_override("font_color",Sheet.GOLD)
	for i in MOST:
		var row := Label.new()
		roster.add_child(row)
		rows.append(row)
		row.custom_minimum_size.y = 32
		var profile := preload("res://sunset/player_card.gd").new()
		profile.name = "Profile"
		row.add_child(profile)
		row_raw_names.append("")
		row_account_ids.append("")
		row.clip_text = true
		row.draw.connect(_draw_rank.bind(i))
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := Sheet.wash(Color("13131368" if i == 0 else "1818182d"))
		bg.content_margin_left = 16
		bg.content_margin_top = 6
		row.add_theme_stylebox_override("normal",bg)
		row.add_theme_color_override("font_color",Sheet.GOLD if i == 0 else Color("ecece4cc"))
		row.mouse_entered.connect(_on_row_hover.bind(i, true))
		row.mouse_exited.connect(_on_row_hover.bind(i, false))
		row.gui_input.connect(_on_row_input.bind(i))

	offline.text = "SEARCHING..."
	_load_address()
	set_process(false)
	offline.add_theme_font_size_override("font_size",13)
	offline.add_theme_color_override("font_color",Sheet.GOLD)
	offline.position = Vector2(655,585)
	layout.stage.add_child(offline)
	_build_dev_menu()
	update_roster({1:Profile.display()})

func _build_dev_menu() -> void:
	dev_menu = PanelContainer.new()
	dev_menu.visible = false
	dev_menu.position = Vector2(410, 200)
	dev_menu.custom_minimum_size = Vector2(360, 180)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.95)
	style.border_color = Sheet.GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	dev_menu.add_theme_stylebox_override("panel", style)
	layout.stage.add_child(dev_menu)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	dev_menu.add_child(vb)
	var hdr := Label.new()
	hdr.text = "LOBBY OPTIONS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 19)
	hdr.add_theme_color_override("font_color", Sheet.GOLD)
	vb.add_child(hdr)
	var sub := Label.new()
	sub.text = "The lobby host can fill empty slots with bots."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("d8d8d0cc"))
	vb.add_child(sub)
	dev_fill_btn = Button.new()
	dev_fill_btn.text = "FILL LOBBY WITH BOTS"
	dev_fill_btn.custom_minimum_size = Vector2(0, 42)
	dev_fill_btn.pressed.connect(_on_fill_lobby_bots)
	vb.add_child(dev_fill_btn)
	var close_btn := Button.new()
	close_btn.text = "CLOSE   [/]"
	close_btn.custom_minimum_size = Vector2(0, 34)
	close_btn.pressed.connect(func(): dev_menu.visible = false)
	vb.add_child(close_btn)

func _input(event: InputEvent) -> void:
	if not visible or not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not with_bots and (event.keycode == KEY_SLASH or event.physical_keycode == KEY_SLASH or event.unicode == 47):
			dev_menu.visible = not dev_menu.visible
			if dev_menu.visible and dev_fill_btn != null:
				dev_fill_btn.grab_focus()
			get_viewport().set_input_as_handled()
		elif dev_menu.visible and event.keycode == KEY_ESCAPE:
			dev_menu.visible = false
			get_viewport().set_input_as_handled()

func _on_fill_lobby_bots() -> void:
	dev_menu.visible = false
	if not endpoint.is_empty():
		if joined and host and socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
			socket.send_text("remove_bots" if fill_bots_active else "fill_bots")
		return
	# Only an offline solo lobby owns its own clock.
	if fill_bots_active:
		solo_fill_end_ms=0
		fill_bots_active=false
		update_roster({1:Profile.display()})
		return
	fill_bots_active=true
	solo_fill_end_ms = Time.get_ticks_msec() + 30000
	update_roster({1: Profile.display()})
	status.text = "MATCH STARTS IN 30"

var answered := false # the server sent something on this connection

func _load_address() -> void:
	var path := OS.get_executable_path().get_base_dir().path_join("lobby.txt")
	if FileAccess.file_exists(path.get_base_dir().path_join("host-lobby.flag")):
		endpoint = "ws://127.0.0.1:28746"
	elif FileAccess.file_exists(path):
		endpoint = FileAccess.get_file_as_string(path).strip_edges()
	if not endpoint.begins_with("wss://") and not endpoint.begins_with("ws://127.0.0.1:"):
		endpoint = ""

func choose(new_mode: String, bots: bool) -> void:
	mode = new_mode if new_mode in Config.Party.FIND else "tdm"
	with_bots = bots
	layout.kicker.text = "PUBLIC MATCH   /   WITH BOTS" if bots else "PUBLIC MATCH"

func seats() -> int:
	return Config.Party.seats(mode) if with_bots or mode == "infected" else MAX_PLAYERS

# Eighteen names need lower rows than twelve.
func _fit_rows() -> void:
	var many := seats() > MAX_PLAYERS
	rows[0].get_parent().add_theme_constant_override("separation",2 if many else 4)
	offline.position.y = 600 if many else 585 # below the opened card of the last row
	for row in rows:
		row.custom_minimum_size.y = 23 if many else 32
		row.get_node("Profile").collapsed = row.custom_minimum_size.y
		row.add_theme_font_size_override("font_size",13 if many else 16)
		row.get_theme_stylebox("normal").content_margin_top = 2 if many else 6
		row.size.y = 0

func _show_pick() -> void:
	var level: Dictionary = Config.MAPS[map_index]
	var mode_name := Config.get_mode_display_name(mode)
	_fit_rows()
	layout.title.text = mode_name
	layout.title.add_theme_font_size_override("font_size",29 if mode_name.length() < 16 else 25)
	mode_badge.text = mode_name
	caption.text = level.name
	preview.texture = level.get("preview")

func _refresh_searching_dots(now := -1) -> void:
	var t := now if now >= 0 else Time.get_ticks_msec()
	var bot_target: int = Config.Party.seats(mode)
	var start_idx := maxi(roster_count, bot_target if fill_bots_active else roster_count)
	for i in range(start_idx,seats()):
		var period := 360 + ((i * 73) % 220)
		var phase := i * 191 + (i % 3) * 127
		var dots := ".".repeat(1 + (int((t + phase) / period) % 3))
		var txt := "%02d      Searching%s" % [i+1,dots]
		if rows[i].text != txt:
			rows[i].text = txt

func _on_row_hover(i: int, inside: bool) -> void:
	if i < 0 or i >= rows.size():
		return
	var can_add := i < row_raw_names.size() and not row_raw_names[i].is_empty()
	# The relay deliberately omits the friendship target for our own seat.
	var profile_name := row_raw_names[i] if can_add else Profile.display()
	rows[i].get_node("Profile").expand(inside and i < roster_count,profile_name,row_ranks[i] if i < row_ranks.size() else 0)
	rows[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (inside and can_add) else Control.CURSOR_ARROW
	var bg := Sheet.wash(Color("2b261888") if (inside and i < roster_count) else Color("13131368" if i == 0 else "1818182d"))
	bg.content_margin_left = 16
	bg.content_margin_top = 2 if seats() > MAX_PLAYERS else 6
	rows[i].add_theme_stylebox_override("normal", bg)

func _on_row_input(event: InputEvent, i: int) -> void:
	if i < 0 or i >= row_raw_names.size() or row_raw_names[i].is_empty():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var fs = get_node_or_null("/root/FriendsService")
		if fs: fs.player_menu(row_raw_names[i],row_account_ids[i] if i<row_account_ids.size() else "",get_global_mouse_position())
		get_viewport().set_input_as_handled()

# Occupied slots include bots explicitly enabled by the lobby host.
# Everybody's rank at the right end of their row.
func _draw_rank(i: int) -> void:
	if i < row_ranks.size() and not rows[i].get_node("Profile").visible:
		Badge.paint(rows[i],Vector2(rows[i].size.x-24,rows[i].size.y*0.5),9 if seats() > MAX_PLAYERS else 13,row_ranks[i])

func update_roster(players_by_peer: Dictionary, raw_by_peer: Dictionary = {}, ids_by_peer: Dictionary = {}, rank_by_peer: Dictionary = {}) -> void:
	var keys := players_by_peer.keys().slice(0,maxi(MAX_PLAYERS,seats()))
	var names := players_by_peer.values().slice(0,maxi(MAX_PLAYERS,seats()))
	roster_count = names.size()
	row_ranks = keys.map(func(key): return Progress.rank() if roster_count == 1 else int(rank_by_peer.get(key,0)))
	for row in rows: row.queue_redraw()
	dev_fill_btn.disabled = not endpoint.is_empty() and not host
	dev_fill_btn.text = "REMOVE BOTS" if fill_bots_active else "FILL LOBBY WITH BOTS"
	var bot_target: int = Config.Party.seats(mode)
	var eff_count := maxi(roster_count, bot_target) if fill_bots_active else roster_count
	var needed := maxi(0,MIN_PLAYERS-eff_count)
	count.text = "%d / %d" % [eff_count,seats()]
	status.text = "WAITING FOR %d MORE PLAYER%s" % [needed,"" if needed == 1 else "S"] if needed else "LOBBY READY"
	for i in rows.size():
		rows[i].visible = i < seats()
		if i < names.size():
			rows[i].text = "%02d      %s" % [i+1,names[i]]
			row_raw_names[i] = str(raw_by_peer.get(keys[i], ""))
			row_account_ids[i] = str(ids_by_peer.get(keys[i], ""))
		elif fill_bots_active and i < bot_target:
			rows[i].text = "%02d      Bot %d" % [i+1, i - names.size() + 1]
			row_raw_names[i] = ""
			row_account_ids[i] = ""
		else:
			row_raw_names[i] = ""
			row_account_ids[i] = ""
		if get_viewport().gui_get_hovered_control() == rows[i]:
			_on_row_hover(i,true)
	_refresh_searching_dots()
	var was_ready := ready_to_start
	ready_to_start = needed == 0
	if ready_to_start and not was_ready and not mode.is_empty():
		roster_ready.emit(mode,map_index)

func search() -> void:
	disconnect_lobby()
	map_index = maxi(local_map,0)
	_show_pick()
	active = true
	fill_bots_active = false
	solo_fill_end_ms = 0
	if with_bots: bots_at_ms = Time.get_ticks_msec()+BOT_WAIT
	next_dot_ms = 0
	if dev_menu != null:
		dev_menu.visible = false
	_load_address()
	update_roster({1:Profile.display()})
	set_process(true)
	if endpoint.is_empty():
		offline.text = "OFFLINE   /   RELAY NOT CONFIGURED"
		skip.disabled = true
		if with_bots: _tick_local(Time.get_ticks_msec())
		return
	_connect_relay()

# The same lobby after a match, with the same people in it.
func resume() -> void:
	var from := again
	again = {}
	choose(from.mode,from.bots)
	var kept: WebSocketPeer = from.get("socket")
	if kept and kept.get_ready_state() == WebSocketPeer.STATE_OPEN:
		disconnect_lobby()
		map_index = maxi(local_map,0)
		_show_pick()
		active = true
		next_dot_ms = 0
		update_roster({1:Profile.display()})
		socket = kept
		joined = true
		answered = true
		told_rank = -1
		next_ping = 0
		deadline = Time.get_ticks_msec()+15000
		offline.text = ""
		set_process(true)
		for msg in from.mail: _take(msg)
		return
	search()
	if endpoint.is_empty():
		# The bots never left.
		bots_at_ms = 0
		fill_bots_active = true
		solo_fill_end_ms = Time.get_ticks_msec()+REST
		update_roster({1:Profile.display()})

var told_rank := -1

func _connect_relay() -> void:
	socket = WebSocketPeer.new()
	answered = false
	socket.inbound_buffer_size = 524288
	socket.max_queued_packets = 256
	offline.text = "CONNECTING TO LOBBY..."
	skip.disabled = true
	deadline = Time.get_ticks_msec()+10000
	if socket.connect_to_url(endpoint) != OK:
		_retry()

func disconnect_lobby() -> void:
	active = false
	fill_bots_active = false
	solo_fill_end_ms = 0
	bots_at_ms = 0
	if dev_menu != null:
		dev_menu.visible = false
	set_process(false)
	_close()

func _exit_tree() -> void:
	disconnect_lobby()

func _close() -> void:
	if socket:
		socket.close()
		socket = null
	joined = false
	server_wait = -1
	host = false
	skip.text = "VOTE TO SKIP MAP"
	skip.disabled = false

func _retry() -> void:
	# An older server takes the connection, does not know the request and hangs up without a word.
	var refused := joined and not answered and socket != null and socket.get_ready_state() == WebSocketPeer.STATE_CLOSED
	_close()
	if with_bots:
		# Nobody can be reached. The bots still come.
		if bots_at_ms == 0 and solo_fill_end_ms == 0:
			fill_bots_active = false
			bots_at_ms = Time.get_ticks_msec()+BOT_WAIT
	else:
		fill_bots_active=false
	retry = Time.get_ticks_msec()+3000
	update_roster({1:Profile.display()})
	skip.disabled = true
	offline.text = "SERVER NEEDS THE NEW VERSION   /   RETRYING..." if refused else "RELAY UNAVAILABLE   /   RETRYING..."

func vote() -> void:
	if joined and socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text("vote")

# The lobby's own clock, while no server runs it. True once the match loads.
func _tick_local(now: int) -> bool:
	if bots_at_ms > 0:
		if now < bots_at_ms:
			status.text = "BOTS JOIN IN %d" % ceili((bots_at_ms-now)/1000.0)
			return false
		bots_at_ms = 0
		fill_bots_active = true
		solo_fill_end_ms = now+BOT_COUNTDOWN
		update_roster({1:Profile.display()})
	if solo_fill_end_ms == 0: return false
	if now < solo_fill_end_ms:
		status.text = "MATCH STARTS IN %d" % ceili((solo_fill_end_ms-now)/1000.0)
		return false
	disconnect_lobby()
	local_map = (map_index+1) % Config.MAPS.size()
	Config.game_mode = mode
	Config.selected_map_idx = map_index
	Config.bot_count = Config.Party.seats(mode)-1
	Config.bots_start_enabled = true
	var level: Dictionary = Config.MAPS[map_index]
	get_node("/root/VideoConfig").load_map_scene(str(level["scene"]),mode,str(level["name"]),true)
	return true

func _process(_delta: float) -> void:
	if not active:
		return
	var now := Time.get_ticks_msec()
	if now >= next_dot_ms:
		next_dot_ms = now + 70
		_refresh_searching_dots(now)
	if _tick_local(now): return
	if endpoint.is_empty():
		return
	if socket == null:
		if now >= retry:
			_connect_relay()
		return
	socket.poll()
	if now > deadline or socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_retry()
		return
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not joined:
		var fs := get_node_or_null("/root/FriendsService")
		var ptag: String = (" @" + str(fs.party_code)) if (fs != null and not str(fs.party_code).is_empty()) else ""
		var atag := " #" + Profile.get_account_id()
		socket.send_text("MASH4 %s %d " % [mode,int(with_bots)] + Profile.saved_name + " ~%d" % Progress.rank() + atag + ptag)
		joined = true
		told_rank = Progress.rank()
		next_ping = now+4000
	if told_rank != Progress.rank():
		told_rank = Progress.rank()
		socket.send_text("RANK %d" % told_rank)
	if now >= next_ping:
		socket.send_text("ping")
		next_ping = now+4000
	while socket and socket.get_available_packet_count():
		var msg := socket.get_packet().get_string_from_utf8()
		deadline = now+15000
		answered = true
		_take(msg)

func _take(msg: String) -> void:
		if not active: return
		if msg.begins_with("start "):
			var setup = JSON.parse_string(msg.substr(6))
			if not setup is Array or setup.size()<5 or not setup[1] is Array or setup[1].size()<1 or setup[1].size()>MOST or not setup[2] in Config.Party.FIND:
				_retry()
				return
			if int(setup[0]) not in range(setup[1].size()) or int(setup[3]) not in range(Config.MAPS.size()):
				_retry()
				return
			var link = preload("res://sunset/online_play.gd")
			link.pending = [socket,setup,"find_game",with_bots]
			socket = null
			active = false
			set_process(false)
			var m_def: Dictionary = Config.MAPS[int(setup[3])]
			if get_node("/root/VideoConfig").load_map_scene(str(m_def["scene"]), str(setup[2]), str(m_def["name"]))!=OK:
				link.pending.clear()
				search()
			return
		if msg != "pong":
			_sync_room(msg)

func _sync_room(msg: String) -> void:
	var data = JSON.parse_string(msg)
	if not data is Array or data.size() < 7 or not data[5] is Array or not data[0] is float or not data[1] is Array or not data[3] is float or not data[4] is Array:
		return
	var ids: Array = data[1]
	var votes: Array = data[4]
	if ids.is_empty() or ids.size() > MOST or not ids.has(data[0]):
		return
	if not data[2] in Config.Party.FIND or int(data[3]) < 0 or int(data[3]) >= Config.MAPS.size():
		return
	var aids: Array = data[7] if (data.size() >= 8 and data[7] is Array) else []
	var roster := {}
	var raw_roster := {}
	var id_roster := {}
	for id in ids:
		if not id is float or roster.has(id):
			return
		if data[5].size() != ids.size():
			return
		var idx := roster.size()
		var nickname = data[5][idx]
		var label := Profile.display() if id == data[0] else "Player %d" % int(id)
		var raw_name := ""
		if nickname is String and Profile.valid(nickname):
			label = nickname + ("   (You)" if id == data[0] else "")
			if id != data[0]:
				raw_name = nickname
		elif id != data[0]:
			raw_name = label
		roster[id] = label
		raw_roster[id] = raw_name
		id_roster[id] = str(aids[idx]) if (id != data[0] and idx < aids.size()) else ""
	mode = data[2]
	map_index = int(data[3])
	_show_pick()
	bots_at_ms = 0
	solo_fill_end_ms = 0
	server_wait = int(data[9]) if data.size()>=10 else -1
	host = ids[0] == data[0]
	offline.text = ""
	skip.disabled = votes.has(data[0])
	var skip_req := maxi(5, floori(ids.size() / 2.0) + 1)
	skip.text = "VOTE TO SKIP MAP" if votes.is_empty() else "VOTE TO SKIP MAP   %d / %d" % [votes.size(), skip_req]
	fill_bots_active = data.size()>=9 and data[8]==true
	var rank_roster := {}
	if data.size() >= 11 and data[10] is Array and data[10].size() == ids.size():
		for i in ids.size():
			if data[10][i] is float: rank_roster[ids[i]] = int(data[10][i])
	update_roster(roster, raw_roster, id_roster, rank_roster)
	if server_wait > 0:
		status.text = "BOTS JOIN IN %d" % server_wait
	elif int(data[6]) > 0:
		status.text = "MATCH STARTS IN %d" % int(data[6])

