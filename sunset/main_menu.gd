extends Control

const Sheet = preload("res://sunset/menu_sheet.gd")

const LoadoutConfig = preload("res://sunset/loadout.gd")

enum Screen { MAIN, CUSTOM_GAME, SETTINGS, CLASS_SELECT, WEAPON_SELECT, CAMO_SELECT, FIND_GAME, BARRACKS, ATTACHMENT_SELECT, MODE_SELECT }
var barracks := preload("res://sunset/barracks.gd").new()

var current_screen: int = Screen.MAIN
var class_return_screen: int = Screen.MAIN
var hovered_slot := "" # "", "primary", "secondary"
var editing_slot := "primary" # "primary" or "secondary"

var backdrop: TextureRect
var main_panel: Control
var home_invite_panel: PanelContainer
var home_invite_list: VBoxContainer
var find_panel := preload("res://sunset/find_game.gd").new()
var mode_panel := preload("res://sunset/mode_select.gd").new()
var settings_return := Screen.MAIN
var custom_panel: Control
var settings_panel: Control
var class_panel: Control
var weapon_panel: Control
var camo_panel: Control

# Settings widgets
var sliders := preload("res://sunset/game_sliders.gd").new()
var set_aim_btn: Button
var set_fps_btn: Button
var set_sprint_btn: Button
var set_replay_btn: Button

# 10-Slot Create-a-Class widgets
var cac_kicker: Label
var class_slot_btns: Array[Dictionary] = []
var cac_title: Label
var token_for := "" # the locked item that was pressed once. The second press spends an unlock token on it.

var primary_card: PanelContainer
var secondary_card: PanelContainer
var primary_name_lbl: Label
var secondary_name_lbl: Label
var primary_cat_lbl: Label
var secondary_cat_lbl: Label
var primary_camo_lbl: Label
var secondary_camo_lbl: Label
var primary_swatch: TextureRect
var secondary_swatch: TextureRect
var primary_hint: Label
var secondary_hint: Label
var lethal_btn: Button
var tactical_btn: Button
var lethal_name_lbl: Label
var lethal_desc_lbl: Label
var tactical_name_lbl: Label
var tactical_desc_lbl: Label
var lethal_icon_rect: TextureRect
var tactical_icon_rect: TextureRect
var perk_name_lbls: Dictionary = {}
var perk_desc_lbls: Dictionary = {}
var perk_icon_rects: Dictionary = {}
var perk_pro_rects: Dictionary = {}
const PERK_COLORS := {"perk1": Color(0.32, 0.72, 1.0), "perk2": Color(1.0, 0.38, 0.34), "perk3": Color(0.42, 0.92, 0.52)}
var keybinds_page: Control
var keybind_btns: Dictionary = {}
var rebinding_action := ""

var weapon_title_lbl: Label
var weapon_cat_tabs: VBoxContainer
var weapon_active_cat := ""
var slot_pictures := {}
const AttachmentPicker = preload("res://sunset/attachment_picker.gd")
var attachment_panel := AttachmentPicker.new()
var attachment_slots := {}
var weapon_grid: GridContainer
var camo_title_lbl: Label
var camo_preview: TextureRect
var camo_grid: GridContainer
var camo_detail: Label
var camo_task: Label
var camo_meter: ColorRect
var level_lines := {} # weapon slot -> its level and the bar below it
const Progress = preload("res://sunset/progress.gd")
const GunPreview = preload("res://sunset/gun_preview.gd")
var gun_previews := {}
var camo_buttons: Array[Dictionary] = []


var display_page := preload("res://sunset/display_panel.gd").new()

func _ready() -> void:
	if "--lobby-relay" in OS.get_cmdline_user_args() and DisplayServer.get_name() == "headless":
		add_child(preload("res://sunset/lobby_relay.gd").new())
		return
	# Only the installed host copy carries the marker. Keep its relay across scene changes.
	if FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join("host-lobby.flag")) and not get_tree().root.has_node("LobbyRelay"):
		var relay := preload("res://sunset/lobby_relay.gd").new()
		relay.name = "LobbyRelay"
		get_tree().root.add_child.call_deferred(relay)
	get_node("/root/VideoConfig").start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preload("res://sunset/player_profile.gd").read()
	LoadoutConfig.load_tuning()
	LoadoutConfig.select_class(LoadoutConfig.active_class_idx)
	LoadoutConfig.apply_audio_settings()
	theme = preload("res://sunset/interface.gd").make_theme()
	_build_ui()
	if LoadoutConfig.return_to_lobby and not find_panel.again.is_empty():
		_rejoin()
	else:
		_show_screen(Screen.CUSTOM_GAME if LoadoutConfig.return_to_lobby else Screen.MAIN)
	find_panel.again = {}
	LoadoutConfig.return_to_lobby = false
	if "--sunset-export-test" in OS.get_cmdline_user_args():
		for item in LoadoutConfig.PRIMARY_WEAPONS + LoadoutConfig.SECONDARY_WEAPONS:
			if _portrait(item) == null:
				get_tree().quit(1)
				return
		print("PASS packaged weapon portraits")
		# Windows can constrain the initial window to the desktop work area.
		if "--verify-uhd" in OS.get_cmdline_user_args():
			get_window().size = Vector2i(3840,2160)
		LoadoutConfig.secondary_weapon = "RPG-7"
		_show_screen(Screen.CUSTOM_GAME)
		var ffa := "--ffa" in OS.get_cmdline_user_args()
		custom_panel.modes[0 if ffa else (2 if "--dom" in OS.get_cmdline_user_args() else 1)].pressed.emit()
		custom_panel.tabs[1].pressed.emit()
		custom_panel.fields.time.value = 7
		custom_panel.fields.score.value = 85
		custom_panel.tabs[2].pressed.emit()
		custom_panel.fields.team.value = 5
		custom_panel.fields.enemy.value = 8 if ffa else 6
		_on_play_pressed.call_deferred()


