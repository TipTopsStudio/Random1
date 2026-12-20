extends VBoxContainer

const Config = preload("res://sunset/loadout.gd")
signal tuning_changed
var sensitivity := HSlider.new()
var aim_sensitivity := HSlider.new()
var scoped_sensitivity := HSlider.new()
var field := HSlider.new()
var volume := HSlider.new()
var dirty := false

func _ready() -> void:
	add_theme_constant_override("separation",6)
	add_setting("MOUSE SENSITIVITY",sensitivity,0.2,3.0,0.05,Config.mouse_sens/0.0022,"%.2f×")
	add_setting("ADS SPEED (NORMAL)",aim_sensitivity,0.2,3.0,0.05,Config.aim_sens,"%.2f×")
	add_setting("SCOPED ADS SPEED (SNIPERS)",scoped_sensitivity,0.2,3.0,0.05,Config.scoped_aim_sens,"%.2f×")
	add_setting("FIELD OF VIEW",field,60,120,1,Config.fov_deg,"%d°")
	add_setting("MASTER VOLUME",volume,0,100,1,roundf(Config.master_volume*100),"%d%%")
	visibility_changed.connect(save)

func add_setting(title: String, slider: HSlider, low: float, high: float, step: float, initial: float, format: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("00000000")
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 7
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel",style)
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	panel.add_child(stack)
	var line := HBoxContainer.new()
	stack.add_child(line)
	var caption := Label.new()
	caption.text = title
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(caption)
	var readout := Label.new()
	readout.add_theme_color_override("font_color",Color("ffda88"))
	line.add_child(readout)
	stack.add_child(slider)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size = Vector2(320,22)
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("ffffff4d")
	bar.content_margin_top = 1.5
	bar.content_margin_bottom = 1.5
	slider.add_theme_stylebox_override("slider",bar)
	var fill := bar.duplicate()
	fill.bg_color = Color("ffda88")
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	readout.text = format % slider.value
	slider.value_changed.connect(func(value: float):
		readout.text = format % value
		Config.mouse_sens = sensitivity.value * 0.0022
		Config.aim_sens = aim_sensitivity.value
		Config.scoped_aim_sens = scoped_sensitivity.value
		Config.fov_deg = field.value
		Config.master_volume = volume.value / 100.0
		Config.apply_audio_settings()
		dirty = true
		tuning_changed.emit())

func save() -> void:
	if dirty:
		Config.save_tuning()
		dirty = false

func _exit_tree() -> void:
	save()
