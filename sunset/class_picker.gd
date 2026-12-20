extends Control

signal chosen(index: int)
signal previewed(index: int)
signal dismissed
const Config = preload("res://sunset/loadout.gd")
const GOLD := Color("ffcb70")
const WHITE := Color("f6f7f3")
const DIM := Color("e4e1da")
const LINE := Color("dae6e53e")
var sheet := Control.new()
var buttons: Array[Button] = []
var back := Button.new()
var face := SystemFont.new()
var selected := 0
var cursor := 0.0
var motion: Tween
var current := 0
var seconds := 15
var before_match := true
var queued := false
var icons: Array[Texture2D] = []
var stars: Array[Texture2D] = [] # Pro versions of the three perks
var details: Array[Dictionary] = []
var pictures: Array[Texture2D] = []
var rail := 0.0
var top := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://sunset/class_blur.gdshader")
	veil.material = glass
	add_child(veil)
	add_child(sheet)
	sheet.draw.connect(_paint)
	face.font_names = PackedStringArray(["Bahnschrift","Arial"])
	face.font_weight = 480
	for i in Config.class_count():
		var b := Button.new()
		b.text = Config.custom_classes[i].name
		_style(b,19)
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(_preview.bind(i))
		b.pressed.connect(chosen.emit.bind(i))
		buttons.append(b)
		sheet.add_child(b)
	for i in buttons.size():
		var b := buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[i-1])
		b.focus_neighbor_bottom = b.get_path_to(buttons[(i+1)%buttons.size()])
	_style(back,14)
	back.focus_mode = FOCUS_NONE
	back.pressed.connect(dismissed.emit)
	sheet.add_child(back)
	resized.connect(_layout)
	_layout()