func _card_style(active: bool) -> StyleBox:
	var s := Sheet.wash(Color("ffe1a22b") if active else Color("1010102c"))
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.075, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	backdrop = TextureRect.new()
	backdrop.texture = preload("res://sunset/avenue.jpg")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_setup_mw2_menu_audio()
	# === 1. MAIN MENU ===
	main_panel = preload("res://sunset/lobby_home.gd").new()
	add_child(main_panel)
	backdrop.material = main_panel.sky.material
	backdrop.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var nav: Array[Button] = main_panel.buttons
	nav[0].pressed.connect(func() -> void:
		_show_screen(Screen.MODE_SELECT))
	nav[1].pressed.connect(func() -> void: _show_screen(Screen.CUSTOM_GAME))
	nav[2].pressed.connect(_toggle_home_invite_panel)
	nav[3].pressed.connect(func() -> void:
		class_return_screen = Screen.MAIN
		_show_screen(Screen.CLASS_SELECT))
	add_child(barracks)
	barracks.back.connect(_show_screen.bind(Screen.MAIN))
	nav[4].pressed.connect(_show_screen.bind(Screen.BARRACKS))
	nav[5].pressed.connect(func() -> void: _show_screen(Screen.SETTINGS))
	nav[6].pressed.connect(func() -> void: get_tree().quit())
	_build_home_invite_panel()
	var fs_main := get_node_or_null("/root/FriendsService")
	if fs_main != null:
		fs_main.party_updated.connect(func(): main_panel.canvas.queue_redraw())
		fs_main.friends_changed.connect(_refresh_home_invite_list)
		fs_main.online_updated.connect(_refresh_home_invite_list)
		fs_main.party_view_changed.connect(_follow_party)

	add_child(mode_panel)
	mode_panel.chosen.connect(func(mode: String, with_bots: bool):
		find_panel.choose(mode,with_bots)
		_show_screen(Screen.FIND_GAME))
	mode_panel.edit_class.connect(func():
		class_return_screen = Screen.MODE_SELECT
		_show_screen(Screen.CLASS_SELECT))
	mode_panel.back.connect(_show_screen.bind(Screen.MAIN))
	add_child(find_panel)
	find_panel.edit_class.connect(func():
		class_return_screen = Screen.FIND_GAME
		_show_screen(Screen.CLASS_SELECT))
	find_panel.open_settings.connect(func(): _show_screen(Screen.SETTINGS))
	find_panel.leave.connect(_leave_lobby)

	# === 1B. CUSTOM GAME LOBBY ===
	custom_panel = preload("res://sunset/custom_lobby.gd").new()
	custom_panel.menu = self
	add_child(custom_panel)

	# === 1C. SETTINGS SCREEN ===
	settings_panel = Control.new()
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(settings_panel)

	var settings := Sheet.new("MULTIPLAYER","SETTINGS")
	settings_panel.add_child(settings)
	display_page.hide()
	settings_panel.add_child(display_page)
	var options := settings.settings(sliders,display_page,func(): _show_screen(settings_return),_on_toggle_aim_mode,_on_toggle_fps,_on_toggle_sprint_mode,_cycle_replay)
	set_aim_btn = options[0]
	set_fps_btn = options[1]
	set_sprint_btn = options[2]
	set_replay_btn = options[3]
	_build_keybinds_page(settings)

	# === 2. CREATE A CLASS (10 CUSTOM CLASS SLOTS) ===
	class_panel = Control.new()
	class_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(class_panel)

	var editor := Sheet.new("MULTIPLAYER","CREATE A CLASS")
	class_panel.add_child(editor)
	cac_kicker = editor.kicker
	cac_title = editor.title
	var cls_list := editor.rail
	cls_list.add_theme_constant_override("separation",1)
	class_slot_btns.clear()
	for ci in LoadoutConfig.DEFAULT_CLASSES.size():
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(236, 37)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_font_size_override("font_size", 13)
		cb.pressed.connect(func(idx := ci) -> void:
			LoadoutConfig.select_class(idx)
			LoadoutConfig.save_tuning()
			_refresh_class_cards())
		cls_list.add_child(cb)
		class_slot_btns.append({"btn": cb, "idx": ci})

	var slots_row := editor.body
	slots_row.add_theme_constant_override("separation", 10)


	var p_built := _build_weapon_slot("primary", "PRIMARY")
	primary_card = p_built["card"]
	primary_name_lbl = p_built["name_lbl"]
	primary_cat_lbl = p_built["cat_lbl"]
	primary_camo_lbl = p_built["camo_lbl"]
	primary_swatch = p_built["swatch"]
	primary_hint = p_built["hint"]
	slots_row.add_child(primary_card)

	var s_built := _build_weapon_slot("secondary", "SECONDARY")
	secondary_card = s_built["card"]
	secondary_name_lbl = s_built["name_lbl"]
	secondary_cat_lbl = s_built["cat_lbl"]
	secondary_camo_lbl = s_built["camo_lbl"]
	secondary_swatch = s_built["swatch"]
	secondary_hint = s_built["hint"]
	slots_row.add_child(secondary_card)

	# MW3 Lethal & Tactical Equipment row
	var eq_row := HBoxContainer.new()
	eq_row.add_theme_constant_override("separation", 12)
	slots_row.add_child(eq_row)

	var eq_idle := _card_style(false)
	var eq_hot := _card_style(true)

	lethal_btn = Button.new()
	lethal_btn.custom_minimum_size = Vector2(314, 90)
	lethal_btn.add_theme_stylebox_override("normal", eq_idle)
	lethal_btn.add_theme_stylebox_override("hover", eq_hot)
	lethal_btn.add_theme_stylebox_override("pressed", eq_hot)
	lethal_btn.add_theme_stylebox_override("focus", eq_hot)
	lethal_btn.pressed.connect(func() -> void: _open_weapon_select("lethal"))
	eq_row.add_child(lethal_btn)
	var lhb := HBoxContainer.new()
	lhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lhb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lhb.offset_left = 12
	lhb.offset_right = -12
	lhb.add_theme_constant_override("separation", 12)
	lhb.alignment = BoxContainer.ALIGNMENT_CENTER
	lethal_btn.add_child(lhb)
	lethal_icon_rect = TextureRect.new()
	lethal_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lethal_icon_rect.custom_minimum_size = Vector2(54, 54)
	lethal_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lethal_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lhb.add_child(lethal_icon_rect)
	var lvb := VBoxContainer.new()
	lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.alignment = BoxContainer.ALIGNMENT_CENTER
	lhb.add_child(lvb)
	var ltag := Label.new()
	ltag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ltag.text = "LETHAL  •  [G]  •  MW3"
	ltag.add_theme_font_size_override("font_size", 11)
	ltag.add_theme_color_override("font_color", Sheet.GOLD)
	lvb.add_child(ltag)
	lethal_name_lbl = Label.new()
	lethal_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lethal_name_lbl.text = "FRAG"
	lethal_name_lbl.add_theme_font_size_override("font_size", 20)
	lethal_name_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	lvb.add_child(lethal_name_lbl)
	lethal_desc_lbl = Label.new()
	lethal_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lethal_desc_lbl.text = "Cookable fragmentation grenade"
	lethal_desc_lbl.add_theme_font_size_override("font_size", 11)
	lethal_desc_lbl.add_theme_color_override("font_color", Color("e1e4de"))
	lvb.add_child(lethal_desc_lbl)

	tactical_btn = Button.new()
	tactical_btn.custom_minimum_size = Vector2(314, 90)
	tactical_btn.add_theme_stylebox_override("normal", eq_idle)
	tactical_btn.add_theme_stylebox_override("hover", eq_hot)
	tactical_btn.add_theme_stylebox_override("pressed", eq_hot)
	tactical_btn.add_theme_stylebox_override("focus", eq_hot)
	tactical_btn.pressed.connect(func() -> void: _open_weapon_select("tactical"))
	eq_row.add_child(tactical_btn)
	var thb := HBoxContainer.new()
	thb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thb.offset_left = 12
	thb.offset_right = -12
	thb.add_theme_constant_override("separation", 12)
	thb.alignment = BoxContainer.ALIGNMENT_CENTER
	tactical_btn.add_child(thb)
	tactical_icon_rect = TextureRect.new()
	tactical_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactical_icon_rect.custom_minimum_size = Vector2(54, 54)
	tactical_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tactical_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thb.add_child(tactical_icon_rect)
	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	thb.add_child(tvb)
	var ttag := Label.new()
	ttag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ttag.text = "TACTICAL  •  [T]  •  MW3"
	ttag.add_theme_font_size_override("font_size", 11)
	ttag.add_theme_color_override("font_color", Sheet.GOLD)
	tvb.add_child(ttag)
	tactical_name_lbl = Label.new()
	tactical_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactical_name_lbl.text = "FLASHBANG"
	tactical_name_lbl.add_theme_font_size_override("font_size", 20)
	tactical_name_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	tvb.add_child(tactical_name_lbl)
	tactical_desc_lbl = Label.new()
	tactical_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactical_desc_lbl.text = "Blinds & deafens nearby enemies"
	tactical_desc_lbl.add_theme_font_size_override("font_size", 11)
	tactical_desc_lbl.add_theme_color_override("font_color", Color("e1e4de"))
	tvb.add_child(tactical_desc_lbl)

	# Three perks, one of each colour
	var perk_row := HBoxContainer.new()
	perk_row.add_theme_constant_override("separation", 10)
	editor.body.add_child(perk_row)
	var perk_specs := [
		["perk1", "PERK 1", PERK_COLORS.perk1],
		["perk2", "PERK 2", PERK_COLORS.perk2],
		["perk3", "PERK 3", PERK_COLORS.perk3],
	]
	for ps in perk_specs:
		var pk_id: String = str(ps[0])
		var pk_tag: String = str(ps[1])
		var pk_col: Color = ps[2]
		var pb := Button.new()
		pb.custom_minimum_size = Vector2(206, 78)
		pb.add_theme_stylebox_override("normal", eq_idle)
		pb.add_theme_stylebox_override("hover", eq_hot)
		pb.add_theme_stylebox_override("pressed", eq_hot)
		pb.add_theme_stylebox_override("focus", eq_hot)
		pb.pressed.connect(func() -> void: _open_weapon_select(pk_id))
		perk_row.add_child(pb)
		var phb := HBoxContainer.new()
		phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		phb.offset_left = 8
		phb.offset_right = -6
		phb.add_theme_constant_override("separation", 6)
		phb.alignment = BoxContainer.ALIGNMENT_CENTER
		pb.add_child(phb)
		var picon := TextureRect.new()
		picon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picon.custom_minimum_size = Vector2(38, 38)
		picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		phb.add_child(picon)
		var pvb := VBoxContainer.new()
		pvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pvb.alignment = BoxContainer.ALIGNMENT_CENTER
		phb.add_child(pvb)
		var ptl := Label.new()
		ptl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ptl.text = pk_tag
		ptl.add_theme_font_size_override("font_size", 11)
		ptl.add_theme_color_override("font_color", pk_col)
		pvb.add_child(ptl)
		var pnl := Label.new()
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pnl.add_theme_font_size_override("font_size", 12)
		pnl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		pvb.add_child(pnl)
		var pdl := Label.new()
		pdl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pdl.add_theme_font_size_override("font_size", 10)
		pdl.add_theme_color_override("font_color", Color("e1e4de"))
		pvb.add_child(pdl)
		perk_name_lbls[pk_id] = pnl
		perk_desc_lbls[pk_id] = pdl
		perk_icon_rects[pk_id] = picon
		# The star of its Pro version, which comes with it
		var pstar := TextureRect.new()
		pstar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pstar.custom_minimum_size = Vector2(25, 25)
		pstar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pstar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pstar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		phb.add_child(pstar)
		perk_pro_rects[pk_id] = pstar

	editor.action("CUSTOM GAME",_show_screen.bind(Screen.CUSTOM_GAME),true)
	editor.action("BACK    [ESC]",func(): _show_screen(class_return_screen),true)

	# === 3. WEAPON SELECT ===
	weapon_panel = Control.new()
	weapon_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(weapon_panel)

	var library := Sheet.new("CREATE A CLASS","SELECT ITEM")
	weapon_panel.add_child(library)
	weapon_title_lbl = library.heading("")
	weapon_cat_tabs = library.rail
	var wp_scroll := ScrollContainer.new()
	wp_scroll.custom_minimum_size = Vector2(640,450)
	wp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wp_scroll.follow_focus = true
	library.body.add_child(wp_scroll)
	library.action("BACK TO CLASS    [ESC]",_show_screen.bind(Screen.CLASS_SELECT),true)

	weapon_grid = GridContainer.new()
	weapon_grid.columns = 2
	weapon_grid.add_theme_constant_override("h_separation", 14)
	weapon_grid.add_theme_constant_override("v_separation", 12)
	wp_scroll.add_child(weapon_grid)

	add_child(attachment_panel)
	attachment_panel.closed.connect(_close_attachments)
	attachment_panel.hide()

	camo_panel = Control.new()
	camo_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(camo_panel)

	var finishes := Sheet.new("CREATE A CLASS","CAMOUFLAGE")
	camo_panel.add_child(finishes)
	camo_title_lbl = finishes.heading("")
	finishes.action("BACK TO CLASS    [ESC]",_show_screen.bind(Screen.CLASS_SELECT),true)
	camo_preview = _picture()
	camo_preview.custom_minimum_size = Vector2(600,150)
	var preview_panel := PanelContainer.new()
	preview_panel.add_theme_stylebox_override("panel",Sheet.surface())
	preview_panel.add_child(camo_preview)
	finishes.body.add_child(preview_panel)
	camo_detail = Label.new()
	camo_detail.add_theme_font_size_override("font_size", 14)
	camo_detail.add_theme_color_override("font_color", Color("e1e4de"))
	finishes.body.add_child(camo_detail)
	camo_task = Label.new()
	camo_task.add_theme_font_size_override("font_size", 14)
	camo_task.add_theme_color_override("font_color", Sheet.GOLD)
	finishes.body.add_child(camo_task)
	camo_meter = Sheet.meter(0.0)
	finishes.body.add_child(camo_meter)
	camo_grid = GridContainer.new()
	camo_grid.columns = 6
	camo_grid.add_theme_constant_override("h_separation", 6)
	camo_grid.add_theme_constant_override("v_separation", 6)
	finishes.body.add_child(camo_grid)

	camo_buttons.clear()
	for cdef in LoadoutConfig.CAMOS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(102, 84)
		btn.pressed.connect(_on_select_camo.bind(cdef.name))
		btn.mouse_entered.connect(_show_camo.bind(cdef))
		btn.mouse_exited.connect(_show_camo.bind({}))
		btn.focus_entered.connect(_show_camo.bind(cdef))
		var sw := _camo_swatch(Vector2(92, 56))
		sw.position = Vector2(5, 5)
		sw.texture = LoadoutConfig.camo_icon(cdef)
		btn.add_child(sw)
		var nl := Label.new()
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.text = str(cdef.name).to_upper()
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 9 if nl.text.length() > 10 else 12)
		nl.add_theme_constant_override("line_spacing", 0)
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.position = Vector2(1, 62)
		nl.size = Vector2(100, 20)
		btn.add_child(nl)
		var lock := Label.new()
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock.add_theme_font_size_override("font_size", 13)
		lock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		lock.add_theme_constant_override("outline_size", 5)
		lock.position = sw.position
		lock.size = Vector2(92, 56)
		btn.add_child(lock)
		camo_grid.add_child(btn)
		camo_buttons.append({"name": cdef.name, "key": cdef.key, "btn": btn, "label": nl, "swatch": sw, "lock": lock})

	_refresh_class_cards()


