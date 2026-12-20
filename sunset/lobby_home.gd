extends Control

const Badge = preload("res://sunset/rank_badge.gd")
const Progress = preload("res://sunset/progress.gd")
const GOLD := Color("ffcc70")
const WHITE := Color("f6f7f3")
const MUTED := Color("e2e2dc")
const ROWS := [0, 42, 84, 148, 190, 254, 296]
var labels := ["FIND GAME","CUSTOM GAME","FRIENDS","CREATE A CLASS","BARRACKS","SETTINGS","QUIT"]
var friends_open:=false
var buttons: Array[Button] = []
var selected := 1
var cursor := 1.0
var motion: Tween
var canvas := Control.new()
var face := SystemFont.new()
var sky := TextureRect.new()
var noise := NoiseTexture2D.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sky.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sky.texture = preload("res://sunset/avenue.jpg")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sky.mouse_filter = MOUSE_FILTER_IGNORE
	var clouds := FastNoiseLite.new()
	clouds.frequency = 0.013
	clouds.fractal_octaves = 5
	noise.noise = clouds
	noise.seamless = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://sunset/lobby_sky.gdshader")
	mat.set_shader_parameter("haze",noise)
	sky.material = mat
	add_child(sky)
	add_child(canvas)
	canvas.draw.connect(_paint)
	face.font_names = PackedStringArray(["Bahnschrift","Arial"])
	face.font_weight = 480
	for i in labels.size():
		var button := Button.new()
		button.text = labels[i]
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var empty := StyleBoxEmpty.new()
		empty.content_margin_right = 24
		for state in ["normal","hover","pressed","focus","hover_pressed"]:
			button.add_theme_stylebox_override(state,empty)
		button.add_theme_font_override("font",face)
		button.add_theme_font_size_override("font_size",21)
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_select.bind(i))
		canvas.add_child(button)
		buttons.append(button)
	for i in buttons.size():
		var b := buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[i-1])
		b.focus_neighbor_bottom = b.get_path_to(buttons[(i+1)%buttons.size()])
	resized.connect(_layout)
	_layout()
	_select(selected)

func restore_focus() -> void:
	if is_visible_in_tree():
		buttons[selected].grab_focus()

func _select(idx: int) -> void:
	if selected != idx:
		if motion:
			motion.kill()
		motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_method(_move_highlight,cursor,float(ROWS[idx]),0.11)
	elif motion == null:
		cursor = ROWS[idx]
	selected = idx
	for i in buttons.size():
		for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
			buttons[i].add_theme_color_override(state,GOLD if selected == i else WHITE)
	canvas.queue_redraw()

func _move_highlight(offset: float) -> void:
	cursor = offset
	canvas.queue_redraw()

func _layout() -> void:
	var factor := minf(1.0,minf(size.x/960.0,size.y/570.0))
	if factor <= 0.0:
		return
	canvas.scale = Vector2.ONE*factor
	canvas.size = size/factor
	var w := _rail()
	for i in buttons.size():
		buttons[i].position = Vector2(0,_top()+92+ROWS[i])
		buttons[i].size = Vector2(w,42)
	canvas.queue_redraw()

func _rail() -> float:
	return roundf(clampf(canvas.size.x*0.335,345,canvas.size.x*0.39))

func _top() -> float:
	return roundf(canvas.size.y*0.115)

func _text(s: String, x: float, y: float, px: int, color: Color, right := false, width := 1.0) -> void:
	var len_px := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*width
	canvas.draw_set_transform(Vector2(x-len_px if right else x,y),0,Vector2(width,1))
	canvas.draw_string(face,Vector2(0,1),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("00000066"))
	canvas.draw_string(face,Vector2.ZERO,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	canvas.draw_set_transform(Vector2.ZERO)

func _fade(rect: Rect2, left: Color, right: Color) -> void:
	var a := rect.position
	var b := rect.end
	canvas.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),PackedColorArray([left,right,right,left]))

