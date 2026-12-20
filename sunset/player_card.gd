extends Control

const BANNER = preload("res://assets/hud/callsign/Banner.png")
const EMBLEM = preload("res://assets/hud/callsign/icon.png")
const EXTRA := 40.0
const Social = preload("res://sunset/social_ui.gd")
const GOLD := Color("e6c584")
const Badge = preload("res://sunset/rank_badge.gd")
var rank := 0 # prestige * 100 + level, 0 when nobody told
var level := Label.new()
var shield := Vector2.ZERO
var row: Label
var collapsed: float
var motion: Tween
var expanded := false
var progress := 0.0
var nickname: Label
var number: Label
var role: Label

func _ready() -> void:
	row = get_parent() as Label
	collapsed = row.custom_minimum_size.y
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.clip_contents = true
	row.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	number = Social.text(self,"",13,GOLD)
	nickname = Social.text(self,"",19,Color("fffdf3"))
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.add_theme_constant_override("outline_size",2)
	nickname.add_theme_color_override("font_outline_color",Color("101110a8"))
	level.add_theme_font_size_override("font_size",13)
	level.add_theme_color_override("font_color",GOLD)
	level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(level)
	row.visibility_changed.connect(_check_visibility)
	hide()

func _check_visibility() -> void:
	if not row.is_visible_in_tree():
		if motion: motion.kill()
		expanded = false
		_resize(0.0)

func expand(active: bool, nick: String, code := 0) -> void:
	if active:
		rank = code
		level.text = "LEVEL %d" % (code%100) if Badge.Progress.valid_rank(code) else ""
		nickname.text = nick
		number.text = row.text.strip_edges().left(2)
		if expanded: _resize(progress)
	if expanded == active: return
	expanded = active
	if motion: motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_method(_resize,progress,1.0 if active else 0.0,0.16 if active else 0.12)

func _resize(amount: float) -> void:
	progress = amount
	var shift := roundf(EXTRA*amount)
	row.custom_minimum_size.y = collapsed + shift
	row.self_modulate.a = 1.0-amount
	if role: role.modulate.a = 1.0-amount
	visible = amount > 0
	modulate.a = amount
	number.position = Vector2(15,shift)
	number.size = Vector2(25,26)
	nickname.position = Vector2(51,shift-1)
	# The level follows the name: the shield always, the word where the row has room for it.
	var high := minf(28,collapsed+2)
	var room := row.size.x-132
	var known := not level.text.is_empty()
	var wide := nickname.get_theme_font("font").get_string_size(nickname.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+6
	nickname.size = Vector2(minf(wide,room-28) if known else room,high)
	shield = Vector2(nickname.position.x+nickname.size.x+12,shift-1+high*0.5)
	level.position = Vector2(shield.x+16,shift-1)
	level.size = Vector2(80,high)
	level.visible = known and level.position.x+62 <= row.size.x-78
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := collapsed+EXTRA
	var offset := roundf(EXTRA*(progress-1.0))
	draw_polygon([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)],
		[Color("22231edd"),Color("161816c6"),Color("25251dd4"),Color("111412e2")])
	draw_rect(Rect2(0,0,2,h),GOLD)
	draw_line(Vector2(2,h-1),Vector2(w,h-1),Color("e6c58455"))
	var badge := 62.0
	var x := w-badge-8
	var width := x-22
	var height := clampf(width*0.096,26,32)
	var strip := Rect2(12,roundf(23-height*0.5)+offset,width,height)
	draw_texture_rect_region(BANNER,strip,Rect2(38,288,1980,188))
	draw_texture_rect(EMBLEM,Rect2(x,5+offset,badge,badge),false)
	Badge.paint(self,shield,10,rank)
	draw_line(Vector2(40,46+offset),Vector2(40,60+offset),Color("e6c58472"))
