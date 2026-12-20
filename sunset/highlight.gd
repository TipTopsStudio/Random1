extends CanvasLayer

# GPU-only video ring. Pin the latest personal elimination for timed wins.
const FINAL_TAIL := 2.25
const FINAL_RAMP := 0.4
const SLOW_RATE := 0.5
const BEFORE := 6.35
const AFTER := 0.95
const FPS := 240
const LIMIT := int((BEFORE + AFTER) * FPS) + 5
# A saved clip and a separate rolling history, with rounding slack.
const BUFFER_FRAMES := LIMIT + int(BEFORE * FPS) + 7
const Config = preload("res://sunset/loadout.gd")
var device: RenderingDevice
var capture: SubViewport
var source_rect := TextureRect.new()
var encoder := ShaderMaterial.new()
var decoder := ShaderMaterial.new()
var frame_size := Vector2i.ZERO
var interval := 1.0/FPS
# Bound the rolling and pinned buffers together, including texture alignment.
var byte_budget := 1024 * 1024 * 1024
var frame_bytes := {}
var live_budget_checked := false
var allocated := 0
var image := Texture2DRD.new()
var view := TextureRect.new()
var sound := AudioEffectCapture.new()
var pool: Array[RID] = []
var available: Array[RID] = []
var history: Array[Dictionary] = []
var clip: Array[Dictionary] = []
var pinned := {}
var clock := 0.0
var next_frame := 0.0
var pending := -1.0
var finish := -1.0
var index := 0
var running := false
var previous_time := -1.0
var suspended_3d := false
var manual_elapsed := 0.0
var manual_length := 0.0
var player := AudioStreamPlayer.new()
var caption := Label.new()

func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_input(false)
	add_child(player)
	device = RenderingServer.get_rendering_device()
	if device == null:
		return
	_check_budget()
	capture = SubViewport.new()
	capture.disable_3d = true
	capture.transparent_bg = true
	capture.gui_disable_input = true
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(capture)
	encoder.shader = preload("res://sunset/replay_pack.gdshader")
	decoder.shader = preload("res://sunset/replay_unpack.gdshader")
	source_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	source_rect.texture = get_window().get_texture()
	source_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	source_rect.material = encoder
	capture.add_child(source_rect)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.material = decoder
	_configure(_resolution())
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.hide()
	add_child(view)
	caption.text = "   LAST KILL     /     ESC TO RETURN   "
	caption.position = Vector2(20,18)
	caption.add_theme_color_override("font_color",Color("ffd080"))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("081017e8")
	bg.content_margin_top = 6
	bg.content_margin_bottom = 6
	caption.add_theme_stylebox_override("normal",bg)
	caption.hide()
	add_child(caption)
	sound.buffer_length = 0.5
	AudioServer.add_bus_effect(0,sound)
	RenderingServer.frame_post_draw.connect(_copy_frame)
	running = true

func _check_budget() -> void:
	if not ClassDB.class_exists("SunsetMonitor"): return
	var monitor = ClassDB.instantiate("SunsetMonitor")
	if not monitor.has_method("video_headroom"): return
	var room: int = monitor.video_headroom(RenderingServer.get_video_adapter_name())
	if room <= 0: return
	# Reserve more headroom on smaller GPUs when a kill pins a full clip.
	var packed := _packed_size(Vector2i(Config.MAX_REPLAY_SIZE))
	var full_frame := ceili(packed.x * packed.y * 4.0 / 65536.0) * 65536
	var usable := clampi(room - 4 * 1024 * 1024 * 1024,int(room * 0.5),int(room * 0.7))
	byte_budget = mini(full_frame * BUFFER_FRAMES,usable)

func _resolution() -> Vector2i:
	var win := get_window()
	# Match the game. _configure adjusts capture cadence to the GPU budget.
	var scale := minf(1.0,Config.replay_scale(win))
	return Vector2i((Vector2(win.size) * scale).round()).max(Vector2i(2,2))

func _packed_size(size: Vector2i) -> Vector2i:
	return Vector2i(ceili(size.x/2.0),ceili(size.y/2.0)+ceili(size.y/4.0))

func _release(id: RID) -> void:
	if image.texture_rd_rid == id:
		image.texture_rd_rid = RID()
	allocated -= frame_bytes[id]
	frame_bytes.erase(id)
	pool.erase(id)
	device.free_rid(id)

func _storage_bytes() -> int:
	return ceili(float(capture.size.x*capture.size.y*4)/65536.0)*65536

func _configure(size: Vector2i) -> void:
	# Never mix dimensions in one clip. Preserve the last saved elimination.
	history.clear()
	available.clear()
	for id in pool.duplicate():
		if not pinned.has(id):
			_release(id)
	frame_size = size
	capture.size = _packed_size(size)
	source_rect.size = capture.size
	# Reserve a complete saved kill and an independent rolling history.
	# After resizing, a pinned clip may still use the previous texture format.
	var capacity := floori(float(byte_budget) / _storage_bytes())
	var remaining := floori(float(byte_budget - allocated) / _storage_bytes())
	var rate := minf((capacity - 12.0) / (2.0 * BEFORE + AFTER), (remaining - 6.0) / BEFORE)
	interval = 1.0 / clampf(floorf(rate),1.0,FPS)
	encoder.set_shader_parameter("frame_size",Vector2(size))
	previous_time = -1
	finish = -1
	next_frame = clock
	pending = -1
	if running:
		sound.clear_buffer()

