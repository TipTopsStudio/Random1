extends Control
const Sheet = preload("res://sunset/menu_sheet.gd")

signal closed
@onready var video = get_node("/root/VideoConfig")
var mode := OptionButton.new()
var pixels := OptionButton.new()
var refresh := HSlider.new()
var ui_scale := HSlider.new()
var ui_label := Label.new()
var cap := HSlider.new()
var sync := OptionButton.new()
var rate_label := Label.new()
var fps_label := Label.new()
var hint := Label.new()
var status := Label.new()
var heading := Label.new()
var fields := VBoxContainer.new()
var buttons := VBoxContainer.new()
var confirm := VBoxContainer.new()
var apply := Button.new()
var available := []
var frequencies := []
var desktop := 0
const GOLD := Color("ffdb89")
const MUTED := Color("ebeae6")

func label(parent: Control, node: Label, title: String, points: int, color: Color) -> void:
	parent.add_child(node)
	node.text = title
	node.add_theme_font_size_override("font_size",points)
	node.add_theme_color_override("font_color",color)

func decorate(button: Button) -> void:
	button.custom_minimum_size = Vector2(175,42)
	Sheet.style(button)
	button.add_theme_font_size_override("font_size",16)

func action(parent: Control, button: Button, title: String, callback: Callable) -> void:
	button.text = title
	decorate(button)
	button.pressed.connect(callback)
	parent.add_child(button)

func row(title: String, widget: Control, readout: Label = null) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Sheet.surface())
	panel.custom_minimum_size.y = 46
	fields.add_child(panel)
	var line := HBoxContainer.new()
	panel.add_child(line)
	var name_label := Label.new()
	label(line,name_label,title,16,Color.WHITE)
	name_label.custom_minimum_size.x = 196
	line.add_child(widget)
	widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	widget.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if readout != null:
		label(line,readout,"",16,GOLD)
		readout.custom_minimum_size.x = 132
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color("ffffff4d")
		bar.content_margin_top = 1.5
		bar.content_margin_bottom = 1.5
		widget.add_theme_stylebox_override("slider",bar)
		var fill := bar.duplicate()
		fill.bg_color = GOLD
		widget.add_theme_stylebox_override("grabber_area",fill)
		widget.add_theme_stylebox_override("grabber_area_highlight",fill)
	else:
		decorate(widget)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := Sheet.new("SETTINGS","DISPLAY")
	add_child(layout)
	var box := layout.body
	heading = layout.heading("VIDEO OUTPUT")
	label(box,status,"",14,MUTED)
	status.add_theme_stylebox_override("normal",Sheet.surface())
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 32
	box.add_child(fields)
	fields.add_theme_constant_override("separation",3)
	for title in ["WINDOWED","BORDERLESS FULLSCREEN","EXCLUSIVE FULLSCREEN"]:
		mode.add_item(title)
	sync.add_item("OFF")
	sync.add_item("ON")
	cap.min_value = 30
	cap.max_value = 501
	cap.step = 1
	refresh.step = 1
	row("DISPLAY MODE",mode)
	row("RESOLUTION",pixels)
	row("REFRESH RATE",refresh,rate_label)
	row("FRAME RATE LIMIT",cap,fps_label)
	row("VERTICAL SYNC",sync)
	ui_scale.min_value = 75
	ui_scale.max_value = 125
	ui_scale.step = 5
	row("UI SCALE",ui_scale,ui_label)
	ui_scale.value_changed.connect(func(_v): update_info())
	label(box,hint,"",15,MUTED)
	hint.custom_minimum_size.y = 82
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal",Sheet.surface())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for bar in [buttons,confirm]:
		layout.rail.add_child(bar)
		bar.add_theme_constant_override("separation",5)
	action(buttons,apply,"APPLY CHANGES",commit)
	action(buttons,Button.new(),"RESTORE DEFAULTS",defaults)
	action(confirm,Button.new(),"REVERT",video.revert)
	action(confirm,Button.new(),"KEEP CHANGES",video.keep)
	for bar in [buttons,confirm]:
		for b in bar.get_children():
			Sheet.style(b,true)
	layout.action("BACK    [ESC]",back,true)
	mode.item_selected.connect(func(_idx): rebuild())
	pixels.item_selected.connect(func(_idx): update_info())
	sync.item_selected.connect(func(_idx): update_info())
	cap.value_changed.connect(func(_v): update_info())
	refresh.value_changed.connect(func(_v): update_info())
	video.changed.connect(reset)

