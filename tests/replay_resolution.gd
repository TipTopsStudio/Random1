extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var test := TextureRect.new()
	test.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	test.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	test.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(test)
	var rec=load("res://sunset/highlight.gd").new()
	root.add_child(rec)
	for size in [Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160),Vector2i(1365,767)]:
		var row=PackedByteArray()
		row.resize(size.x)
		for x in size.x: row[x]=170 if size.x==3840 else (255 if x%2 else 0)
		var data=PackedByteArray()
		for y in size.y:
			data.append_array(row)
			row.reverse()
		test.texture=ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,data))
		root.size=size
		for i in 5: await RenderingServer.frame_post_draw
		print("requested ",size," got ",root.size)
		for i in (400 if size.x==3840 else 22):
			rec.advance(1.0/60.0,true)
			if i==175: rec.mark()
			await RenderingServer.frame_post_draw
		rec.mark()
		var expected: Vector2i = Vector2i(2560,1440) if size.x==3840 else size
		assert(rec.frame_size==expected and is_equal_approx(rec.interval,1.0/240.0))
		var src=root.get_texture().get_image()
		print("source ",src.get_pixel(900,401),src.get_pixel(901,401)," capture ",rec.capture.get_texture().get_image().get_pixel(450,200))
		rec.preview()
		test.hide()
		for j in 6: await RenderingServer.frame_post_draw
		var output=root.get_texture().get_image()
		assert(output.get_size()==size)
		print("reconstructed ",output.get_pixel(900,401),output.get_pixel(901,401)," view ",rec.view.size," input ",test.size)
		var bad=0
		for y in range(size.y-20,size.y):
			for x in range(size.x-40,size.x):
				var sample := 170.0/255.0 if size.x==3840 else float((x+y*(1-size.x%2))%2)
				if absf(output.get_pixel(x,y).r - sample)>0.04: bad+=1
		print("replay ",rec.frame_size," parity errors ",bad," pool MiB ",rec.allocated/1048576.0," fps cap ",1.0/rec.interval," frames ",rec.clip.size())
		assert(bad==0 and rec.allocated<=rec.byte_budget)
		rec.close_preview()
		test.show()
		rec.advance(0.01,false)
		if size.x == 1920:
			root.size = Vector2i(1280,960)
			for i in 5: await RenderingServer.frame_post_draw
			rec.advance(0.02,true)
			rec.preview()
			test.hide()
			for i in 4: await RenderingServer.frame_post_draw
			var scaled = root.get_texture().get_image()
			assert(scaled.get_pixel(400,80).r < 0.01 and scaled.get_pixel(400,900).r < 0.01)
			assert(rec.clip.front().size==size and rec.frame_size==Vector2i(1280,960))
			var max_luma=0.0
			for x in 30: max_luma=maxf(max_luma,scaled.get_pixel(x,500).r)
			assert(max_luma>0.95)
			print("PASS preserved 1080p clip in 4:3 window")
			rec.close_preview()
			test.show()
	root.size=Vector2i(2560,1440)
	root.scaling_3d_scale=0.75
	root.content_scale_factor=1.25
	for i in 6: await RenderingServer.frame_post_draw
	rec.advance(0.02,true)
	print("scaled ",rec.frame_size)
	assert(rec.frame_size==Vector2i(1920,1080))
	print("PASS native replay")
	quit()
