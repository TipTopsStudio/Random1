extends "res://sunset/menu_sheet.gd"

const Profile = preload("res://sunset/player_profile.gd")
signal back
var input := LineEdit.new()
var hint := Label.new()
var preview := Label.new()
var apply: Button
const Career = preload("res://sunset/career.gd")
var edit: Button
var stats_tab: Button
var stats := Control.new()
var rank_tab: Button
var rank_page := Control.new()
var prestige_button: Button
var reset_button: Button
var sure := false # the first press asks, the second does it
const Progress = preload("res://sunset/progress.gd")
const Badge = preload("res://sunset/rank_badge.gd")

func _init() -> void:
	super("MULTIPLAYER","BARRACKS")

func _ready() -> void:
	super()
	edit = action("CHANGE NAME",start_edit)
	stats_tab = action("STATS",_show_stats)
	rank_tab = action("RANK",_show_rank)
	right.add_child(rank_page)
	rank_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rank_page.hide()
	rank_page.draw.connect(func(): Badge.paint(rank_page,Vector2(84,142),58,Progress.rank()))
	right.add_child(stats)
	stats.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stats.hide()
	style(edit,true,true)
	action("BACK    [ESC]",back.emit,true)
	heading("DISPLAY NAME")
	var form := VBoxContainer.new()
	body.add_child(form)
	form.add_theme_constant_override("separation",14)
	input.max_length = Profile.LIMIT
	input.placeholder_text = "Enter your name"
	input.custom_minimum_size.y = 54
	input.add_theme_font_size_override("font_size",24)
	for state in ["normal","focus","read_only"]:
		var base := wash(Color("18181855" if state != "focus" else "18181885"))
		base.content_margin_left = 16
		input.add_theme_stylebox_override(state,base)
	form.add_child(input)
	form.add_child(hint)
	hint.add_theme_font_size_override("font_size",15)
	apply = Button.new()
	apply.text = "SAVE NAME    [ENTER]"
	apply.custom_minimum_size.y = 46
	style(apply,false,true)
	form.add_child(apply)
	apply.pressed.connect(_save)
	input.text_submitted.connect(func(_value): _save())
	input.text_changed.connect(func(_value): _refresh())
	var gap := Control.new()
	gap.custom_minimum_size.y = 32
	body.add_child(gap)
	heading("LOBBY PREVIEW")
	body.add_child(preview)
	preview.add_theme_color_override("font_color",GOLD)
	preview.add_theme_font_size_override("font_size",21)

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back.emit()

