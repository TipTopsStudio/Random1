extends Control
const Config = preload("res://sunset/loadout.gd")
const Sheet = preload("res://sunset/menu_sheet.gd")
const Social = preload("res://sunset/social_ui.gd")
const Profile = preload("res://sunset/player_profile.gd")
const GOLD := Sheet.GOLD
const MUTED := Color("e3e4df")
const TABS := ["GAME MODE","GAME SETTINGS","BOTS"]
const MODES := Config.Party.PUBLIC + Config.Party.MODES
const RULES := ["Fight for the most kills.","Each kill adds to your team score.","Capture and hold A, B and C.","Throwing knives reset enemy scores.","Master 20 guns. Melee demotes.","Three lives. One round. Most points wins.","One falls ill. Survive five minutes."]
const BOT_NAMES := ["Mason","Woods","Hudson","Harper","Salazar","Section","Menendez","Farid","Hendricks","Crosby","Anderson","Weaver","Bowman","Lynch","Briggs","Reyes","Foster"]
var menu
var layout := Sheet.new("PRIVATE MATCH","CUSTOM GAME")
var selected_tab := -1
var tabs: Array[Button]=[]
var pages: Array[VBoxContainer]=[]
var modes: Array[Button]=[]
var fields := {}
var difficulty: OptionButton
var party_note := Label.new()
var score_label: Label
var team_row: Control
var enemy_label: Label
var roster_hint: Label
var lock_changes := false
var invite_panel := PanelContainer.new()
var invite_list: VBoxContainer
var start: Button
var invite: Button
var title: Label
var roster := VBoxContainer.new()
var count: Label
var caption: Label
var mode_badge: Label
var summary: Label
var preview := TextureRect.new()

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(layout)
	layout.rail.position.y=145
	start=layout.action("START GAME",menu._on_play_pressed)
	start.add_theme_color_override("font_color",GOLD)
	for i in 3:
		var b:=layout.action(["CHANGE GAME MODE","CHANGE GAME SETTINGS","BOTS"][i],open_tab.bind(i))
		tabs.append(b)
	invite=layout.action("INVITE",open_tab.bind(3))
	layout.action("CREATE A CLASS",menu._open_lobby_class)
	for b in layout.rail.get_children():
		b.custom_minimum_size.y=35
	layout.action("BACK    [ESC]",_back,true)
	preview.position=Vector2(71,387)
	preview.size=Vector2(281,139)
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layout.stage.add_child(preview)
	caption=_label(preview,"",16,Sheet.WHITE,0,104)
	caption.size=Vector2(281,35)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var fade:=Sheet.wash(Color("141310ef"),true)
	fade.content_margin_right=12
	caption.add_theme_stylebox_override("normal",fade)
	mode_badge=_label(preview,"",13,Sheet.GOLD,12,104)
	mode_badge.size=Vector2(165,35)
	mode_badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var frame:=layout.right
	frame.position=Vector2(397,144)
	frame.size=Vector2(357,376)
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	layout.body.custom_minimum_size.x=357
	title=layout.heading("")
	title.add_theme_font_size_override("font_size",17)
	for i in 3:
		var page:=VBoxContainer.new()
		page.add_theme_constant_override("separation",4 if i == 0 else 6)
		layout.body.add_child(page)
		pages.append(page)
	for i in MODES.size():
		var choice:=_button(pages[0],Config.get_mode_display_name(MODES[i]),0,0,344,50)
		_label(choice,RULES[i],13,MUTED,16,28)
		choice.pressed.connect(_select_mode.bind(MODES[i]))
		modes.append(choice)
	score_label=_setting(pages[1],"score","KILLS TO WIN",1,999)
	_setting(pages[1],"time","MINUTES",1,60)
	party_note.add_theme_font_size_override("font_size",15)
	pages[1].add_child(party_note)
	team_row=_setting(pages[2],"team","TEAM BOTS",0,Config.MAX_TEAM_BOTS).get_parent()
	enemy_label=_setting(pages[2],"enemy","ENEMY BOTS",0,Config.MAX_ENEMY_BOTS)
	var diff_row:=_row(pages[2],"DIFFICULTY")
	difficulty=OptionButton.new()
	difficulty.custom_minimum_size=Vector2(170,44)
	for level in Config.BOT_DIFF_NAMES: difficulty.add_item(level)
	Sheet.style(difficulty)
	difficulty.add_theme_font_size_override("font_size",14)
	difficulty.item_selected.connect(_set_difficulty)
	diff_row.get_parent().add_child(difficulty)
	roster_hint=_label(pages[2],"",14,MUTED,0,0)
	roster_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(invite_panel)
	invite_panel.size=Vector2(357,370)
	invite_panel.add_theme_stylebox_override("panel",Social.glass(false,12))
	invite_list=Social.friends(invite_panel,close_tab,true)
	var header:=_label(layout.stage,"PLAYERS",17,Sheet.WHITE,786,81)
	header.size=Vector2(314,27)
	count=_label(header,"",15,GOLD,0,1)
	count.size.x=314
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	roster.position=Vector2(786,111)
	roster.custom_minimum_size.x=314
	roster.add_theme_constant_override("separation",3)
	layout.stage.add_child(roster)
	summary=_label(layout.stage,"",14,MUTED,786,563)
	summary.size.x=314
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var fs=get_node_or_null("/root/FriendsService")
	if fs:
		fs.friends_changed.connect(_refresh_invite_list)
		fs.online_updated.connect(_refresh_invite_list)
		fs.party_updated.connect(refresh)
	refresh()