func _portrait(item: Dictionary) -> Texture2D:
	return load("res://sunset/portraits/%s.png" % item.key) as Texture2D


func _picture() -> TextureRect:
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


func _build_weapon_slot(slot_id: String, slot_title: String) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 188)
	card.focus_mode = Control.FOCUS_ALL
	card.focus_entered.connect(_on_slot_hover.bind(slot_id,true))
	card.focus_exited.connect(_on_slot_hover.bind(slot_id,false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_entered.connect(_on_slot_hover.bind(slot_id, true))
	card.mouse_exited.connect(_on_slot_hover.bind(slot_id, false))
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev.is_action_pressed("ui_accept") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
			card.accept_event()
			_open_weapon_select(slot_id)
	)
	card.add_theme_stylebox_override("panel", _card_style(false))

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 2)
	card.add_child(pad)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	row.add_child(vb)
	var pic := _picture()
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_pictures[slot_id] = pic
	var right := VBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	row.add_child(right)
	right.add_child(pic)
	right.add_child(_build_attachment_row(slot_id))

	var sl := Label.new()
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.text = slot_title
	sl.add_theme_font_size_override("font_size", 14)
	sl.add_theme_color_override("font_color", Sheet.GOLD)
	vb.add_child(sl)

	var wl := Label.new()
	wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wl.text = ""
	wl.add_theme_font_size_override("font_size", 27)
	wl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	vb.add_child(wl)

	var catl := Label.new()
	catl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catl.text = ""
	catl.add_theme_font_size_override("font_size", 12)
	catl.add_theme_color_override("font_color", Color("e1e4de"))
	vb.add_child(catl)

	var rank := Label.new()
	rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank.add_theme_font_size_override("font_size", 12)
	rank.add_theme_color_override("font_color", Sheet.GOLD)
	vb.add_child(rank)
	var bar := Sheet.meter(0.0)
	vb.add_child(bar)
	level_lines[slot_id] = [rank, bar]

	var camo_row := HBoxContainer.new()
	camo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camo_row.add_theme_constant_override("separation", 10)
	vb.add_child(camo_row)

	var sw := _camo_swatch(Vector2(22, 22))
	camo_row.add_child(sw)

	var cl := Label.new()
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.text = "CAMO: DEFAULT"
	cl.add_theme_font_size_override("font_size", 15)
	cl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.93))
	camo_row.add_child(cl)

	var sp := Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var hint := Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.text = "SELECT WEAPON      /      [C]  CAMO"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.98, 0.78, 0.22))
	hint.modulate.a = 0.72
	vb.add_child(hint)

	return {"card": card, "name_lbl": wl, "cat_lbl": catl, "camo_lbl": cl, "swatch": sw, "hint": hint}


func _build_attachment_row(slot_id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	var slots: Array[PanelContainer] = []
	for i: int in LoadoutConfig.ATTACHMENT_LIMITS[slot_id]:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(176, 44)
		# Pass keeps the card highlighted; accepting clicks stops the weapon list opening.
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		slot.gui_input.connect(func(ev: InputEvent) -> void:
			if ev.is_action_pressed("ui_accept") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
				_open_attachments(slot_id, i)
			if ev is InputEventMouseButton or ev.is_action_pressed("ui_accept"):
				slot.accept_event())
		slot.mouse_entered.connect(_style_attachment.bind(slot, true))
		slot.mouse_exited.connect(_style_attachment.bind(slot, false))
		slot.focus_entered.connect(func() -> void:
			_on_slot_hover(slot_id, true)
			_style_attachment(slot, true))
		slot.focus_exited.connect(func() -> void:
			_on_slot_hover(slot_id, false)
			_style_attachment(slot, false))
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 6)
		slot.add_child(line)
		var icon := _picture()
		icon.custom_minimum_size = Vector2(50, 30)
		line.add_child(icon)
		var text := VBoxContainer.new()
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_theme_constant_override("separation", -2)
		line.add_child(text)
		var labels: Array[Label] = []
		for part in [["ATTACHMENT" if LoadoutConfig.ATTACHMENT_LIMITS[slot_id] == 1 else "ATTACHMENT %d" % (i + 1), 10, Sheet.GOLD], ["EMPTY", 12, Sheet.DIM]]:
			var label := Label.new()
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.text = part[0]
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.add_theme_font_size_override("font_size", part[1])
			label.add_theme_color_override("font_color", part[2])
			text.add_child(label)
			labels.append(label)
		slot.set_meta("icon", icon)
		slot.set_meta("number", labels[0])
		slot.set_meta("name", labels[1])
		_style_attachment(slot, false)
		row.add_child(slot)
		slots.append(slot)
	attachment_slots[slot_id] = slots
	return row


func _style_attachment(slot: PanelContainer, hot: bool) -> void:
	var box := StyleBoxFlat.new()
	hot = hot and slot.focus_mode != Control.FOCUS_NONE
	box.bg_color = Color("ffe1a224") if hot else Color("12120e40")
	box.border_color = Sheet.GOLD if hot else Sheet.LINE
	box.set_border_width_all(1)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	slot.add_theme_stylebox_override("panel", box)