func open() -> void:
	video.error = ""
	if video.current.mode == 0:
		video.current.size = get_window().size
	reset()
	show()
	mode.grab_focus()

func back() -> void:
	if not video.previous.is_empty():
		video.revert()
	else:
		hide()
		closed.emit()

func reset() -> void:
	if video.current.is_empty():
		return
	var pending: bool = not video.previous.is_empty()
	fields.visible = not pending
	confirm.visible = pending
	buttons.visible = not pending
	heading.text = "KEEP THESE DISPLAY SETTINGS?" if pending else "VIDEO OUTPUT"
	var cfg: Dictionary = video.current
	mode.select(cfg.mode)
	ui_scale.set_value_no_signal(cfg.ui)
	cap.set_value_no_signal(501 if cfg.fps == 0 else cfg.fps)
	sync.select(int(cfg.sync))
	rebuild(cfg.size,cfg.hz)
	if pending:
		confirm.get_child(0).grab_focus()
	elif visible:
		mode.grab_focus()

func defaults() -> void:
	mode.select(0)
	ui_scale.set_value_no_signal(100)
	cap.set_value_no_signal(240)
	sync.select(0)
	rebuild(Vector2i(1152,648))

func rebuild(preferred := Vector2i.ZERO, hz := 0) -> void:
	available = video.sizes(mode.selected)
	var native := DisplayServer.screen_get_size(video.screen())
	pixels.clear()
	for size in available:
		pixels.add_item("%d × %d%s" % [size.x,size.y,"    NATIVE" if size == native else ""])
	var idx := available.find(preferred)
	if idx < 0 and mode.selected == 0:
		idx = available.find(Vector2i(1152,648))
	pixels.select(idx if idx >= 0 else available.size()-1)
	frequencies = video.rates()
	desktop = frequencies.front() if frequencies else 0
	frequencies.sort()
	refresh.editable = mode.selected == 2 and frequencies.size() > 1
	refresh.modulate.a = 1.0 if refresh.editable else 0.38
	refresh.set_block_signals(true)
	refresh.max_value = maxi(1,frequencies.size()-1)
	refresh.value = maxi(0,frequencies.find(hz if hz else desktop))
	refresh.set_block_signals(false)
	update_info()

func selection() -> Dictionary:
	var hz: int = frequencies[int(refresh.value)] if refresh.editable else desktop
	return {"ui":int(ui_scale.value),"mode":mode.selected,"size":available[pixels.selected],"fps":0 if cap.value == 501 else int(cap.value),"sync":sync.selected == 1,"hz":0 if hz == desktop else hz}

func update_info() -> void:
	var choice := selection()
	var rate: int = choice.hz if choice.hz else desktop
	status.text = "DISPLAY %02d     /     %s" % [video.screen()+1,mode.get_item_text(mode.selected)]
	rate_label.text = "%d Hz" % rate if rate else "SYSTEM"
	ui_label.text = "%d%%" % choice.ui
	fps_label.text = "%d FPS" % choice.fps if choice.fps else "UNLIMITED"
	apply.disabled = choice == video.current
	var note := "Window size changes with resolution." if mode.selected == 0 else "Resolution scales the 3D scene. The interface stays sharp."
	var detail := "Select exclusive fullscreen to change refresh rate."
	if frequencies.size() <= 1:
		detail = "This display reports only one refresh rate." if desktop else "Refresh rate is managed by Windows."
	elif mode.selected == 2:
		detail = "Refresh rate returns to the desktop setting when you switch away."
	if choice.sync:
		note += "  VSync can limit FPS."
	else:
		note += "  Slide right for unlimited FPS."
	hint.text = video.error if video.error else note + "\n" + detail

func commit() -> void:
	video.preview(selection())

func _process(_delta: float) -> void:
	if visible and confirm.visible:
		var seconds := maxi(0,ceili((video.deadline-Time.get_ticks_msec())/1000.0))
		hint.text = "%s     /     %s     /     %s     /     UI %s\nRestoring previous settings in %d seconds." % [pixels.get_item_text(pixels.selected),rate_label.text,fps_label.text,ui_label.text,seconds]
