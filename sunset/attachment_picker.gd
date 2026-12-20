extends Control
# The attachment list of Create a Class: every attachment this weapon can carry, for one of its slots.

signal closed
const Sheet = preload("res://sunset/menu_sheet.gd")
const Config = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")
const Progress = preload("res://sunset/progress.gd")

var sheet := Sheet.new("CREATE A CLASS", "ATTACHMENTS")
var title: Label
var portrait := TextureRect.new()
var rank := Label.new()
var meter := Sheet.meter(0.0)
var grid := GridContainer.new()
var remove: Button
var buttons := {} # attachment id -> Button
var slot_id := "primary"
var index := 0
var token_for := "" # pressed once while locked, see main_menu.gd


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sheet)
	title = sheet.heading("")
	portrait.custom_minimum_size = Vector2(352, 150)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.rail.add_child(portrait)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank.add_theme_font_size_override("font_size", 14)
	rank.add_theme_color_override("font_color", Sheet.GOLD)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_left", 60)
	var column := VBoxContainer.new()
	column.add_child(rank)
	column.add_child(meter)
	pad.add_child(column)
	sheet.rail.add_child(pad)
	remove = sheet.action("REMOVE ATTACHMENT", _choose.bind(""))
	sheet.action("BACK TO CLASS    [ESC]", closed.emit, true)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	sheet.body.add_child(grid)


static func weapon(slot: String) -> String:
	return Config.primary_weapon if slot == "primary" else Config.secondary_weapon


static func fitted(slot: String) -> Array:
	return Config.primary_attachments if slot == "primary" else Config.secondary_attachments


func open(slot: String, at: int, picture: Texture2D) -> void:
	slot_id = slot
	token_for = ""
	_fill(at, picture)


func _fill(at: int, picture: Texture2D) -> void:
	var slot := slot_id
	var list := fitted(slot)
	index = mini(at, list.size())
	var gun: String = Config.get_weapon_def(weapon(slot)).key
	portrait.texture = picture
	title.text = "%s    /    ATTACHMENT %d" % [weapon(slot).to_upper(), at + 1]
	rank.text = Progress.level_text(gun)
	var way := Progress.toward(gun)
	Sheet.fill_meter(meter, float(way[0]) / way[1] if way[1] else 1.0)
	remove.disabled = index >= list.size()
	remove.focus_mode = FOCUS_NONE if remove.disabled else FOCUS_ALL
	for old in grid.get_children():
		grid.remove_child(old)
		old.queue_free()
	buttons.clear()
	for id in Progress.attachment_order(gun):
		var here: bool = index < list.size() and list[index] == id
		var reason := ""
		for i in list.size():
			if i != index and reason.is_empty():
				reason = Parts.conflict(gun, id, list[i])
		if not Progress.has_attachment(gun, id):
			reason = "UNLOCKS AT LEVEL %d" % Progress.attachment_level(gun, id)
			if token_for == id: reason = "UNLOCKS FOREVER: PRESS AGAIN TO USE A TOKEN"
			elif Progress.tokens(): reason += " OR WITH A TOKEN"
		var button := _entry(gun, id, here, reason)
		buttons[id] = button
		grid.add_child(button)


func focus_first() -> void:
	var list := fitted(slot_id)
	if index < list.size() and buttons.has(list[index]):
		buttons[list[index]].grab_focus()
		return
	for button: Button in buttons.values():
		if not button.disabled:
			button.grab_focus()
			return


func _entry(gun: String, id: String, here: bool, reason: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(315, 82)
	button.disabled = not reason.is_empty() and not (reason.begins_with("UNLOCKS") and Progress.tokens())
	button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
	button.add_theme_stylebox_override("normal", Sheet.wash(Color("f6d68c38") if here else Color("12120e38")))
	button.add_theme_stylebox_override("disabled", Sheet.wash(Color("12120e20")))
	for state in ["hover", "pressed", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, Sheet.wash(Color("f6d68c50") if here else Color("ffe1a238")))
	button.pressed.connect(_choose.bind(id))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(104, 52)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = Parts.icon(gun, id)
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 1)
	row.add_child(text)
	var note := reason if reason else Parts.about(gun, id)
	for line in [[Parts.label(gun, id).to_upper(), 15, Sheet.GOLD if here else Sheet.WHITE], [note, 12, Sheet.GOLD if reason.begins_with("UNLOCKS") else Sheet.DIM]]:
		var label := Label.new()
		label.text = line[0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", line[2])
		text.add_child(label)
	if here:
		var mark := Label.new()
		mark.text = "EQUIPPED"
		mark.add_theme_font_size_override("font_size", 11)
		mark.add_theme_color_override("font_color", Sheet.GOLD)
		text.add_child(mark)
	row.modulate.a = 0.45 if button.disabled else 1.0
	if reason.begins_with("UNLOCKS"):
		row.modulate.a = 0.8
		icon.modulate.a = 0.35
	for node in row.find_children("*", "Control", true, false) + [row]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
	return button


# Picking the fitted one again takes it off.
func _choose(id: String) -> void:
	var gun: String = Config.get_weapon_def(weapon(slot_id)).key
	if not id.is_empty() and not Progress.has_attachment(gun, id):
		if token_for == id: Progress.use_token(gun + "/" + id)
		token_for = "" if token_for == id else id
		_fill(index, portrait.texture)
		if not buttons[id].disabled: buttons[id].grab_focus()
		return
	var list := fitted(slot_id).duplicate()
	if id.is_empty() or (index < list.size() and list[index] == id):
		if index < list.size():
			list.remove_at(index)
	elif index < list.size():
		list[index] = id
	else:
		list.append(id)
	if slot_id == "primary":
		Config.primary_attachments = list
	else:
		Config.secondary_attachments = list
	Config.save_active_class()
	closed.emit()
