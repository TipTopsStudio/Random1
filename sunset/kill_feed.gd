extends VBoxContainer
# Who killed whom with what, at the bottom left. Icons come from tools/build_killfeed_icons.py.

const Config = preload("res://sunset/loadout.gd")
const ICONS := "res://assets/hud/killfeed/%s.png"
const YOU := Color("ffd85e")
const FRIEND := Color("7cc4ff")
const ENEMY := Color("ff7d6e")
const MOST := 5
const STAY := 6.5
const SLIDE := 0.16

# key -> its picture. Loaded with the match, so a kill never waits for the disk.
static var icons := {}

var rows: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	if icons.is_empty():
		var keys := ["melee", "fall", "car", "gl", "headshot"] + Config.Party.CAUSES
		for list in [Config.PRIMARY_WEAPONS, Config.SECONDARY_WEAPONS, Config.LETHAL_EQUIPMENT, Config.TACTICAL_EQUIPMENT]:
			for def in list: keys.append(def.key)
		for key in keys:
			if ResourceLoader.exists(ICONS % key): icons[key] = load(ICONS % key)


# Killer and victim are [name, colour]. Without a killer somebody died by himself.
func kill(killer: Array, victim: Array, cause: String, head := false) -> void:
	var edge := Color.TRANSPARENT
	if killer and killer[1] == YOU: edge = YOU
	elif victim[1] == YOU: edge = ENEMY
	var line := _row(edge)
	if killer: _name(line, killer)
	if not icons.has(cause): cause = "frag" # online an explosion does not always say what it was
	_icon(line, cause, Color.WHITE, 26)
	if head: _icon(line, "headshot", Color("ff5a48"), 20)
	_name(line, victim)
	rows[-1].cause = cause
	rows[-1].head = head


func note(text: String, color: Color) -> void:
	_name(_row(Color.TRANSPARENT), [text, color], 14)


func _row(edge: Color) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var mine := edge.a > 0.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.035, 0.045, 0.78).lerp(Color(edge, 0.78), 0.16 if mine else 0.0)
	back.border_color = edge if mine else Color(1, 1, 1, 0.16)
	back.border_width_left = 4 if mine else 2
	back.set_corner_radius_all(3)
	back.content_margin_left = 12
	back.content_margin_right = 14
	back.content_margin_top = 2
	back.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", back)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 26
	line.add_theme_constant_override("separation", 11)
	panel.add_child(line)
	panel.modulate.a = 0.0
	add_child(panel)
	rows.append({"panel": panel, "back": back, "left": STAY, "age": 0.0, "cause": "", "head": false})
	while rows.size() > MOST: _drop(0)
	return line


func _name(line: HBoxContainer, who: Array, size := 16) -> void:
	var label := Label.new()
	label.text = who[0]
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", who[1])
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 4)
	line.add_child(label)


func _icon(line: HBoxContainer, key: String, color: Color, height: int) -> void:
	var picture: Texture2D = icons[key]
	var icon := TextureRect.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.texture = picture
	icon.modulate = color
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2(minf(84, float(picture.get_width()) * height / picture.get_height()), height)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(icon)


func _drop(i: int) -> void:
	rows[i].panel.queue_free()
	remove_child(rows[i].panel)
	rows.remove_at(i)


# A row slides in from the left, flashes when it is about you, and fades out at the end.
func update(delta: float) -> void:
	for i in range(rows.size() - 1, -1, -1):
		var row: Dictionary = rows[i]
		row.left -= delta
		row.age += delta
		if row.left <= 0.0:
			_drop(i)
			continue
		var come := 1.0 - pow(1.0 - minf(row.age / SLIDE, 1.0), 3.0)
		row.back.content_margin_left = lerpf(0.0, 12.0, come)
		row.panel.modulate = Color.WHITE * (1.0 + 0.7 * clampf(1.0 - row.age / 0.3, 0.0, 1.0))
		row.panel.modulate.a = come * clampf(row.left / 0.6, 0.0, 1.0)