func _refresh_attachments() -> void:
	for slot_id in attachment_slots:
		var gun: String = LoadoutConfig.get_weapon_def(AttachmentPicker.weapon(slot_id)).key
		var list := AttachmentPicker.fitted(slot_id)
		var usable := not AttachmentPicker.Parts.available(gun).is_empty()
		for i in attachment_slots[slot_id].size():
			var slot: PanelContainer = attachment_slots[slot_id][i]
			var id: String = list[i] if i < list.size() else ""
			slot.focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
			slot.get_meta("icon").texture = AttachmentPicker.Parts.icon(gun, id) if id else null
			slot.get_meta("icon").visible = not id.is_empty()
			var label: Label = slot.get_meta("name")
			label.text = AttachmentPicker.Parts.label(gun, id).to_upper() if id else ("EMPTY" if usable else "NONE FOR THIS WEAPON")
			# A fitted name takes the whole slot, on two lines when it is long.
			slot.get_meta("number").visible = id.is_empty()
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if id else TextServer.AUTOWRAP_OFF
			label.clip_text = id.is_empty()
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if id.is_empty() else TextServer.OVERRUN_NO_TRIMMING
			label.max_lines_visible = 2
			label.add_theme_constant_override("line_spacing", -2)
			label.add_theme_color_override("font_color", Sheet.WHITE if id else Sheet.DIM)
			slot.modulate.a = 1.0 if usable else 0.6


func _open_attachments(slot_id: String, index: int) -> void:
	if LoadoutConfig.basics(): return
	var def := LoadoutConfig.get_weapon_def(AttachmentPicker.weapon(slot_id))
	if AttachmentPicker.Parts.available(def.key).is_empty():
		return
	editing_slot = slot_id
	if _ui_click: _ui_click.play()
	attachment_panel.open(slot_id, index, _portrait(def))
	for b in attachment_panel.buttons.values():
		_wire_button_audio(b)
	_show_screen(Screen.ATTACHMENT_SELECT)


func _close_attachments() -> void:
	_show_screen(Screen.CLASS_SELECT)
	attachment_slots[attachment_panel.slot_id][mini(attachment_panel.index, attachment_slots[attachment_panel.slot_id].size() - 1)].grab_focus()


const PRIMARY_CAT_ORDER := [
	["ASSAULT RIFLE", "ASSAULT RIFLES"],
	["SUBMACHINE GUN", "SMGs"],
	["LIGHT MACHINE GUN", "LMGs"],
	["SNIPER RIFLE", "SNIPERS"],
	["SHOTGUN", "SHOTGUNS"],
]
const SECONDARY_CAT_ORDER := [
	["HANDGUN", "HANDGUNS"],
	["MACHINE PISTOL", "MACHINE PISTOLS"],
	["SHOTGUN", "SHOTGUNS"],
	["LAUNCHER", "LAUNCHERS"],
	["SPECIAL", "SPECIALS"],
]


func _open_weapon_select(slot_id: String) -> void:
	if LoadoutConfig.basics(): return
	token_for = ""
	editing_slot = slot_id
	if slot_id == "lethal":
		weapon_title_lbl.text = "MW3 LETHAL EQUIPMENT"
		weapon_active_cat = "LETHAL"
		_refresh_weapon_categories()
		_show_screen(Screen.WEAPON_SELECT)
		return
	if slot_id == "tactical":
		weapon_title_lbl.text = "MW3 TACTICAL EQUIPMENT"
		weapon_active_cat = "TACTICAL"
		_refresh_weapon_categories()
		_show_screen(Screen.WEAPON_SELECT)
		return
	if slot_id in ["perk1", "perk2", "perk3"]:
		weapon_title_lbl.text = "PERK 1" if slot_id == "perk1" else ("PERK 2" if slot_id == "perk2" else "PERK 3")
		weapon_active_cat = weapon_title_lbl.text
		_refresh_weapon_categories()
		_show_screen(Screen.WEAPON_SELECT)
		return
	weapon_title_lbl.text = "PRIMARY WEAPONS" if slot_id == "primary" else "SECONDARY WEAPONS"
	var equipped := LoadoutConfig.primary_weapon if slot_id == "primary" else LoadoutConfig.secondary_weapon
	var eq_def := LoadoutConfig.get_weapon_def(equipped)
	var cat_order: Array = PRIMARY_CAT_ORDER if slot_id == "primary" else SECONDARY_CAT_ORDER
	weapon_active_cat = str(eq_def.get("cat", cat_order[0][0]))
	var valid := false
	for pair in cat_order:
		if str(pair[0]) == weapon_active_cat:
			valid = true
			break
	if not valid:
		weapon_active_cat = str(cat_order[0][0])
	_refresh_weapon_categories()
	_show_screen(Screen.WEAPON_SELECT)


func _refresh_weapon_categories() -> void:
	var is_equip := (editing_slot in ["lethal", "tactical", "perk1", "perk2", "perk3"])
	var list: Array = LoadoutConfig.LETHAL_EQUIPMENT if editing_slot == "lethal" else (
		LoadoutConfig.TACTICAL_EQUIPMENT if editing_slot == "tactical" else (
			LoadoutConfig.PERK1_LIST if editing_slot == "perk1" else (
				LoadoutConfig.PERK2_LIST if editing_slot == "perk2" else (
					LoadoutConfig.PERK3_LIST if editing_slot == "perk3" else (
						LoadoutConfig.PRIMARY_WEAPONS if editing_slot == "primary" else LoadoutConfig.SECONDARY_WEAPONS)))))
	var cat_order: Array = [["LETHAL", "LETHALS"]] if editing_slot == "lethal" else (
		[["TACTICAL", "TACTICALS"]] if editing_slot == "tactical" else (
			[["PERK 1", "PERK 1"]] if editing_slot == "perk1" else (
				[["PERK 2", "PERK 2"]] if editing_slot == "perk2" else (
					[["PERK 3", "PERK 3"]] if editing_slot == "perk3" else (
						PRIMARY_CAT_ORDER if editing_slot == "primary" else SECONDARY_CAT_ORDER)))))
	var equipped := LoadoutConfig.lethal_equip if editing_slot == "lethal" else (
		LoadoutConfig.tactical_equip if editing_slot == "tactical" else (
			LoadoutConfig.perk1_equip if editing_slot == "perk1" else (
				LoadoutConfig.perk2_equip if editing_slot == "perk2" else (
					LoadoutConfig.perk3_equip if editing_slot == "perk3" else (
						LoadoutConfig.primary_weapon if editing_slot == "primary" else LoadoutConfig.secondary_weapon)))))

	for c in weapon_cat_tabs.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for pair in cat_order:
		var cid: String = str(pair[0])
		var clbl: String = str(pair[1])
		var cnt := 0
		for w in list:
			if str(w["cat"]) == cid:
				cnt += 1
		if cnt == 0:
			continue
		var is_act := (cid == weapon_active_cat)
		var tb := Button.new()
		tb.text = "%s (%d)" % [clbl, cnt]
		tb.custom_minimum_size.y = 47
		Sheet.style(tb,true,is_act)
		tb.pressed.connect(func() -> void:
			weapon_active_cat = cid
			token_for = ""
			_refresh_weapon_categories()
		)
		weapon_cat_tabs.add_child(tb)

	weapon_grid.get_parent().scroll_vertical = 0
	weapon_grid.columns = 1 if PERK_COLORS.has(editing_slot) else 2
	for c in weapon_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var idle_st := Sheet.wash(Color("12120e20"))
	var eq_st := Sheet.wash(Color("f6d68c38"))
	var hov_st := Sheet.surface(true)

	list = list.duplicate()
	list.sort_custom(func(a, b): return Progress.unlock_level(a.key) < Progress.unlock_level(b.key))
	for w in list:
		if str(w["cat"]) != weapon_active_cat:
			continue
		var locked := not Progress.has_item(w.key)
		var wname: String = str(w["name"])
		var wgame: String = str(w["game"]).to_upper()
		var is_eq := (wname == equipped)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(300, 142)
		btn.add_theme_stylebox_override("normal", eq_st if is_eq else idle_st)
		btn.add_theme_stylebox_override("hover", eq_st if is_eq else hov_st)
		btn.add_theme_stylebox_override("pressed", eq_st)
		btn.add_theme_stylebox_override("focus", eq_st if is_eq else hov_st)
		btn.pressed.connect(_on_select_weapon.bind(wname))
		if PERK_COLORS.has(editing_slot):
			_fill_perk_card(btn, w, is_eq)
			weapon_grid.add_child(btn)
			if locked: _lock_card(btn, w.key)
			continue

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14
		vb.offset_right = -14
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		btn.add_child(vb)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_row)

		var nl := Label.new()
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.text = wname.to_upper()
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 18)
		nl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		top_row.add_child(nl)

		var gl := Label.new()
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.text = "EQUIPPED" if is_eq else wgame
		gl.add_theme_font_size_override("font_size", 11)
		gl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.22) if is_eq else Color(0.55, 0.76, 0.92))
		top_row.add_child(gl)

		if is_equip:
			var row_ic := HBoxContainer.new()
			row_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_ic.add_theme_constant_override("separation", 10)
			vb.add_child(row_ic)
			var ipath := LoadoutConfig.get_perk_icon_path(str(w.get("key", ""))) if editing_slot in ["perk1", "perk2", "perk3"] else LoadoutConfig.get_equip_icon_path(str(w.get("key", "")))
			if not ipath.is_empty() and ResourceLoader.exists(ipath):
				var itex := TextureRect.new()
				itex.mouse_filter = Control.MOUSE_FILTER_IGNORE
				itex.custom_minimum_size = Vector2(62, 62)
				itex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				itex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				itex.texture = load(ipath) as Texture2D
				row_ic.add_child(itex)
			var dl := Label.new()
			dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dl.text = str(w.get("desc", "")) + (("  •  x%d" % int(w.get("count", 1))) if w.has("count") else "")
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD
			dl.add_theme_font_size_override("font_size", 13)
			dl.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
			row_ic.add_child(dl)
		else:
			var pic := _picture()
			pic.texture = _portrait(w)
			pic.custom_minimum_size.y = 80
			vb.add_child(pic)
			var rank := Label.new()
			rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rank.add_theme_font_size_override("font_size", 11)
			rank.add_theme_color_override("font_color", Sheet.GOLD)
			var bar := Sheet.meter(0.0, Sheet.GOLD, 3.0)
			_fill_level(rank, bar, w.key)
			vb.add_child(rank)
			vb.add_child(bar)

		weapon_grid.add_child(btn)
		if locked: _lock_card(btn, w.key)
	if PERK_COLORS.has(editing_slot):
		var none := Button.new()
		none.text = "NO PERK" + ("    •    EQUIPPED" if equipped == "None" else "    •    Carbon Fiber asks for kills without perks")
		none.custom_minimum_size = Vector2(640, 38)
		none.add_theme_font_size_override("font_size", 13)
		none.add_theme_stylebox_override("normal", eq_st if equipped == "None" else idle_st)
		for state in ["hover", "pressed", "focus"]: none.add_theme_stylebox_override(state, hov_st)
		none.pressed.connect(_on_select_weapon.bind("None"))
		weapon_grid.add_child(none)


