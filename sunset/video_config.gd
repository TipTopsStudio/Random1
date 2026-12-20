extends Node

const Loadout = preload("res://sunset/loadout.gd")

# Shared across scene changes. The renderer scales the world independently of the HUD.
var path := "user://display.cfg"
var monitor
var started := false
var current := {}
var previous := {}
var deadline := 0
var error := ""
var old_position := Vector2i.ZERO
var old_mode := 0
var fps_layer: CanvasLayer
var fps_label: Label
var fps_accum := 0.0
var fps_frames := 0
var load_layer: CanvasLayer
var load_root: Control
var load_title: Label
var load_mode: Label
var load_status: Label
var load_bar_fill: ColorRect
var load_path := ""
var load_stage := 0 # 0=idle, 1=threaded_loading, 2=switching, 3=fading_out
var load_visual_prog := 0.0
var load_fade_t := 0.0
signal changed

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	fps_layer = CanvasLayer.new()
	fps_layer.layer = 120
	add_child(fps_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_layer.add_child(root)
	fps_label = Label.new()
	fps_label.anchor_left = 1.0
	fps_label.anchor_right = 1.0
	fps_label.anchor_top = 0.0
	fps_label.anchor_bottom = 0.0
	fps_label.offset_left = -130
	fps_label.offset_right = -14
	fps_label.offset_top = 10
	fps_label.offset_bottom = 36
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fps_label.add_theme_font_size_override("font_size", 15)
	fps_label.add_theme_color_override("font_color", Color(0.72, 0.96, 0.66, 0.96))
	fps_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	fps_label.add_theme_constant_override("outline_size", 3)
	fps_label.text = "0 FPS"
	fps_label.visible = Loadout.show_fps
	root.add_child(fps_label)
	_build_loading_screen()

func _build_loading_screen() -> void:
	load_layer = CanvasLayer.new()
	load_layer.layer = 130
	add_child(load_layer)
	load_root = Control.new()
	load_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_root.visible = false
	load_layer.add_child(load_root)

	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://sunset/avenue.jpg"):
		bg.texture = load("res://sunset/avenue.jpg") as Texture2D
	load_root.add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.05, 0.42)
	load_root.add_child(shade)

	var bottom_band := ColorRect.new()
	bottom_band.anchor_left = 0.0
	bottom_band.anchor_right = 1.0
	bottom_band.anchor_top = 1.0
	bottom_band.anchor_bottom = 1.0
	bottom_band.offset_top = -112
	bottom_band.offset_bottom = 0
	bottom_band.color = Color(0.03, 0.04, 0.06, 0.84)
	load_root.add_child(bottom_band)

	load_title = Label.new()
	load_title.text = "NUKETOWN"
	load_title.position = Vector2(46, 36)
	load_title.add_theme_font_size_override("font_size", 38)
	load_title.add_theme_color_override("font_color", Color.WHITE)
	load_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	load_title.add_theme_constant_override("outline_size", 5)
	load_root.add_child(load_title)

	load_mode = Label.new()
	load_mode.text = "TEAM DEATHMATCH"
	load_mode.position = Vector2(48, 84)
	load_mode.add_theme_font_size_override("font_size", 16)
	load_mode.add_theme_color_override("font_color", Color("ffc361"))
	load_mode.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	load_mode.add_theme_constant_override("outline_size", 3)
	load_root.add_child(load_mode)

	load_status = Label.new()
	load_status.text = "LOADING NUKETOWN..."
	load_status.anchor_left = 0.0
	load_status.anchor_right = 1.0
	load_status.anchor_top = 1.0
	load_status.anchor_bottom = 1.0
	load_status.offset_left = 48
	load_status.offset_right = -48
	load_status.offset_top = -88
	load_status.offset_bottom = -60
	load_status.add_theme_font_size_override("font_size", 14)
	load_status.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95, 0.92))
	load_root.add_child(load_status)

	var bar_bg := ColorRect.new()
	bar_bg.anchor_left = 0.0
	bar_bg.anchor_right = 1.0
	bar_bg.anchor_top = 1.0
	bar_bg.anchor_bottom = 1.0
	bar_bg.offset_left = 48
	bar_bg.offset_right = -48
	bar_bg.offset_top = -50
	bar_bg.offset_bottom = -38
	bar_bg.color = Color(0.16, 0.18, 0.22, 0.92)
	load_root.add_child(bar_bg)

	load_bar_fill = ColorRect.new()
	load_bar_fill.anchor_left = 0.0
	load_bar_fill.anchor_right = 0.0
	load_bar_fill.anchor_top = 0.0
	load_bar_fill.anchor_bottom = 1.0
	load_bar_fill.color = Color("ffc361")
	bar_bg.add_child(load_bar_fill)