func advance(delta: float, live: bool) -> void:
	if not running:
		return
	if not live:
		previous_time = -1
		sound.clear_buffer()
		for frame in history:
			if not pinned.has(frame.id):
				available.append(frame.id)
		history.clear()
		finish = -1
		return
	# Initial setup precedes loading actors and render targets. Recheck once
	# before committing the rolling history and the saved clip to VRAM.
	if not live_budget_checked:
		live_budget_checked = true
		var initial := byte_budget
		_check_budget()
		byte_budget = mini(initial,byte_budget)
		if byte_budget != initial:
			_configure(frame_size)
	var size := _resolution()
	if size != frame_size:
		_configure(size)
	clock += delta
	# The subviewport reads the previous completed game frame.
	if previous_time >= next_frame - interval * 0.25:
		pending = previous_time
		next_frame = maxf(next_frame + interval, previous_time + 0.00001)
		capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	previous_time = clock

func _copy_frame() -> void:
	if pending < 0 or not running:
		return
	var t := pending
	pending = -1
	while not history.is_empty() and (history[0].time < t-BEFORE or history.size() >= LIMIT):
		var expired: Dictionary = history.pop_front()
		if not pinned.has(expired.id):
			available.append(expired.id)
	var src := RenderingServer.texture_get_rd_texture(capture.get_texture().get_rid())
	if not src.is_valid():
		return
	if available.is_empty():
		if pool.size() >= LIMIT*2 or allocated + _storage_bytes() > byte_budget:
			return
		var fmt := device.texture_get_format(src)
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		var texture := device.texture_create(fmt,RDTextureView.new())
		if not texture.is_valid():
			return
		frame_bytes[texture] = _storage_bytes()
		allocated += frame_bytes[texture]
		pool.append(texture)
		available.append(texture)
	var id: RID = available.pop_back()
	var extent := Vector3(capture.size.x,capture.size.y,1)
	if device.texture_copy(src,id,Vector3.ZERO,Vector3.ZERO,extent,0,0,0,0) != OK:
		available.append(id)
		return
	var count := sound.get_frames_available()
	var samples := sound.get_buffer(count) if count > 0 else PackedVector2Array()
	var frame := {"size":frame_size,"time":t,"id":id,"audio":samples}
	history.append(frame)
	if finish >= 0 and t <= finish and clip.size() < LIMIT:
		clip.append(frame)
		pinned[id] = true

func mark() -> void:
	if not running:
		return
	for frame in history:
		pinned.erase(frame.id)
	for id in pinned:
		if clip.front().size == frame_size:
			available.append(id)
		else:
			_release(id)
	pinned.clear()
	clip = history.duplicate()
	for frame in clip:
		pinned[frame.id] = true
	finish = clock + AFTER

func stop() -> void:
	if not running:
		return
	running = false
	RenderingServer.frame_post_draw.disconnect(_copy_frame)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) == sound:
			AudioServer.remove_bus_effect(0,i)
			break
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED

func preview() -> void:
	if clip.is_empty() or get_tree().paused or not running:
		return
	advance(0,false)
	manual_elapsed = 0
	manual_length = play_clip()
	layer = 11
	caption.show()
	get_tree().paused = true
	set_process(true)
	set_process_input(true)

# Use the same source-time curve for final replay frames and captured audio.
# Short clips keep their first half at full speed.
static func final_rate(cursor: float, duration: float) -> float:
	var tail := minf(FINAL_TAIL, duration * 0.5)
	if tail <= 0.0:
		return 1.0
	var into := cursor - (duration - tail)
	return lerpf(1.0, SLOW_RATE, smoothstep(0.0, minf(FINAL_RAMP, tail), into))

func _process(delta: float) -> void:
	manual_elapsed += delta
	show_time(manual_elapsed)
	if manual_elapsed >= manual_length + 0.25:
		close_preview()

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_SPACE]:
		close_preview()

func _restore_world() -> void:
	if suspended_3d:
		get_window().disable_3d = false
		suspended_3d = false

func close_preview() -> void:
	_restore_world()
	set_process(false)
	set_process_input(false)
	caption.hide()
	view.hide()
	player.stop()
	sound.clear_buffer()
	layer = 9
	manual_length = 0
	get_tree().paused = false

func play_clip() -> float:
	index = 0
	if clip.is_empty():
		return 0.0
	var duration: float = clip.back().time - clip.front().time
	decoder.set_shader_parameter("frame_size",Vector2(clip.front().size))
	decoder.set_shader_parameter("output_size",Vector2(get_window().size))
	# Avoid rendering a full 3D match behind the opaque recording.
	if not get_window().disable_3d:
		get_window().disable_3d = true
		suspended_3d = true
	view.texture = image
	view.show()
	show_time(0.0)
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = AudioServer.get_mix_rate()
	stream.buffer_length = duration + 0.5
	player.pitch_scale = 1.0
	player.volume_db = 0.0
	player.stream = stream
	player.play()
	var output := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if output:
		for frame in clip:
			if not frame.audio.is_empty():
				output.push_buffer(frame.audio)
	return maxf(duration,0.05)

func show_time(seconds: float) -> void:
	if player.playing:
		var duration: float = clip.back().time - clip.front().time
		if manual_length > 0:
			player.pitch_scale = 1.0
		else:
			player.pitch_scale = final_rate(seconds, duration)
			player.volume_db = linear_to_db(maxf(0.001, smoothstep(0.0, 0.22, duration - seconds)))
	if view.visible and get_window().size != Vector2i(decoder.get_shader_parameter("output_size")):
		decoder.set_shader_parameter("output_size",Vector2(get_window().size))
	while index+1 < clip.size() and clip[index+1].time <= clip[0].time + seconds + 0.000001:
		index += 1
	if image.texture_rd_rid != clip[index].id:
		image.texture_rd_rid = clip[index].id

func _exit_tree() -> void:
	_restore_world()
	if manual_length > 0:
		get_tree().paused = false
	stop()
	if device:
		view.texture = null
		image.texture_rd_rid = RID()
		for id in pool:
			device.free_rid(id)