# Dimmed, with the level that opens it.
func _lock_card(card: Button, key: String) -> void:
	for part: CanvasItem in card.get_children(): part.modulate = Color(0.55, 0.55, 0.55, 0.42)
	var note := Label.new()
	note.name = "Lock"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.text = "LOCKED\nREACH LEVEL %d" % Progress.unlock_level(key)
	if token_for == key:
		note.text = "PRESS AGAIN TO UNLOCK\nIT FOREVER FOR 1 TOKEN"
	elif Progress.tokens():
		note.text = "LOCKED\nLEVEL %d OR USE A TOKEN" % Progress.unlock_level(key)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	note.add_theme_font_size_override("font_size", 17)
	note.add_theme_color_override("font_color", Sheet.GOLD)
	note.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.05, 0.9))
	note.add_theme_constant_override("outline_size", 8)
	card.add_child(note)


# One perk per row: its icon and Standard effect, the Pro star and Pro effect, then the challenge for Pro.
func _fill_perk_card(btn: Button, perk: Dictionary, equipped: bool) -> void:
	btn.custom_minimum_size = Vector2(640, 104)
	var tier: Color = PERK_COLORS[editing_slot]
	var edge := ColorRect.new()
	edge.color = tier
	edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	edge.offset_right = 3
	btn.add_child(edge)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.offset_bottom = -25
	row.add_theme_constant_override("separation", 11)
	btn.add_child(row)
	var pro: bool = Progress.has_pro(perk.key)
	var goal := HBoxContainer.new()
	goal.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	goal.offset_left = 14
	goal.offset_right = -14
	goal.offset_top = -24
	goal.offset_bottom = -5
	goal.add_theme_constant_override("separation", 10)
	btn.add_child(goal)
	for text in [["PRO UNLOCKED" if pro else "PRO CHALLENGE", Color(0.96, 0.84, 0.52)], [Progress.pro_task(perk.key), Sheet.WHITE]]:
		var line := Label.new()
		line.text = text[0]
		line.add_theme_font_size_override("font_size", 11)
		line.add_theme_color_override("font_color", text[1])
		goal.add_child(line)
	var top: int = Progress.PRO[perk.key][0]
	var got: int = top if pro else Progress.pro_count(perk.key)
	var bar := Sheet.meter(float(got) / top, tier)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal.add_child(bar)
	var tally := Label.new()
	tally.text = "%s / %s" % [Progress.count(got), Progress.count(top)]
	tally.add_theme_font_size_override("font_size", 11)
	tally.add_theme_color_override("font_color", tier.lerp(Color.WHITE, 0.45))
	goal.add_child(tally)
	for part in [[LoadoutConfig.get_perk_icon_path(perk.key), 56, str(perk.name).to_upper(), "EQUIPPED" if equipped else str(perk.game).to_upper(), perk.desc, tier.lerp(Color.WHITE, 0.45), 16],
			[LoadoutConfig.get_pro_icon_path(perk.key), 50, "PRO", "", perk.pro, Color(0.96, 0.84, 0.52), 12]]:
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(part[1], part[1])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = _perk_icon(part[0])
		if part[2] == "PRO" and not pro: icon.modulate = Color(0.5, 0.5, 0.5, 0.5)
		row.add_child(icon)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 1)
		row.add_child(column)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		column.add_child(head)
		for text in [[part[2], part[6], part[5]], [part[3], 11, Color(0.98, 0.78, 0.22) if equipped else Color(0.55, 0.76, 0.92)]]:
			var label := Label.new()
			label.text = text[0]
			label.add_theme_font_size_override("font_size", text[1])
			label.add_theme_color_override("font_color", text[2])
			head.add_child(label)
		var effect := Label.new()
		effect.text = part[4]
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD
		effect.add_theme_font_size_override("font_size", 11)
		effect.add_theme_constant_override("line_spacing", 0)
		effect.add_theme_color_override("font_color", Color(0.86, 0.89, 0.93))
		column.add_child(effect)
	for node: Control in btn.find_children("*", "Control", true, false):
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


# The first press on something locked asks, the second spends the token.
func _press_locked(key: String) -> void:
	if Progress.tokens() < 1: return
	if token_for == key:
		Progress.use_token(key)
		token_for = ""
	else:
		token_for = key
	var at: int = weapon_grid.get_children().find(weapon_grid.get_viewport().gui_get_focus_owner())
	var scroll: int = weapon_grid.get_parent().scroll_vertical
	_refresh_weapon_categories()
	if at >= 0: weapon_grid.get_child(at).grab_focus()
	weapon_grid.get_parent().set_deferred("scroll_vertical", scroll)


func _on_select_weapon(wname: String) -> void:
	for list in [LoadoutConfig.PRIMARY_WEAPONS, LoadoutConfig.SECONDARY_WEAPONS, LoadoutConfig.LETHAL_EQUIPMENT, LoadoutConfig.TACTICAL_EQUIPMENT,
			LoadoutConfig.PERK1_LIST, LoadoutConfig.PERK2_LIST, LoadoutConfig.PERK3_LIST]:
		for def in list:
			if def.name == wname and not Progress.has_item(def.key):
				_press_locked(def.key)
				return
	if editing_slot == "primary":
		if LoadoutConfig.primary_weapon != wname:
			LoadoutConfig.primary_attachments = []
		LoadoutConfig.primary_weapon = wname
	elif editing_slot == "secondary":
		if LoadoutConfig.secondary_weapon != wname:
			LoadoutConfig.secondary_attachments = []
		LoadoutConfig.secondary_weapon = wname
	elif editing_slot == "lethal":
		LoadoutConfig.lethal_equip = wname
	elif editing_slot == "tactical":
		LoadoutConfig.tactical_equip = wname
	elif editing_slot == "perk1":
		LoadoutConfig.perk1_equip = wname
	elif editing_slot == "perk2":
		LoadoutConfig.perk2_equip = wname
	elif editing_slot == "perk3":
		LoadoutConfig.perk3_equip = wname
	LoadoutConfig.save_active_class()
	_refresh_class_cards()
	_show_screen(Screen.CLASS_SELECT)


func _on_slot_hover(slot_id: String, entered: bool) -> void:
	if entered:
		hovered_slot = slot_id
	elif hovered_slot == slot_id:
		hovered_slot = ""
	_refresh_slot_hover_styles()


func _refresh_slot_hover_styles() -> void:
	var idle_style := _card_style(false)
	var hot_style := _card_style(true)
	primary_card.add_theme_stylebox_override("panel", hot_style if hovered_slot == "primary" else idle_style)
	secondary_card.add_theme_stylebox_override("panel", hot_style if hovered_slot == "secondary" else idle_style)
	primary_hint.modulate.a = 1.0 if hovered_slot == "primary" else 0.72
	secondary_hint.modulate.a = 1.0 if hovered_slot == "secondary" else 0.72