# Start one background read in the lobby. The scene shares subresources
# between world and props, so keep its dependencies on a single loader.
var prefetched_map := ""
func prepare_map(scene_path: String) -> void:
	if load_stage != 0 or not prefetched_map.is_empty() or load_root == null or "--sunset-export-test" in OS.get_cmdline_user_args():
		return
	if "--script" in OS.get_cmdline_args() and not "--test-loading" in OS.get_cmdline_user_args():
		return
	if ResourceLoader.load_threaded_request(scene_path,"PackedScene",false)==OK:
		prefetched_map = scene_path

var solo_find_game := false

func load_map_scene(scene_path: String, mode_key := "", map_name := "NUKETOWN", solo_matchmaking := false) -> Error:
	if load_stage == 0:
		solo_find_game = solo_matchmaking
	if DisplayServer.get_name() == "headless" or ("--script" in OS.get_cmdline_args() and not "--test-loading" in OS.get_cmdline_user_args()) or "--sunset-export-test" in OS.get_cmdline_user_args() or load_root == null:
		return get_tree().change_scene_to_file(scene_path)
	if load_stage != 0:
		return OK
	load_path = scene_path
	load_visual_prog = 0.04
	load_fade_t = 0.0
	load_title.text = map_name.to_upper()
	var mkey := mode_key if not mode_key.is_empty() else Loadout.game_mode
	load_mode.text = Loadout.get_mode_display_name(mkey)
	load_status.text = "LOADING %s...  0%%" % map_name.to_upper()
	load_bar_fill.anchor_right = load_visual_prog
	load_root.modulate.a = 1.0
	load_root.visible = true
	var err := OK
	if prefetched_map == scene_path:
		prefetched_map = ""
	else:
		err = ResourceLoader.load_threaded_request(scene_path,"PackedScene",false)
	if err != OK:
		load_root.visible = false
		return get_tree().change_scene_to_file(scene_path)
	load_stage = 1
	return OK

func handle() -> int:
	return DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)

func rates() -> Array:
	var result: Array = monitor.rates(handle()) if monitor != null else []
	if result.is_empty():
		var desktop := roundi(DisplayServer.screen_get_refresh_rate(screen()))
		if desktop > 1:
			result.append(desktop)
	return result

func screen() -> int:
	return DisplayServer.window_get_current_screen()

func sizes(mode: int) -> Array:
	var native := DisplayServer.screen_get_size(screen())
	var available := DisplayServer.screen_get_usable_rect(screen()).size
	var result := []
	if mode == 0:
		for size in [Vector2i(960,540),Vector2i(1152,648),Vector2i(1280,720),Vector2i(1366,768),Vector2i(1440,810),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3200,1800),Vector2i(3840,2160)]:
			if size.x <= available.x - 16 and size.y <= available.y - 40:
				result.append(size)
		if current.mode == 0 and not current.size in result:
			result.append(current.size)
		if result.is_empty():
			result.append(Vector2i(800,450))
	else:
		for height in [540,648,720,768,810,900,1080,1200,1440,1600,1800,2160]:
			if height < native.y and height >= native.y * 0.25:
				result.append(Vector2i(roundi(float(native.x)*height/native.y),height))
		result.append(native)
	return result

func start() -> void:
	if started or DisplayServer.get_name() == "headless":
		return
	started = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ClassDB.class_exists("SunsetMonitor"):
		monitor = ClassDB.instantiate("SunsetMonitor")
	var mode := [Window.MODE_WINDOWED,Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN].find(get_window().mode)
	current = {"mode":maxi(0,mode),"size":get_window().size,"ui":100,"fps":Engine.max_fps,"hz":0,"sync":DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED}
	if "--sunset-export-test" in OS.get_cmdline_user_args() or "--script" in OS.get_cmdline_args():
		return
	restore_saved()

func restore_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	var saved := current.duplicate()
	for key in saved:
		var value = cfg.get_value("video",key,saved[key])
		if typeof(value) != typeof(saved[key]):
			return
		saved[key] = value
	if valid(saved):
		var fallback := current.duplicate()
		if not apply_video(saved):
			saved.hz = 0
			if not apply_video(saved):
				apply_video(fallback)

func valid(options: Dictionary) -> bool:
	return options.ui >= 75 and options.ui <= 125 and options.mode in [0,1,2] and options.size in sizes(options.mode) and (options.fps == 0 or options.fps >= 30 and options.fps <= 500) and (options.hz == 0 or options.mode == 2 and options.hz in rates())

