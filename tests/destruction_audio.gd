extends SceneTree
const Config = preload("res://sunset/loadout.gd")
var failed := false

func _initialize():
	call_deferred("run")

func check(ok: bool, reason: String):
	if not ok:
		push_error(reason)
		failed = true

func run():
	Config.bot_count = 0
	var game = load("res://sunset/play.tscn").instantiate()
	root.add_child(game)
	for i in 5: await physics_frame
	game.set_physics_process(false)
	var cam = game.cam
	var glass = "glass_window_break_med1"
	game._shatter_window(0)
	var pane = game.destruction_emitters[glass]
	check(pane.global_position.is_equal_approx(game.windows_list[0].center), "Window origin")
	game._shatter_window(1)
	check(game.destruction_emitters[glass] == pane, "Overlapping panes")
	await physics_frame
	game._damage_car(0, 1000)
	var car = game.cars_list[0]
	check(game.destruction_emitters[glass].global_position.is_equal_approx(car.center), "Car window origin")
	game._update_cars(0.8)
	var clips = game.destruction_emitters.duplicate()
	check(clips.size() == 3, "Glass, explosion and debris")
	for source in clips.values():
		source.stop()
		check(source.global_position.is_equal_approx(car.center), "Car origin")
		check(source.max_db <= -10.0, "Near volume cap")
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"RangeTest")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(bus,capture)
	for key in clips:
		var cue: AudioStreamPlayer3D = clips[key]
		var levels := []
		for distance in [0.5, 12.0, 25.0, 80.0]:
			await create_timer(0.12).timeout
			capture.clear_buffer()
			game._play_destruction(key, cam.global_position - cam.global_basis.z * distance, cue.volume_db, cue.max_distance, cue.unit_size)
			var source: AudioStreamPlayer3D = game.destruction_emitters[key]
			source.bus = "RangeTest"
			source.pitch_scale = 1.0
			await create_timer(0.30).timeout
			source.stop()
			source.queue_free()
			var peak := 0.0
			for sample in capture.get_buffer(capture.get_frames_available()):
				peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
			levels.append(snappedf(linear_to_db(maxf(0.000001,peak)),0.1))
		print(key, " peak dB at 0.5, 12, 25, 80 m ",levels)
		check(levels[0] > levels[1] and levels[1] > levels[2] and levels[3] < -100, "Distance attenuation " + key)
	AudioServer.remove_bus(bus)
	game.free()
	quit(1 if failed else 0)