func _refresh_class_cards() -> void:
	if cac_kicker != null:
		cac_kicker.text = ("ALL UNLOCKED     /     CUSTOM CLASS %02d" if Progress.custom else "MULTIPLAYER     /     CUSTOM CLASS %02d") % (LoadoutConfig.active_class_idx + 1)
		if not Progress.custom and Progress.tokens():
			cac_kicker.text = "UNLOCK TOKENS: %d     /     CUSTOM CLASS %02d" % [Progress.tokens(), LoadoutConfig.active_class_idx + 1]
		if LoadoutConfig.basics():
			cac_kicker.text = "CREATE A CLASS OPENS AT LEVEL %d" % Progress.CLASS_LEVEL
		cac_title.text = "BASIC CLASSES" if LoadoutConfig.basics() else "CREATE A CLASS"
	for hint in [primary_hint, secondary_hint]: hint.visible = not LoadoutConfig.basics()
	for entry in class_slot_btns:
		var idx: int = int(entry["idx"])
		var cb: Button = entry["btn"]
		cb.visible = idx < LoadoutConfig.class_count()
		if not cb.visible: continue
		var cc: Dictionary = LoadoutConfig.custom_classes[idx]
		var is_act := (idx == LoadoutConfig.active_class_idx)
		cb.text = str(cc.name)
		Sheet.style(cb,true,is_act)
	var pw := LoadoutConfig.get_weapon_def(LoadoutConfig.primary_weapon)
	slot_pictures.primary.texture = _gun_picture("primary", pw, LoadoutConfig.primary_camo)
	primary_name_lbl.text = str(pw["name"]).to_upper()
	primary_cat_lbl.text = "%s  •  %s" % [str(pw["cat"]), str(pw["game"]).to_upper()]
	var p_def := LoadoutConfig.get_camo_def(LoadoutConfig.primary_camo)
	primary_camo_lbl.text = "CAMO: " + str(p_def["name"]).to_upper()
	primary_swatch.texture = LoadoutConfig.camo_icon(p_def)
	primary_swatch.visible = primary_swatch.texture != null

	var sw := LoadoutConfig.get_weapon_def(LoadoutConfig.secondary_weapon)
	slot_pictures.secondary.texture = _gun_picture("secondary", sw, LoadoutConfig.secondary_camo)
	secondary_name_lbl.text = str(sw["name"]).to_upper()
	secondary_cat_lbl.text = "%s  •  %s" % [str(sw["cat"]), str(sw["game"]).to_upper()]
	var s_def := LoadoutConfig.get_camo_def(LoadoutConfig.secondary_camo)
	secondary_camo_lbl.text = "CAMO: " + str(s_def["name"]).to_upper()
	secondary_swatch.texture = LoadoutConfig.camo_icon(s_def)
	secondary_swatch.visible = secondary_swatch.texture != null

	for slot in level_lines:
		var gun: String = (pw if slot == "primary" else sw).key
		_fill_level(level_lines[slot][0], level_lines[slot][1], gun)

	_refresh_attachments()

	if lethal_name_lbl != null:
		var ldef := LoadoutConfig.get_lethal_def()
		lethal_name_lbl.text = str(ldef["name"]).to_upper()
		lethal_desc_lbl.text = str(ldef["desc"])
		if lethal_icon_rect != null:
			var lp := LoadoutConfig.get_equip_icon_path(str(ldef["key"]))
			lethal_icon_rect.texture = load(lp) as Texture2D if ResourceLoader.exists(lp) else null
	if tactical_name_lbl != null:
		var tdef := LoadoutConfig.get_tactical_def()
		tactical_name_lbl.text = str(tdef["name"]).to_upper()
		tactical_desc_lbl.text = str(tdef["desc"])
		if tactical_icon_rect != null:
			var tp := LoadoutConfig.get_equip_icon_path(str(tdef["key"]))
			tactical_icon_rect.texture = load(tp) as Texture2D if ResourceLoader.exists(tp) else null
	for pslot in [["perk1", LoadoutConfig.perk1_equip], ["perk2", LoadoutConfig.perk2_equip], ["perk3", LoadoutConfig.perk3_equip]]:
		var pid: String = pslot[0]
		if not perk_name_lbls.has(pid):
			continue
		var perk := LoadoutConfig.get_perk_def(str(pslot[1]))
		(perk_name_lbls[pid] as Label).text = str(perk.name).to_upper()
		(perk_desc_lbls[pid] as Label).text = perk.brief
		(perk_icon_rects[pid] as TextureRect).texture = _perk_icon(LoadoutConfig.get_perk_icon_path(perk.key))
		(perk_pro_rects[pid] as TextureRect).texture = _perk_icon(LoadoutConfig.get_pro_icon_path(perk.key))
		(perk_pro_rects[pid] as TextureRect).modulate = Color.WHITE if Progress.has_pro(perk.key) else Color(0.5, 0.5, 0.5, 0.45)
		var tag := "PERK " + pid.right(1)
		if Progress.PRO.has(perk.key):
			tag += "   PRO" if Progress.has_pro(perk.key) else "   PRO %d%%" % (100 * Progress.pro_count(perk.key) / int(Progress.PRO[perk.key][0]))
		((perk_name_lbls[pid] as Label).get_parent().get_child(0) as Label).text = tag


# Launchers and specials have no levels.
func _fill_level(label: Label, bar: ColorRect, gun: String) -> void:
	label.text = Progress.level_text(gun)
	label.visible = not label.text.is_empty()
	bar.visible = label.visible
	var way := Progress.toward(gun)
	Sheet.fill_meter(bar, float(way[0]) / way[1] if way[1] else 1.0)


func _perk_icon(path: String) -> Texture2D:
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null


func _open_camo_for_slot(slot_id: String) -> void:
	if LoadoutConfig.basics(): return
	editing_slot = slot_id
	var wname := LoadoutConfig.primary_weapon if slot_id == "primary" else LoadoutConfig.secondary_weapon
	camo_title_lbl.text = "%s    /    %s" % [slot_id.to_upper(), wname.to_upper()]
	_refresh_camo_grid()
	_show_screen(Screen.CAMO_SELECT)
	_show_camo({})


func _camo_swatch(extent: Vector2) -> TextureRect:
	var pic := _picture()
	pic.custom_minimum_size = extent
	pic.size = extent
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return pic


# The weapon of a class as it will look in the match.
func _gun_picture(slot: String, gun: Dictionary, camo: String) -> Texture2D:
	if camo == "Default":
		return _portrait(gun)
	if not gun_previews.has(slot):
		gun_previews[slot] = GunPreview.new()
		add_child(gun_previews[slot])
	gun_previews[slot].show_gun(gun, camo)
	return gun_previews[slot].get_texture()


# Shows a finish on the weapon while it is pointed at, and otherwise the equipped one.
func _show_camo(camo: Dictionary) -> void:
	var primary := editing_slot == "primary"
	if current_screen != Screen.CAMO_SELECT:
		return
	var def := LoadoutConfig.get_camo_def(LoadoutConfig.primary_camo if primary else LoadoutConfig.secondary_camo) if camo.is_empty() else camo
	var gun := LoadoutConfig.get_weapon_def(LoadoutConfig.primary_weapon if primary else LoadoutConfig.secondary_weapon)
	camo_preview.texture = _gun_picture("camo", gun, def.name)
	var state := _camo_state(gun.key, def.key)
	camo_task.text = state.text
	camo_task.add_theme_color_override("font_color", Sheet.DIM if state.open else Sheet.GOLD)
	Sheet.fill_meter(camo_meter, state.share)
	camo_meter.modulate.a = 1.0 if state.share < 1.0 else 0.0
	camo_detail.text = str(def.name).to_upper() + ("    •    " + def.game if def.game else "") + "    •    " + def.desc


# What a finish asks for on this weapon and how far along it is.
func _camo_state(gun: String, camo: String) -> Dictionary:
	var goal := Progress.camo_goal(gun, camo)
	if Progress.has_camo(gun, camo):
		var text := "UNLOCKED" + ("    •    " + Progress.camo_task(gun, camo) if goal and not Progress.weapon_class(gun).is_empty() else "")
		return {"open": true, "share": 1.0, "text": text, "short": ""}
	# What comes after Kryptek stays a secret until then.
	if camo not in Progress.BASIC and not Progress.weapon_class(gun).is_empty() and not Progress.advanced_open(gun):
		return {"open": false, "share": 0.0, "short": "LOCKED", "text": "LOCKED    •    COMPLETE KRYPTEK FIRST"}
	var got := Progress.camo_count(gun, camo)
	return {"open": false, "share": float(got) / goal, "short": "%d / %d" % [got, goal],
		"text": "LOCKED    •    %s    •    %d / %d" % [Progress.camo_task(gun, camo), got, goal]}