func _stat_label(parent: Control, text: String, x: int, y: int, width: int, pixels: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.size = Vector2(width,pixels+12)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",pixels)
	parent.add_child(label)
	return label

func _tab(button: Button) -> void:
	body.visible = button == edit
	stats.visible = button == stats_tab
	rank_page.visible = button == rank_tab
	for tab in [edit,stats_tab,rank_tab]: style(tab,true,tab == button)
	sure = false

func _show_rank() -> void:
	_tab(rank_tab)
	rank_tab.grab_focus()
	_fill_rank()

func _fill_rank() -> void:
	for child in rank_page.get_children():
		rank_page.remove_child(child)
		child.queue_free()
	rank_page.queue_redraw()
	var code := Progress.rank()
	var way := Progress.player_toward()
	var prestige: int = Progress.player.prestige
	var done: bool = way[0] >= way[1]
	var header := _stat_label(rank_page,"PLAYER RANK",0,0,640,22,WHITE)
	header.size.y = 48
	var band := wash(Color("ffffff27"))
	band.content_margin_left = 16
	header.add_theme_stylebox_override("normal",band)
	_stat_label(rank_page,"FIND GAME",408,10,218,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	_stat_label(rank_page,"LEVEL %d" % (code % 100),176,76,440,38,WHITE)
	_stat_label(rank_page,"PRESTIGE %d OF %d" % [prestige,Progress.TOP_PRESTIGE] if prestige else "NO PRESTIGE YET",178,122,440,16,GOLD)
	var bar := meter(Progress.share(way),GOLD,6.0)
	rank_page.add_child(bar)
	bar.position = Vector2(178,158)
	bar.size = Vector2(446,6)
	var next := "LEVEL 80 COMPLETED" if done else ("%s XP TO " % Progress.count(way[1]-way[0]) + ("LEVEL %d" % (code % 100 + 1) if code % 100 < 80 else "COMPLETE LEVEL 80"))
	_stat_label(rank_page,next,178,170,300,15,WHITE)
	_stat_label(rank_page,"%s / %s" % [Progress.count(way[0]),Progress.count(way[1])],424,170,200,15,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	var facts := [["RANK XP",Progress.count(Progress.player.xp)],["LIFETIME XP",Progress.count(Progress.lifetime_xp())],["PRESTIGE AT",Progress.count(Progress.PRESTIGE_XP)]]
	var opening := Progress.next_opening()
	if opening:
		_stat_label(rank_page,"NEXT AT LEVEL %d     " % opening + ",  ".join(Progress.opens_at(opening).map(func(item): return item.def.name)).to_upper(),178,198,446,14,GOLD)
	for i in 3:
		_stat_label(rank_page,facts[i][0],16+i*212,236,200,14,WHITE)
		_stat_label(rank_page,facts[i][1],16+i*212,259,200,26,GOLD)
	prestige_button = Button.new()
	prestige_button.custom_minimum_size = Vector2(640,46)
	prestige_button.position = Vector2(0,330)
	prestige_button.size = Vector2(640,46)
	prestige_button.disabled = not Progress.can_prestige()
	prestige_button.text = "MAXIMUM PRESTIGE" if prestige == Progress.TOP_PRESTIGE else ("PRESS AGAIN TO ENTER PRESTIGE %d" if sure else "ENTER PRESTIGE %d") % (prestige+1)
	style(prestige_button,false,sure)
	prestige_button.pressed.connect(_prestige)
	rank_page.add_child(prestige_button)
	var gift := "an unlock token and class slot %d" % (Progress.CLASS_SLOTS+prestige+1) if prestige < 5 else "an unlock token"
	var note := "Back to level 1 and the basic classes. Items and weapon levels lock again.\nYou get %s. Camos, Pro perks and stats stay." % gift
	if prestige == Progress.TOP_PRESTIGE: note = "The last prestige. Level 80 is completed at %s lifetime XP." % Progress.count(Progress.PRESTIGE_XP*(Progress.TOP_PRESTIGE+1))
	_stat_label(rank_page,note,16,388,620,15,DIM).size.y = 48
	_stat_label(rank_page,"UNLOCK TOKENS     %d" % Progress.tokens(),16,444,200,15,GOLD if Progress.tokens() else WHITE)
	_stat_label(rank_page,"CLASS SLOTS     %d" % Progress.class_slots(),228,444,180,15,WHITE)
	if Progress.tokens(): _stat_label(rank_page,"USE IN CREATE A CLASS",408,444,218,15,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	_stat_label(rank_page,"Player XP comes from Find Game matches, with or without bots.",16,486,620,15,DIM)

func _prestige() -> void:
	if sure and Progress.prestige_up():
		var loadout := load("res://sunset/loadout.gd")
		loadout.play_custom(false) # back to the basic classes
		loadout.select_class(loadout.active_class_idx) # without what is locked now
		sure = false
	else:
		sure = Progress.can_prestige()
	_fill_rank()
	if prestige_button.disabled: rank_tab.grab_focus()
	else: prestige_button.grab_focus()

func _show_stats() -> void:
	_tab(stats_tab)
	stats_tab.grab_focus()
	_fill_stats()

func _fill_stats() -> void:
	reset_button = null
	for child in stats.get_children():
		stats.remove_child(child)
		child.queue_free()
	var cfg := Career.read()
	if cfg == null:
		_stat_label(stats,"Could not load your stats.",16,10,600,19,WHITE)
		return
	var kills := int(cfg.get_value("career","kills",0))
	var deaths := int(cfg.get_value("career","deaths",0))
	var seconds := int(cfg.get_value("career","ms",0))/1000
	var time := "%02d:%02d:%02d" % [seconds/3600,seconds/60%60,seconds%60]
	var header := _stat_label(stats,"COMBAT RECORD",0,0,640,22,WHITE)
	header.size.y = 48
	var band := wash(Color("ffffff27"))
	band.content_margin_left = 16
	header.add_theme_stylebox_override("normal",band)
	_stat_label(stats,"FIND GAME",408,10,218,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var values := [Career.ratio(kills,deaths),time,str(cfg.get_value("career","matches",0)),str(cfg.get_value("career","wins",0))]
	var captions := ["K/D","TIME PLAYED","MATCHES PLAYED","MATCHES WON"]
	for i in 4:
		var x: int = [16,142,326,504][i]
		_stat_label(stats,captions[i],x,67,158,14,WHITE)
		_stat_label(stats,values[i],x,92,158,29,GOLD)
	_stat_label(stats,"%d KILLS     /     %d DEATHS" % [kills,deaths],16,141,370,15,DIM)
	reset_button = Button.new()
	reset_button.custom_minimum_size = Vector2(236,36)
	reset_button.position = Vector2(404,137)
	reset_button.size = Vector2(236,36)
	reset_button.disabled = cfg.get_sections().is_empty()
	reset_button.text = "PRESS AGAIN TO RESET" if sure else "RESET STATS"
	style(reset_button,false,sure)
	reset_button.add_theme_font_size_override("font_size",15)
	reset_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	reset_button.pressed.connect(_reset_stats)
	stats.add_child(reset_button)
	_stat_label(stats,"TOP WEAPONS",16,191,350,19,WHITE)
	_stat_label(stats,"KILLS",380,194,118,15,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	_stat_label(stats,"K/D",510,194,114,15,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := Career.leaders(cfg)
	for i in 3:
		var y := 229+i*80
		var line := ColorRect.new()
		line.color = LINE
		line.position.y = y
		line.size = Vector2(640,1)
		stats.add_child(line)
		_stat_label(stats,"0%d" % (i+1),16,y+24,36,16,GOLD)
		if i >= rows.size():
			_stat_label(stats,"—",210,y+22,100,20,DIM)
			continue
		var row: Dictionary = rows[i]
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(55,y+8)
		pic.size = Vector2(136,64)
		pic.texture = load("res://sunset/portraits/%s.png" % row.key)
		stats.add_child(pic)
		_stat_label(stats,row.name,210,y+22,204,19,WHITE)
		_stat_label(stats,str(row.kills),416,y+22,82,20,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
		_stat_label(stats,Career.ratio(row.kills,row.deaths),510,y+22,114,20,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var note := "This clears everything on this page. Rank, weapon levels and camos stay." if sure else "Complete a Find Game match to start your record." if rows.is_empty() else "Ranked by kills. Weapon K/D counts deaths while equipped."
	_stat_label(stats,note,16,486,620,15,DIM)

# The first press asks, the second clears the record.
func _reset_stats() -> void:
	sure = not sure
	if not sure and not Career.reset(): return
	_fill_stats()
	if reset_button and not reset_button.disabled: reset_button.grab_focus()
	else: stats_tab.grab_focus()

func start_edit() -> void:
	_tab(edit)
	input.text = Profile.saved_name
	input.grab_focus()
	input.select_all()
	_refresh()

func _refresh() -> void:
	var value := input.text.strip_edges()
	apply.disabled = not Profile.valid(value)
	hint.text = "    1-16 characters. Use letters, numbers, spaces, periods, _ or -."
	hint.add_theme_color_override("font_color",GOLD if apply.disabled and not input.text.is_empty() else WHITE)
	preview.text = "    01      " + (Profile.display() if apply.disabled else value)

func _save() -> void:
	if apply.disabled:
		return
	if Profile.save(input.text.strip_edges()):
		back.emit()
	else:
		hint.text = "    Couldn't save your name. Check that the profile folder is writable."
