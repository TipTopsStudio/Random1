extends Control

const GOLD := Color("ffda89")
const WHITE := Color("f6f7f3")
const DIM := Color("bed0d4")
const LINE := Color("f7f6ef69")
var reveal: Tween
var stage := Control.new()
var rail := VBoxContainer.new()
var body := VBoxContainer.new()
var kicker := Label.new()
var title := Label.new()
var right := Control.new()
var footer := HBoxContainer.new()

func _init(section: String, heading: String) -> void:
	kicker.text = section
	title.text = heading

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(stage)
	stage.draw.connect(_draw_panel)
	for label in [kicker,title]:
		stage.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.position = Vector2(0,55 if label==kicker else 80)
		label.size.x = 352
		label.add_theme_font_size_override("font_size",14 if label==kicker else 36)
		label.add_theme_color_override("font_color",GOLD if label==kicker else WHITE)
	stage.add_child(rail)
	rail.position = Vector2(0,152)
	rail.custom_minimum_size.x = 376
	rail.add_theme_constant_override("separation",3)
	stage.add_child(footer)
	footer.position = Vector2(0,551)
	footer.custom_minimum_size.x = 376
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation",0)
	stage.add_child(right)
	right.position = Vector2(452,58)
	right.size = Vector2(640,532)
	right.add_child(body)
	body.custom_minimum_size.x = 640
	body.add_theme_constant_override("separation",7)
	visibility_changed.connect(_reveal)
	resized.connect(_fit)
	_fit()

func _reveal() -> void:
	if not is_visible_in_tree():
		return
	if reveal:
		reveal.kill()
	# Keep the backdrop steady and ease in the new controls.
	stage.modulate.a = 0.45
	reveal = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal.tween_property(stage,"modulate:a",1.0,0.14)

func _fit() -> void:
	var factor := minf(1.0,minf(size.x/1152.0,size.y/648.0))
	if factor <= 0:
		return
	stage.scale = Vector2.ONE*factor
	stage.size = size/factor
	stage.position = (size-Vector2(1152,648)*factor)/2
	stage.queue_redraw()

func _draw_panel() -> void:
	var pad := (stage.size-Vector2(1152,648))/2
	var left := -pad.x
	var start := Vector2(left,-pad.y)
	var end := Vector2(376,648+pad.y)
	var dark := Color("1817120c")
	var solid := Color("17171749")
	stage.draw_polygon([start,Vector2(376,start.y),end,Vector2(left,end.y)],[dark,solid,solid,dark])
	for y in [136,539]:
		stage.draw_polygon([Vector2(0,y),Vector2(376,y),Vector2(376,y+1),Vector2(0,y+1)],[Color.TRANSPARENT,LINE,LINE,Color.TRANSPARENT])

# A thin bar for progress towards something.
static func meter(share: float, color := GOLD, thick := 4.0) -> ColorRect:
	var track := ColorRect.new()
	track.color = Color("f7f6ef26")
	track.custom_minimum_size.y = thick
	track.mouse_filter = MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = color
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	track.add_child(fill)
	fill_meter(track, share)
	return track

static func fill_meter(track: ColorRect, share: float) -> void:
	var fill := track.get_child(0) as ColorRect
	fill.set_anchors_preset(PRESET_FULL_RECT)
	fill.anchor_right = clampf(share, 0.0, 1.0)
	fill.offset_right = 0.0

# Fades are shared so rebuilding the lobby doesn't allocate a texture per button.
static var fades := {}
static func wash(color: Color, reverse := false) -> StyleBoxTexture:
	var key := color.to_html() + str(reverse)
	if not fades.has(key):
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(color,0),color] if reverse else [color,Color(color,0)])
		var texture := GradientTexture1D.new()
		texture.width = 128
		texture.gradient = ramp
		fades[key] = texture
	var box := StyleBoxTexture.new()
	box.texture = fades[key]
	return box

static func surface(active := false, side := false) -> StyleBox:
	var box: StyleBox = wash(Color("ffe1a21b"),side) if active else StyleBoxEmpty.new()
	box.content_margin_left = 16
	box.content_margin_right = 24 if side else 16
	return box

static func style(b: Button, side := false, active := false) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if side else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",19 if side else 16)
	b.add_theme_stylebox_override("normal",surface(active,side))
	b.add_theme_color_override("font_color",GOLD if active else WHITE)
	b.add_theme_color_override("font_disabled_color",Color("e3e1da99"))
	b.add_theme_stylebox_override("disabled",surface(false,side))
	for state in ["hover","pressed","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,surface(true,side) if state != "focus" or not active else StyleBoxEmpty.new())
		b.add_theme_color_override("font_"+state+"_color",GOLD)

func action(text: String, callback: Callable, bottom := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	style(b,true)
	if bottom:
		b.add_theme_font_size_override("font_size",15)
		footer.add_child(b)
	else:
		rail.add_child(b)
	b.pressed.connect(callback)
	return b

func heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",21)
	label.add_theme_color_override("font_color",WHITE)
	label.custom_minimum_size.y = 48
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := wash(Color("ffffff27"))
	bg.content_margin_left = 16
	label.add_theme_stylebox_override("normal",bg)
	body.add_child(label)
	return label

func settings(sliders: Control, display: Control, back: Callable, toggle_aim: Callable, toggle_fps: Callable, toggle_sprint: Callable, cycle_replay: Callable) -> Array[Button]:
	var controls := action("CONTROLS   /   AUDIO",func(): sliders.sensitivity.grab_focus())
	style(controls,true,true)
	var video := action("DISPLAY   /   VIDEO",func():
		hide()
		display.open())
	display.closed.connect(func():
		show()
		video.grab_focus())
	action("BACK    [ESC]",back,true)
	heading("GAME SETTINGS")
	body.add_child(sliders)
	var options: Array[Button] = []
	var grid := GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for callback in [toggle_aim,toggle_fps,toggle_sprint,cycle_replay]:
		var b := Button.new()
		b.custom_minimum_size.y = 49
		style(b)
		b.pressed.connect(callback)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
		options.append(b)
	return options
