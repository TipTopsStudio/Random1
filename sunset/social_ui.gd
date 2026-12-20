extends RefCounted
const Sheet = preload("res://sunset/menu_sheet.gd")
const Config = preload("res://sunset/loadout.gd")
const GOLD := Sheet.GOLD

static func glass(strong := false, pad := 14) -> StyleBoxTexture:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("191917ea" if strong else "211f1ebc"),Color("252420cb" if strong else "29272378")])
	var tex := GradientTexture1D.new()
	tex.gradient = gradient
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.set_content_margin_all(pad)
	return box

static func text(parent: Control, value: String, px := 15, color := Sheet.WHITE) -> Label:
	var line := Label.new()
	line.text = value
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size",px)
	line.add_theme_color_override("font_color",color)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

static func action(parent: Control, label: String, callback: Callable, active := false) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 34
	Sheet.style(b,false,active)
	b.add_theme_font_size_override("font_size",14)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func line(parent: Control):
	var strip := ColorRect.new()
	strip.color = Color("f0ead84a")
	strip.custom_minimum_size.y = 1
	parent.add_child(strip)

static func friends(parent: Control, close: Callable, compact: bool) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	parent.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	var title := text(heading,"FRIENDS",20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action(heading,"BACK",close)
	line(stack)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(sc)
	var list := VBoxContainer.new()
	sc.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text(stack,"CUSTOM GAME" if compact else "MULTIPLAYER    /    PARTY INVITES",12,GOLD)
	return list

static func populate(list: VBoxContainer, custom: bool):
	var fs = list.get_node_or_null("/root/FriendsService")
	if not fs: return
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var online := []
	var offline := []
	for f in fs.friends:
		(online if fs.is_online(f.name,f.id) else offline).append(f)
	if fs.friends.is_empty():
		text(list,"NO FRIENDS YET",15,GOLD)
		var hint := text(list,"Right-click a player in Find Game and select Add Friend.",14)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for group in [online,offline]:
		if not group: continue
		var live: bool = group == online
		var title := text(list,("ONLINE" if live else "OFFLINE")+"    /    "+str(group.size()),13,GOLD if live else Sheet.DIM)
		title.custom_minimum_size.y = 34
		for f in group:
			var nick := str(f.name)
			var id := str(f.id)
			var row := HBoxContainer.new()
			list.add_child(row)
			row.add_theme_constant_override("separation",0)
			var member := text(row,nick,15,Sheet.WHITE if live else Color("dfdfdaba"))
			member.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			member.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var invite := action(row,"INVITE",func():
				if custom: fs.send_invite(nick,Config.game_mode,Config.selected_map_idx,id)
				else: fs.send_party_invite(nick,id),true)
			invite.disabled = not live
			var manage := action(row,"...",func(): fs.player_menu(nick,id,list.get_global_mouse_position(),custom))
			manage.tooltip_text = "Player options"
			row.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
					fs.player_menu(nick,id,list.get_global_mouse_position(),custom))
