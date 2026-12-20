extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var patch := ColorRect.new()
	patch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(patch)
	var rec := preload("res://sunset/highlight.gd").new()
	root.add_child(rec)
	var budget := rec.byte_budget
	rec.byte_budget = 1024 * 1024 * 1024
	rec._configure(rec._resolution())
	assert(rec._storage_bytes() * rec.BUFFER_FRAMES <= rec.byte_budget)
	rec.byte_budget = budget
	for i in 3400:
		patch.color = Color.WHITE if i%2 else Color.BLACK
		rec.advance(1.0/240.0,true)
		if i == 1550 or i == 3220:
			rec.mark()
		await RenderingServer.frame_post_draw
		if i == 3219 or i == 3399:
			print("size ",rec.frame_size," frames ",rec.clip.size()," span ",rec.clip.back().time-rec.clip.front().time," allocated MiB ",rec.allocated/1048576.0)
			assert(absi(rec.clip.size() - 1656) <= 3)
			assert(rec.allocated <= rec.byte_budget and rec.pinned.size() == rec.clip.size())
	rec.preview()
	rec.set_process(false)
	patch.hide()
	var previous := -1.0
	var start := Time.get_ticks_usec()
	for i in rec.clip.size():
		rec.show_time(i/240.0)
		assert(rec.index == i)
		await RenderingServer.frame_post_draw
		if i < 8:
			var gray := root.get_texture().get_image().get_pixel(200,200).r
			assert(absf(gray-previous)>0.9)
			previous = gray
	print("PASS replay 240, playback throughput ",rec.clip.size()*1000000.0/(Time.get_ticks_usec()-start))
	rec.close_preview()
	quit()