func apply_video(options: Dictionary) -> bool:
	var win := get_window()
	var target = [Window.MODE_WINDOWED,Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN][options.mode]
	var rect := DisplayServer.screen_get_usable_rect(screen())
	var native := DisplayServer.screen_get_size(screen())
	if monitor != null and not monitor.restore_rate():
		return false
	if win.mode != target:
		win.mode = target
	if options.mode == 0:
		win.scaling_3d_scale = 1.0
		if win.size != options.size or old_mode == Window.MODE_MAXIMIZED:
			win.size = options.size
			win.position = rect.position + (rect.size - win.size)/2
	else:
		win.scaling_3d_scale = float(options.size.y) / native.y
	if options.hz and (monitor == null or not monitor.apply_rate(handle(),options.hz)):
		return false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if options.sync else DisplayServer.VSYNC_DISABLED)
	win.content_scale_factor = options.ui / 100.0
	Engine.max_fps = options.fps
	current = options.duplicate()
	return true

func preview(options: Dictionary) -> void:
	if not previous.is_empty():
		return
	error = ""
	if not valid(options):
		error = "Display options changed. Choose a supported mode."
		changed.emit()
		return
	old_position = get_window().position
	old_mode = get_window().mode
	previous = current.duplicate()
	if not apply_video(options):
		error = "Windows declined this display mode. Previous settings restored."
		revert()
		return
	deadline = Time.get_ticks_msec() + 15000
	changed.emit()

func keep() -> void:
	if previous.is_empty():
		return
	var cfg := ConfigFile.new()
	for key in current:
		cfg.set_value("video",key,current[key])
	if cfg.save(path) != OK:
		error = "Unable to save display settings. Changes are temporary."
	previous.clear()
	changed.emit()

func revert() -> void:
	if previous.is_empty():
		return
	var original := previous.duplicate()
	previous.clear()
	if not apply_video(original):
		original.hz = 0
		apply_video(original)
		error = "Using the desktop refresh rate."
	if original.mode == 0:
		get_window().position = old_position
		get_window().mode = old_mode
	changed.emit()

func _process(delta: float) -> void:
	if not previous.is_empty() and Time.get_ticks_msec() >= deadline:
		revert()
	if load_stage == 1:
		var _op = preload("res://sunset/online_play.gd")
		if not _op.pending.is_empty() and _op.pending[0] is WebSocketPeer:
			(_op.pending[0] as WebSocketPeer).poll()
		var prog := []
		var st := ResourceLoader.load_threaded_get_status(load_path, prog)
		var raw_p: float = float(prog[0]) if not prog.is_empty() else 0.0
		var target_p := clampf(raw_p * 0.86, 0.06, 0.86)
		load_visual_prog = move_toward(load_visual_prog, target_p, delta * 1.4)
		load_bar_fill.anchor_right = load_visual_prog
		load_status.text = "LOADING %s...  %d%%" % [load_title.text, int(round(load_visual_prog * 100.0))]
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			load_visual_prog = 0.90
			load_bar_fill.anchor_right = 0.90
			load_status.text = "INITIALIZING %s...  90%%" % load_title.text
			load_stage = 2
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			load_stage = 0
			load_root.visible = false
			get_tree().change_scene_to_file(load_path)
	elif load_stage == 2:
		var packed := ResourceLoader.load_threaded_get(load_path) as PackedScene
		load_stage = 3
		load_fade_t = 0.0
		if packed != null:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(load_path)
		load_bar_fill.anchor_right = 1.0
		load_status.text = "READY  100%"
	elif load_stage == 3:
		load_fade_t += minf(delta, 0.05)
		if load_fade_t >= 0.22:
			var a := 1.0 - clampf((load_fade_t - 0.22) / 0.28, 0.0, 1.0)
			load_root.modulate.a = a
			if a <= 0.0:
				load_root.visible = false
				load_stage = 0
	if fps_label != null:
		var want: bool = Loadout.show_fps
		if fps_label.visible != want:
			fps_label.visible = want
			fps_accum = 0.0
			fps_frames = 0
			if want:
				fps_label.text = "%d FPS" % int(round(Engine.get_frames_per_second()))
		if want:
			fps_accum += delta
			fps_frames += 1
			if fps_accum >= 0.25:
				fps_label.text = "%d FPS" % maxi(1, roundi(float(fps_frames) / fps_accum))
				fps_accum = 0.0
				fps_frames = 0

func _notification(what: int) -> void:
	if monitor == null or current.is_empty():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		monitor.restore_rate()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and current.hz:
		if not monitor.apply_rate(handle(),current.hz):
			current.hz = 0
			error = "Using the desktop refresh rate."
			changed.emit()

func _exit_tree() -> void:
	if not prefetched_map.is_empty():
		ResourceLoader.load_threaded_get(prefetched_map)
	if monitor != null:
		monitor.restore_rate()