func _refresh_camo_grid() -> void:
	var gun: String = LoadoutConfig.get_weapon_def(LoadoutConfig.primary_weapon if editing_slot == "primary" else LoadoutConfig.secondary_weapon).key
	var equipped := LoadoutConfig.primary_camo if editing_slot == "primary" else LoadoutConfig.secondary_camo
	for entry in camo_buttons:
		entry.btn.visible = Progress.shows_camo(gun, entry.key)
		var on: bool = entry.name == equipped
		var b: Button = entry.btn
		b.add_theme_stylebox_override("normal", Sheet.wash(Color("f6d68c70") if on else Color("12120e50")))
		for state in ["hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, Sheet.wash(Color("f6d68c70")) if on else Sheet.surface(true))
		entry.label.add_theme_color_override("font_color", Sheet.GOLD if on else Sheet.WHITE)
		var state := _camo_state(gun, entry.key)
		entry.lock.text = state.short
		entry.swatch.modulate = Color.WHITE if state.open else Color(0.36, 0.37, 0.4)


func _on_select_camo(camo_name: String) -> void:
	var holder := LoadoutConfig.primary_weapon if editing_slot == "primary" else LoadoutConfig.secondary_weapon
	if LoadoutConfig.open_camo(holder, camo_name) != camo_name:
		_show_camo(LoadoutConfig.get_camo_def(camo_name))
		return
	if editing_slot == "primary":
		LoadoutConfig.primary_camo = camo_name
	else:
		LoadoutConfig.secondary_camo = camo_name
	LoadoutConfig.save_active_class()
	_refresh_camo_grid()
	_show_camo({})
	_refresh_class_cards()


func _open_lobby_class() -> void:
	class_return_screen = Screen.CUSTOM_GAME
	_show_screen(Screen.CLASS_SELECT)


func _on_toggle_aim_mode() -> void:
	LoadoutConfig.aim_toggle_mode = not LoadoutConfig.aim_toggle_mode
	LoadoutConfig.save_tuning()
	_refresh_settings()


func _on_toggle_fps() -> void:
	LoadoutConfig.show_fps = not LoadoutConfig.show_fps
	LoadoutConfig.save_tuning()
	_refresh_settings()


func _cycle_replay() -> void:
	LoadoutConfig.cycle_replay()
	_refresh_settings()

func _on_toggle_sprint_mode() -> void:
	LoadoutConfig.sprint_toggle_mode = not LoadoutConfig.sprint_toggle_mode
	LoadoutConfig.save_tuning()
	_refresh_settings()


func _refresh_settings() -> void:
	set_aim_btn.text = "AIM DOWN SIGHTS     /     " + ("TOGGLE" if LoadoutConfig.aim_toggle_mode else "HOLD")
	set_fps_btn.text = "FPS COUNTER     /     " + ("ON" if LoadoutConfig.show_fps else "OFF")
	if set_sprint_btn != null:
		set_sprint_btn.text = "SPRINT     /     " + ("TOGGLE" if LoadoutConfig.sprint_toggle_mode else "HOLD")
		set_replay_btn.text = LoadoutConfig.replay_label()


# After a Find Game match everybody meets in the same lobby.
func _rejoin() -> void:
	var social=get_node_or_null("/root/FriendsService")
	var last: Dictionary = find_panel.again
	var view := "PARTY_FIND %s %d" % [last.mode,int(last.bots)]
	if social and social.party_code!="" and not social.party_host and social.party_view!=view:
		# The host went somewhere else in the meantime.
		if last.get("socket"): last.socket.close()
		_follow_party(social.party_view if social.party_view!="" else "PARTY_MAIN")
		return
	find_panel.resume()
	_show_screen(Screen.FIND_GAME)

func _follow_party(view: String) -> void:
	if view.begins_with("PARTY_FIND"):
		# "PARTY_FIND <mode> <with bots>" is the lobby the host picked.
		find_panel.disconnect_lobby()
		find_panel.choose(view.get_slice(" ",1),view.ends_with(" 1"))
		_show_screen(Screen.FIND_GAME)
		return
	_show_screen({"PARTY_CUSTOM":Screen.CUSTOM_GAME,"PARTY_MAIN":Screen.MAIN}[view])

# Back to the modes. A guest who leaves the lobby leaves the party with it.
func _leave_lobby() -> void:
	var social=get_node_or_null("/root/FriendsService")
	var guest: bool=social and social.party_code!="" and not social.party_host
	_show_screen(Screen.MAIN if guest else Screen.MODE_SELECT)

func _show_screen(scr: int) -> void:
	var social=get_node_or_null("/root/FriendsService")
	if scr in [Screen.MAIN,Screen.MODE_SELECT,Screen.FIND_GAME,Screen.CUSTOM_GAME] and social and social.party_code!="":
		var view: String={Screen.MAIN:"PARTY_MAIN",Screen.MODE_SELECT:"PARTY_MAIN",Screen.CUSTOM_GAME:"PARTY_CUSTOM",
			Screen.FIND_GAME:"PARTY_FIND %s %d" % [find_panel.mode,int(find_panel.with_bots)]}[scr]
		if social.party_host:
			social.set_party_view(view)
		elif scr==Screen.MODE_SELECT or (view!=social.party_view and scr!=Screen.MAIN):
			social.show_toast("WAITING FOR THE PARTY HOST")
			return
		elif scr==Screen.MAIN and (social.party_view=="PARTY_CUSTOM" or social.party_view.begins_with("PARTY_FIND")):
			social.leave_custom_party()
			return
	if scr==Screen.FIND_GAME and not find_panel.active: find_panel.search()
	if social and social.popup: social.popup.hide()
	if scr == Screen.SETTINGS:
		settings_return = current_screen
	if scr in [Screen.MAIN,Screen.MODE_SELECT,Screen.CUSTOM_GAME]:
		find_panel.disconnect_lobby()
	home_invite_panel.hide()
	current_screen = scr
	# Its class editor and settings keep what the lobby or the menu they were opened from had.
	if scr in [Screen.MAIN,Screen.MODE_SELECT,Screen.FIND_GAME,Screen.CUSTOM_GAME,Screen.BARRACKS]:
		LoadoutConfig.play_custom(scr == Screen.CUSTOM_GAME)
	if scr in [Screen.CUSTOM_GAME,Screen.MODE_SELECT,Screen.FIND_GAME]:
		get_node("/root/VideoConfig").prepare_map(LoadoutConfig.get_selected_map().scene)
	backdrop.visible = scr != Screen.MAIN
	main_panel.visible = (scr == Screen.MAIN)
	barracks.visible = scr == Screen.BARRACKS
	if scr == Screen.MAIN:
		main_panel.restore_focus()
	custom_panel.visible = (scr == Screen.CUSTOM_GAME)
	settings_panel.visible = (scr == Screen.SETTINGS)
	class_panel.visible = (scr == Screen.CLASS_SELECT)
	weapon_panel.visible = (scr == Screen.WEAPON_SELECT)
	camo_panel.visible = (scr == Screen.CAMO_SELECT)
	attachment_panel.visible = scr == Screen.ATTACHMENT_SELECT
	find_panel.visible = scr == Screen.FIND_GAME
	mode_panel.visible = scr == Screen.MODE_SELECT
	if scr == Screen.BARRACKS:
		barracks.start_edit()
	elif scr == Screen.MODE_SELECT:
		mode_panel.focus_first()
	elif scr == Screen.FIND_GAME:
		find_panel.first.grab_focus()
	elif scr == Screen.WEAPON_SELECT:
		weapon_grid.get_child(0).grab_focus()
	elif scr == Screen.ATTACHMENT_SELECT:
		attachment_panel.focus_first()
	elif scr == Screen.CAMO_SELECT:
		camo_grid.get_child(0).grab_focus()
	elif scr == Screen.CLASS_SELECT:
		_refresh_class_cards()
		_refresh_slot_hover_styles()
		class_slot_btns[LoadoutConfig.active_class_idx].btn.grab_focus()
	elif scr == Screen.CUSTOM_GAME:
		custom_panel.close_tab()
		custom_panel.start.grab_focus()
	elif scr == Screen.SETTINGS:
		_refresh_settings()
		sliders.sensitivity.grab_focus()
	else:
		hovered_slot = ""


func _build_keybinds_page(settings_sheet: Node) -> void:
	settings_sheet.action("KEYBINDS", func() -> void:
		if keybinds_page != null:
			_refresh_keybind_buttons()
			keybinds_page.show()
	, false)

	keybinds_page = ColorRect.new()
	keybinds_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	keybinds_page.color = Color(0.02, 0.03, 0.04, 0.90)
	keybinds_page.visible = false
	settings_panel.add_child(keybinds_page)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	keybinds_page.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 560)
	card.add_theme_stylebox_override("panel", _card_style(true))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SETTINGS  //  KEYBINDS   (CLICK AN ACTION, THEN PRESS ANY KEY)"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Sheet.GOLD)
	vb.add_child(hdr)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(640, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)

	keybind_btns.clear()
	for pair in LoadoutConfig.KEYBIND_LABELS:
		var act_id: String = str(pair[0])
		var act_lbl: String = str(pair[1])
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(row)
		var nl := Label.new()
		nl.text = act_lbl
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 14)
		nl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
		row.add_child(nl)
		var kb := Button.new()
		kb.custom_minimum_size = Vector2(170, 34)
		kb.text = "[ %s ]" % LoadoutConfig.get_bind_label(act_id)
		Sheet.style(kb, true, false)
		kb.pressed.connect(func(a := act_id) -> void:
			rebinding_action = a
			_refresh_keybind_buttons()
		)
		row.add_child(kb)
		keybind_btns[act_id] = kb

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)
	var rst := Button.new()
	rst.text = "RESET DEFAULTS"
	rst.custom_minimum_size = Vector2(200, 40)
	Sheet.style(rst, true, false)
	rst.pressed.connect(func() -> void:
		rebinding_action = ""
		LoadoutConfig.reset_keybinds()
		_refresh_keybind_buttons()
	)
	foot.add_child(rst)
	var bck := Button.new()
	bck.text = "BACK  [ESC]"
	bck.custom_minimum_size = Vector2(200, 40)
	Sheet.style(bck, true, true)
	bck.pressed.connect(func() -> void:
		rebinding_action = ""
		keybinds_page.hide()
	)
	foot.add_child(bck)