func _back():
	if selected_tab>=0: close_tab()
	else: menu._show_screen(menu.Screen.MAIN)

func close_tab():
	var previous:=selected_tab
	selected_tab=-1
	refresh()
	if previous>=0 and is_visible_in_tree():
		(invite if previous==3 else tabs[previous]).grab_focus()

func open_tab(index:int):
	if selected_tab==index:
		close_tab()
		return
	selected_tab=index
	refresh()
	if index==3:
		var fs=get_node_or_null("/root/FriendsService")
		if fs: fs.request_online_list()
		_refresh_invite_list()
	layout.right.modulate.a=0.3
	create_tween().tween_property(layout.right,"modulate:a",1.0,0.12)

func _refresh_invite_list():
	if is_inside_tree() and invite_panel.visible: Social.populate(invite_list,true)

func _roster():
	if not is_inside_tree(): return
	for child in roster.get_children():
		roster.remove_child(child)
		child.queue_free()
	var fs=get_node_or_null("/root/FriendsService")
	var people: Array=[Profile.display()]
	if fs and fs.party_code!="" and fs.party_members.size()>0: people=fs.party_members.duplicate()
	var guest: bool=fs and fs.party_code!="" and not fs.party_host
	start.disabled=guest
	for b in tabs+[invite]: b.disabled=guest
	layout.kicker.text="CUSTOM LOBBY" if guest else "PRIVATE MATCH"
	var bot_count := Config.bot_count
	if guest and not fs.party_settings.is_empty():
		var cfg: Dictionary = fs.party_settings
		bot_count = cfg.bots
		var level: Dictionary = Config.MAPS[cfg.map]
		preview.texture = level.preview
		caption.text = level.name
		mode_badge.text = Config.get_mode_display_name(cfg.mode)
		var rules := "%d   /   %d MIN" % [cfg.score,cfg.minutes]
		if cfg.mode=="sticks": rules = "NO LIMIT   /   5 MIN"
		if cfg.mode=="chamber": rules = "3 LIVES   /   NO TIMER"
		if cfg.mode=="infected": rules = "SURVIVE   /   10 MIN"
		var detail := "%d BOTS" % cfg.bots if Config.Party.sideless(cfg.mode) else "%d TEAM   /   %d ENEMY" % [cfg.team,cfg.enemy]
		summary.text = "%s   /   %s\n%s   /   %s" % [mode_badge.text,rules,detail,Config.BOT_DIFF_NAMES[cfg.difficulty]]
	var playing: String = fs.party_settings.mode if guest and not fs.party_settings.is_empty() else Config.game_mode
	var most := maxi(12,Config.Party.seats(playing))
	var total:=mini(most,people.size()+bot_count)
	count.text="%d / %d" % [total,most]
	roster.add_theme_constant_override("separation",2 if total>12 else 3)
	for i in total:
		var human:=i<people.size()
		var nick: String =str(people[i]) if human else BOT_NAMES[i-people.size()]
		var tint:=GOLD if i==0 else (Sheet.WHITE if human else MUTED)
		var member:=Social.text(roster,"  %02d     %s" % [i+1,nick],15,tint)
		member.custom_minimum_size.y=23 if total>12 else 31
		if total>12: member.add_theme_font_size_override("font_size",13)
		member.add_theme_stylebox_override("normal",Sheet.wash(Color("15151568" if human else "18181835")))
		var tag:=_label(member,"HOST" if i==0 else ("PARTY" if human else "BOT"),12,tint,0,3 if total>12 else 7)
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		tag.size.x=305
		if human:
			member.mouse_filter=MOUSE_FILTER_STOP
			member.get_theme_stylebox("normal").content_margin_top=2 if total>12 else 6
			var profile := preload("res://sunset/player_card.gd").new()
			profile.name="Profile"
			profile.role=tag
			member.add_child(profile)
			var code: int = Config.Progress.rank() if nick==Profile.display() else (int(fs.party_ranks[i]) if fs and i<fs.party_ranks.size() else 0)
			member.mouse_entered.connect(profile.expand.bind(true,nick,code))
			member.mouse_exited.connect(profile.expand.bind(false,nick))
		if human and fs and nick!=Profile.display():
			member.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
					fs.player_menu(nick,"",get_global_mouse_position(),true))