func _paint() -> void:
	var w := _rail()
	var h := canvas.size.y
	var y := _top()
	var edge := w-24
	var right := canvas.size.x*0.94
	var party := right-clampf(canvas.size.x*0.30,308,460)
	_fade(Rect2(0,0,w,h),Color("18171206"),Color("17171741"))
	var name_px := face.get_string_size("REBORN MODERN WARFARE",HORIZONTAL_ALIGNMENT_LEFT,-1,14).x*1.1
	for i in 3:
		var p := Vector2(edge-name_px-34+8*i,y+1)
		canvas.draw_colored_polygon([p,p+Vector2(5,0),p+Vector2(0,12),p+Vector2(-5,12)],GOLD)
	_text("REBORN MODERN WARFARE",edge,y+12,14,GOLD,true,1.1)
	_text("MULTIPLAYER",edge,y+59,45,WHITE,true,0.92)
	for offset in [81,229,335]:
		_fade(Rect2(0,y+offset,w,1),Color.TRANSPARENT,Color("dae5e576"))
	var row_y: float = y+92+cursor
	_fade(Rect2(0,row_y,w,42),Color("f8b24000"),Color("ffdf9419"))
	if friends_open: return
	var fs := get_node_or_null("/root/FriendsService")
	var members: Array[String] = []
	if fs != null and not fs.party_members.is_empty():
		members = fs.party_members
	else:
		members = [preload("res://sunset/player_profile.gd").display()]
	_text("PARTY" if members.size() > 1 else "LOCAL PARTY",party,y+12,15,WHITE,false,1.1)
	_text("%d PLAYER%s" % [members.size(), "" if members.size() == 1 else "S"],right,y+12,13,MUTED,true)
	for mi in mini(members.size(), 6):
		var ry := y + 26 + mi * 49
		_fade(Rect2(party,ry,right-party,45),Color("1515155a"),Color("15151515"))
		if mi == 0:
			canvas.draw_rect(Rect2(party,ry,right-party,1),Color("e7f2ef61"))
		var center := Vector2(party+25,ry+23)
		var mine: bool = members.size() == 1 or members[mi] == preload("res://sunset/player_profile.gd").display()
		var code: int = Progress.rank() if mine else (fs.party_ranks[mi] if mi < fs.party_ranks.size() else 0)
		if Progress.valid_rank(code):
			Badge.paint(canvas,center,16,code)
		else:
			for n in 2:
				var tip := center+Vector2(0,-9+n*7)
				canvas.draw_polyline([tip+Vector2(-10,6),tip,tip+Vector2(10,6)],GOLD if mi == 0 else MUTED,3,true)
		if mine:
			canvas.draw_rect(Rect2(party,ry+43,right-party,2),Color("f7f6ef26"))
			canvas.draw_rect(Rect2(party,ry+43,(right-party)*Progress.share(Progress.player_toward()),2),GOLD)
		var nickname := members[mi]
		var width := face.get_string_size(nickname,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
		_text(nickname,party+49,ry+30,21,GOLD if mi == 0 else WHITE,false,minf(1.0,(right-party-125)/maxf(width,1)))
		if mi == 0:
			_text("HOST",right-16,ry+27,13,MUTED,true,1.08)
	_text("NUKETOWN",right,h-44,16,WHITE,true,1.17)
	var marker := Vector2(right-124,h-50)
	canvas.draw_arc(marker,7,0,TAU,32,GOLD,1.5,true)
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		canvas.draw_line(marker+dir*4,marker+dir*10,GOLD,1.5,true)
	_text("SELECT",edge,h-44,13,WHITE,true)
	_text("ENTER",edge-61,h-44,13,GOLD,true)
	_text("NAVIGATE",edge-133,h-44,13,WHITE,true)
	for i in 2:
		var tip := Vector2(edge-226+i*15,h-50)
		var dy := 4 if i==0 else -4
		tip.y -= dy*0.5
		canvas.draw_polyline([tip+Vector2(-5,dy),tip,tip+Vector2(5,dy)],GOLD,2,true)