func _refresh_keybind_buttons() -> void:
	for act_id in keybind_btns.keys():
		var kb: Button = keybind_btns[act_id]
		if rebinding_action == act_id:
			kb.text = "PRESS A KEY..."
			Sheet.style(kb, true, true)
		else:
			kb.text = "[ %s ]" % LoadoutConfig.get_bind_label(act_id)
			Sheet.style(kb, true, false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(main_panel):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if not rebinding_action.is_empty():
			if kev.physical_keycode != KEY_ESCAPE:
				LoadoutConfig.set_bind(rebinding_action, kev.physical_keycode)
			rebinding_action = ""
			_refresh_keybind_buttons()
			get_viewport().set_input_as_handled()
			return
		if current_screen == Screen.CLASS_SELECT and kev.keycode == KEY_C:
			if hovered_slot != "":
				_open_camo_for_slot(hovered_slot)
				get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE:
			if home_invite_panel.visible:
				_toggle_home_invite_panel()
				get_viewport().set_input_as_handled()
				return
			if current_screen==Screen.CUSTOM_GAME and custom_panel.selected_tab>=0:
				custom_panel.close_tab()
				get_viewport().set_input_as_handled()
				return
			if current_screen == Screen.SETTINGS and keybinds_page != null and keybinds_page.visible:
				keybinds_page.hide()
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.SETTINGS and display_page.visible:
				display_page.back()
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.SETTINGS:
				_show_screen(settings_return)
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.ATTACHMENT_SELECT:
				_close_attachments()
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.CAMO_SELECT or current_screen == Screen.WEAPON_SELECT:
				_show_screen(Screen.CLASS_SELECT)
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.CLASS_SELECT:
				_show_screen(class_return_screen)
				get_viewport().set_input_as_handled()
			elif current_screen == Screen.FIND_GAME:
				_leave_lobby()
				get_viewport().set_input_as_handled()
			elif current_screen in [Screen.CUSTOM_GAME,Screen.MODE_SELECT,Screen.BARRACKS]:
				_show_screen(Screen.MAIN)
				get_viewport().set_input_as_handled()


var _ui_music: AudioStreamPlayer
var _ui_click: AudioStreamPlayer
var _ui_hover: AudioStreamPlayer

func _setup_mw2_menu_audio() -> void:
	if DisplayServer.get_name() == "headless" or "--sunset-export-test" in OS.get_cmdline_user_args():
		return
	if ResourceLoader.exists("res://sunset/audio/mw2_ui/mw2_mainmenu.mp3"):
		_ui_music = AudioStreamPlayer.new()
		_ui_music.stream = load("res://sunset/audio/mw2_ui/mw2_mainmenu.mp3") as AudioStream
		_ui_music.volume_db = -11.0
		_ui_music.finished.connect(func():
			if is_instance_valid(_ui_music) and _ui_music.is_inside_tree():
				_ui_music.play())
		add_child(_ui_music)
		_ui_music.play()
	if ResourceLoader.exists("res://sunset/audio/mw2_ui/mw2_ui_click.wav"):
		_ui_click = AudioStreamPlayer.new()
		_ui_click.stream = load("res://sunset/audio/mw2_ui/mw2_ui_click.wav") as AudioStream
		_ui_click.volume_db = -7.0
		add_child(_ui_click)
	if ResourceLoader.exists("res://sunset/audio/mw2_ui/mw2_ui_hover.wav"):
		_ui_hover = AudioStreamPlayer.new()
		_ui_hover.stream = load("res://sunset/audio/mw2_ui/mw2_ui_hover.wav") as AudioStream
		_ui_hover.volume_db = -14.0
		add_child(_ui_hover)
	get_tree().node_added.connect(_wire_button_audio)
	call_deferred("_wire_existing_buttons")

func _wire_existing_buttons() -> void:
	for b in find_children("*", "BaseButton", true, false):
		_wire_button_audio(b)

func _wire_button_audio(n: Node) -> void:
	if not (n is BaseButton) or not is_instance_valid(self) or not is_inside_tree():
		return
	var btn := n as BaseButton
	if btn.get_meta("_mw2_sfx", false):
		return
	btn.set_meta("_mw2_sfx", true)
	btn.mouse_entered.connect(func():
		if _ui_hover != null and is_instance_valid(_ui_hover) and _ui_hover.is_inside_tree():
			_ui_hover.play())
	btn.pressed.connect(func():
		if _ui_click != null and is_instance_valid(_ui_click) and _ui_click.is_inside_tree():
			_ui_click.play())

const Social = preload("res://sunset/social_ui.gd")

func _build_home_invite_panel() -> void:
	home_invite_panel = PanelContainer.new()
	home_invite_panel.hide()
	home_invite_panel.add_theme_stylebox_override("panel",Social.glass(false,18))
	main_panel.canvas.add_child(home_invite_panel)
	home_invite_panel.anchor_left=0.64
	home_invite_panel.anchor_right=0.64
	home_invite_panel.anchor_top=0.5
	home_invite_panel.anchor_bottom=0.5
	home_invite_panel.offset_left=-215
	home_invite_panel.offset_right=215
	home_invite_panel.offset_top=-206
	home_invite_panel.offset_bottom=206
	home_invite_list=Social.friends(home_invite_panel,_toggle_home_invite_panel,false)
	home_invite_panel.visibility_changed.connect(func():
		main_panel.friends_open=home_invite_panel.visible
		main_panel.canvas.queue_redraw())

func _toggle_home_invite_panel() -> void:
	home_invite_panel.visible=not home_invite_panel.visible
	if home_invite_panel.visible:
		var fs=get_node_or_null("/root/FriendsService")
		if fs: fs.request_online_list()
		_refresh_home_invite_list()
		home_invite_panel.modulate.a=0.3
		create_tween().tween_property(home_invite_panel,"modulate:a",1.0,0.15)
	else:
		main_panel.buttons[2].grab_focus()

func _refresh_home_invite_list() -> void:
	if is_inside_tree() and home_invite_panel.visible: Social.populate(home_invite_list,false)

func _on_play_pressed() -> void:
	if current_screen != Screen.CUSTOM_GAME:
		return
	var fs := get_node_or_null("/root/FriendsService")
	if fs and fs.party_code!="" and not fs.party_host: return
	if fs != null and fs.start_custom_party():
		return
	LoadoutConfig.bots_start_enabled = LoadoutConfig.bot_count > 0
	# Fail in the lobby instead of loading a static scene without its gameplay script.
	var missing := PackedStringArray()
	for path in ["res://assets/fx/mw3/rpg_gloss.png", "res://assets/hud/cod_hitmarker.png"]:
		if not ResourceLoader.exists(path):
			missing.append(path)
	for path in ["res://assets/weapons/mw2_weapons.json", "res://assets/an94/an94_movement.json",
			"res://assets/nuketown/windows.json", "res://gsc/sunset/bo2_bots.gsc",
			"res://gsc/sunset/bo2_modes.gsc", "res://gsc/sunset/bo2_ffa_spawns.gsc"]:
		if not FileAccess.file_exists(path):
			missing.append(path)
	var map_def: Dictionary = LoadoutConfig.get_selected_map()
	if missing.is_empty() and get_node("/root/VideoConfig").load_map_scene(str(map_def["scene"]), LoadoutConfig.game_mode, str(map_def["name"])) == OK:
		return
	push_error("Match failed to load. Missing files: ",missing)
	var notice := AcceptDialog.new()
	notice.title = "Match unavailable"
	notice.dialog_text = "This build is missing game data. Please use a complete Windows export."
	add_child(notice)
	notice.close_requested.connect(notice.queue_free)
	notice.confirmed.connect(notice.queue_free)
	notice.popup_centered()