func _label(parent: Control, value: String, pixels: int, tint: Color, x: float, y: float) -> Label:
	var line := Label.new()
	line.text = value
	line.position = Vector2(x,y)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_color_override("font_color",tint)
	line.add_theme_font_size_override("font_size",pixels)
	parent.add_child(line)
	return line

func _button(parent: Control, caption: String, x: int, y: int, w: int, h: int) -> Button:
	var b := Button.new()
	var wide := w > 100
	b.text = caption
	b.position = Vector2(x,y)
	b.custom_minimum_size = Vector2(w,h)
	Sheet.style(b)
	if not wide:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(b)
	return b

func _row(parent: Control, caption: String) -> Label:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 65
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	var line := _label(row,caption,15,Color.WHITE,0,0)
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	return line

func _setting(parent: Control, key: String, caption: String, low: int, high: int) -> Label:
	var line := _row(parent,caption)
	var row := line.get_parent()
	var minus := _button(row,"−",0,0,36,44)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.step = 1
	field.custom_minimum_size = Vector2(89,44)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.get_line_edit().add_theme_font_size_override("font_size",20)
	field.get_line_edit().select_all_on_focus = true
	field.get_line_edit().add_theme_stylebox_override("normal",Sheet.wash(Color("10101030")))
	field.get_line_edit().add_theme_stylebox_override("focus",Sheet.wash(Color("ffe19236")))
	row.add_child(field)
	var plus := _button(row,"+",0,0,36,44)
	minus.pressed.connect(func(): field.value -= 1)
	plus.pressed.connect(func(): field.value += 1)
	field.value_changed.connect(_change.bind(key))
	fields[key] = field
	return line

func _change(number: float, key: String):
	if lock_changes:
		return
	match key:
		"score": Config.set_active_score_limit(int(number))
		"time": Config.match_minutes = int(number)
		"team": Config.team_bots = int(number)
		"enemy":
			if Config.game_mode == "infected":
				Config.infected_bots = int(number)
			elif Config.game_mode in Config.Party.SOLO:
				Config.ffa_bots = int(number)
			else:
				Config.enemy_bots = int(number)
	var fs := get_node_or_null("/root/FriendsService")
	if fs != null:
		fs.update_custom_cfg(Config.game_mode, Config.selected_map_idx)
	refresh()

func _select_mode(mode: String):
	Config.game_mode = mode
	var fs := get_node_or_null("/root/FriendsService")
	if fs != null:
		fs.update_custom_cfg(Config.game_mode, Config.selected_map_idx)
	refresh()

func _set_difficulty(index: int):
	Config.bot_difficulty = index
	var fs := get_node_or_null("/root/FriendsService")
	if fs != null:
		fs.update_custom_cfg(Config.game_mode, Config.selected_map_idx)
	refresh()