func _style(button: Button, px: int) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_right = 24
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		button.add_theme_stylebox_override(state,empty)
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_font_override("font",face)
	button.add_theme_font_size_override("font_size",px)
	button.add_theme_color_override("font_color",WHITE)
	for state in ["font_focus_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(state,GOLD)

func open(prematch: bool, pending := -1) -> void:
	before_match = prematch
	queued = pending >= 0
	current = pending if queued else Config.active_class_idx
	seconds = 15
	back.text = "ESC    USE CURRENT" if before_match else "ESC    BACK"
	show()
	_layout()
	if motion:
		motion.kill()
	cursor = current
	buttons[current].grab_focus()
	_preview(current)

func countdown(value: int) -> void:
	seconds = value
	if visible and before_match:
		sheet.queue_redraw()

func _move_highlight(offset: float) -> void:
	cursor = offset
	sheet.queue_redraw()

func _preview(index: int) -> void:
	if motion:
		motion.kill()
	if cursor != index:
		motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_method(_move_highlight,cursor,float(index),0.10)
	selected = index
	previewed.emit(index)
	var cc := Config.open_class(index)
	pictures.clear()
	icons.clear()
	details.assign([Config.get_lethal_def(cc.lethal),Config.get_tactical_def(cc.tactical)])
	stars.clear()
	for i in 3:
		details.append(Config.get_perk_def(str(cc.get("perk%d" % (i+1),""))))
		var star := Config.get_pro_icon_path(str(details[-1].key))
		stars.append(load(star) if ResourceLoader.exists(star) and Config.Progress.has_pro(str(details[-1].key)) else null)
	for i in details.size():
		var key := str(details[i].key)
		var path := Config.get_equip_icon_path(key) if i<2 else Config.get_perk_icon_path(key)
		icons.append(load(path) if not path.is_empty() and ResourceLoader.exists(path) else null)
	for slot in ["primary","secondary"]:
		var item := Config.get_weapon_def(cc[slot])
		pictures.append(load("res://sunset/portraits/%s.png" % item.key))
	sheet.queue_redraw()

func _layout() -> void:
	var factor := minf(1.0,minf(size.x/970.0,size.y/590.0))
	if factor <= 0:
		return
	sheet.scale = Vector2.ONE*factor
	sheet.size = size/factor
	rail = roundf(maxf(332,sheet.size.x*0.325))
	top = roundf((sheet.size.y-514)*0.5)
	for i in buttons.size():
		buttons[i].position = Vector2(0,top+98+i*37)
		buttons[i].size = Vector2(rail,37)
	back.position = Vector2(rail-175,top+486)
	back.size = Vector2(175,40)
	sheet.queue_redraw()

func _text(s: String, x: float, y: float, px: int, color: Color, right := false) -> void:
	var w := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	sheet.draw_string(face,Vector2(x-w if right else x,y+1),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("00000090"))
	sheet.draw_string(face,Vector2(x-w if right else x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _fade(rect: Rect2, left: Color, right: Color) -> void:
	var a := rect.position
	var b := rect.end
	sheet.draw_polygon([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)],[left,right,right,left])

func _paint() -> void:
	if pictures.size() != 2:
		return
	var edge := rail-24
	_fade(Rect2(0,0,rail,sheet.size.y),Color("1817120d"),Color("17171748"))
	var status := "MATCH STARTS IN    %02d" % seconds if before_match else "EQUIP ON NEXT RESPAWN"
	_text(status,edge,top+15,15,GOLD,true)
	_text("CHOOSE CLASS" if before_match else "CHANGE CLASS",edge,top+61,37,WHITE,true)
	for offset in [82,483]:
		_fade(Rect2(0,top+offset,rail,1),Color.TRANSPARENT,Color("dae6e577"))
	var y := top+98+cursor*37
	_fade(Rect2(0,y,rail,37),Color("e8a33300"),Color("ffda831c"))
	var check_y := top+116+current*37
	sheet.draw_polyline([Vector2(edge-274,check_y),Vector2(edge-269,check_y+5),Vector2(edge-259,check_y-6)],GOLD,2.5,true)
	_text("QUEUED" if queued else "ACTIVE",edge-251,check_y+5,12,GOLD)
	_text("ENTER",edge-274,top+511,14,GOLD)
	_text("SELECT",edge-220,top+511,14,WHITE)

	var cc := Config.open_class(selected)
	var w := clampf(sheet.size.x*0.42,435,520)
	var x := roundf(sheet.size.x*0.938-w)
	y = top
	_fade(Rect2(x,y,w,40),Color("ffffff33"),Color("c6d9e505"))
	_text(cc.name,x+16,y+28,23,WHITE)
	_text("%02d  /  %02d" % [selected+1,buttons.size()],x+w-16,y+26,15,GOLD,true)
	y += 40
	for i in 2:
		var slot := "primary" if i==0 else "secondary"
		_fade(Rect2(x,y,w,31),Color("10101050"),Color.TRANSPARENT)
		_text(str(cc[slot]).to_upper(),x+16,y+22,19,WHITE)
		var paint := Config.open_camo(cc[slot],cc[slot+"_camo"])
		var finish := Config.camo_icon(Config.get_camo_def(paint))
		if finish:
			sheet.draw_texture_rect(finish,Rect2(x+w-36,y+5,21,21),false)
		_text(paint.to_upper(),x+w-(44 if finish else 16),y+21,13,DIM,true)
		var gun: String = Config.get_weapon_def(cc[slot]).key
		var extras := Config.clean_attachments(slot,cc[slot],cc.get(slot+"_attachments",[])).map(func(id): return Config.Attachments.label(gun,id).to_upper())
		if not extras.is_empty():
			_text("   +   ".join(extras),x+16,y+118,12,GOLD)
		var pic := pictures[i]
		if pic:
			var extent := pic.get_size()
			var fit := extent*minf((w-50)/extent.x,(88.0 if extras.is_empty() else 66.0)/extent.y)
			var bounds := Rect2(Vector2(x+w/2,y+(77 if extras.is_empty() else 69))-fit/2,fit)
			sheet.draw_texture_rect(pic,Rect2(bounds.position+Vector2(2,4),fit),false,Color("00000083"))
			sheet.draw_texture_rect(pic,bounds,false)
		y += 124
	_fade(Rect2(x,y,w,62),Color("17171755"),Color.TRANSPARENT)
	sheet.draw_rect(Rect2(x+w/2,y+10,1,42),LINE)
	for i in 5:
		var item := details[i]
		var start := x+14+(w/2 if i==1 else 0.0)
		if i==2: y+=62
		if i>=2: _fade(Rect2(x,y,w,1),LINE,Color.TRANSPARENT)
		if icons[i]:
			var extent := icons[i].get_size()
			var fit := extent*(43.0/maxf(extent.x,extent.y))
			sheet.draw_texture_rect(icons[i],Rect2(Vector2(start+22,y+(31 if i<2 else 27))-fit/2,fit),false)
		if i<2:
			_text(item.cat,start+55,y+24,13,GOLD)
			_text("%s  x%d" % [item.name,item.count],start+55,y+46,16,WHITE)
		else:
			_text(item.name,start+55,y+23,18,WHITE)
			_text(item.brief,start+55,y+43,14,DIM)
			if stars[i-2]: sheet.draw_texture_rect(stars[i-2],Rect2(x+w-48,y+10,34,34),false)
			y+=54