func _highlight(button: Button, chosen: bool):
	var side := tabs.has(button)
	Sheet.style(button,side,chosen)
	for state in ["normal","hover","focus","pressed","hover_pressed"]:
		var style: StyleBox = button.get_theme_stylebox(state)
		style.content_margin_bottom = 24

func refresh():
	lock_changes = true
	var ffa: bool = Config.Party.sideless(Config.game_mode)
	var sick := Config.game_mode == "infected"
	var limit := Config.get_active_score_limit()
	var unit := "POINTS" if Config.game_mode == "dom" else "KILLS"
	layout.right.visible=selected_tab>=0
	layout.body.visible=selected_tab in range(3)
	invite_panel.visible=selected_tab==3
	title.text=TABS[selected_tab] if selected_tab in range(3) else ""
	Sheet.style(invite,true,selected_tab==3)
	preview.texture=Config.get_selected_map().preview
	caption.text=Config.get_selected_map().name
	mode_badge.text=Config.get_mode_display_name()
	summary.text="%s\n%d %s   /   %d MIN" % [Config.get_mode_display_name(),limit,unit,Config.match_minutes]
	var fixed := Config.game_mode in Config.Party.MODES
	fields.score.get_parent().visible = not fixed
	fields.time.get_parent().visible = Config.game_mode not in ["sticks","chamber","infected"]
	party_note.visible = fixed
	if Config.game_mode == "sticks":
		summary.text = "STICKS AND STONES\nNO LIMIT   /   5 MIN"
		party_note.text = "5 MINUTES   /   NO SCORE LIMIT\n\nCrossbow and Ballistic Knife\n10 points per kill\nThrowing knife gives 5 points and\nresets the victim to zero."
	elif Config.game_mode == "chamber":
		summary.text = "ONE IN THE CHAMBER\n3 LIVES   /   NO TIMER"
		party_note.text = "3 LIVES   /   NO TIMER\n\nOne bullet. One hit kills.\nEach kill earns 10 points and a bullet.\nMiss and you must melee.\nLast survivor ends the round.\nHighest score wins."
	elif sick:
		summary.text = "INFECTED\nSURVIVE   /   10 MIN"
		party_note.text = "10 MINUTES   /   UP TO 18 PLAYERS\n\nAfter 15 seconds one player is infected.\nThe first keeps the guns until a kill.\nInfected are fast and only have a knife.\nWhoever they kill joins them.\nSurvivors share one random class.\nOne survivor left at the end wins."
	elif Config.game_mode == "gun":
		summary.text = "GUN GAME\n20 WEAPONS   /   %d MIN" % Config.match_minutes
		party_note.text = "20 WEAPONS\n\nAdvance with each weapon kill.\nMelee sends the victim back one gun.\nWin with the Ballistic Knife projectile."
	_roster()
	for i in pages.size():
		pages[i].visible = i == selected_tab
		Sheet.style(tabs[i],true,i==selected_tab)
	for i in modes.size():
		_highlight(modes[i],Config.game_mode == MODES[i])
		modes[i].text = Config.get_mode_display_name(MODES[i]) + ("     ✓" if Config.game_mode == MODES[i] else "")
	score_label.text = unit + " TO WIN"
	fields.score.value = limit
	fields.time.value = Config.match_minutes
	team_row.visible = not ffa
	fields.team.value = Config.team_bots
	enemy_label.text = "BOTS" if sick else "OPPONENTS" if ffa else "ENEMY BOTS"
	fields.enemy.max_value = Config.Party.CROWD-1 if sick else Config.MAX_FFA_BOTS if ffa else Config.MAX_ENEMY_BOTS
	fields.enemy.value = Config.infected_bots if sick else Config.ffa_bots if ffa else Config.enemy_bots
	difficulty.select(Config.bot_difficulty)
	roster_hint.text = "You can play against up to %d opponents." % Config.MAX_FFA_BOTS if ffa else "You fill one slot. Add up to 5 teammates and 6 opponents for 6 vs 6."
	if sick: roster_hint.text = "Up to 17 bots fill the match to 18."
	lock_changes = false

