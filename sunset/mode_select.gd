extends Control
# The first page of Find Game: pick players or bots at the top, then a mode.

const Config = preload("res://sunset/loadout.gd")
const Sheet = preload("res://sunset/menu_sheet.gd")
const MUTED := Color("e3e4dfcc")
const RULES := {
	"tdm": "Two teams. Every kill counts.",
	"ffa": "Everyone for themselves.",
	"dom": "Capture and hold A, B and C.",
	"gun": "A kill with every gun wins.",
	"sticks": "Crossbows and thrown knives.",
	"chamber": "One bullet. Three lives.",
	"infected": "Survive, or join the infected.",
}
signal chosen(mode: String, with_bots: bool)
signal edit_class
signal back

var layout := Sheet.new("MULTIPLAYER","FIND GAME")
var tabs: Array[Button] = []
var cards: Array[Button] = []
var note := Label.new()
var with_bots := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(layout)
	layout.action("CREATE A CLASS",edit_class.emit)
	layout.action("BACK    [ESC]",back.emit,true)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",4)
	layout.body.add_child(strip)
	for i in 2:
		var tab := Button.new()
		tab.text = ["PLAYERS","WITH BOTS"][i]
		tab.custom_minimum_size = Vector2(176,46)
		tab.pressed.connect(show_tab.bind(i==1))
		tab.draw.connect(_draw_tab.bind(tab,i==1))
		strip.add_child(tab)
		tabs.append(tab)
	note.add_theme_font_size_override("font_size",14)
	note.add_theme_color_override("font_color",MUTED)
	note.custom_minimum_size.y = 34
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layout.body.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",9)
	layout.body.add_child(grid)
	for mode in Config.Party.FIND:
		var card := Button.new()
		card.custom_minimum_size = Vector2(315,100)
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			card.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		card.mouse_entered.connect(card.grab_focus)
		for changed in [card.focus_entered,card.focus_exited]: changed.connect(card.queue_redraw)
		card.draw.connect(_draw_card.bind(card,mode))
		card.pressed.connect(func(): chosen.emit(mode,with_bots))
		grid.add_child(card)
		cards.append(card)
	show_tab(false)

func show_tab(bots: bool) -> void:
	with_bots = bots
	for i in 2:
		Sheet.style(tabs[i],false,bots==(i==1))
		tabs[i].alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs[i].queue_redraw()
	for card in cards: card.queue_redraw()
	note.text = "Bots fill the empty spots after 25 seconds. Anyone who joins replaces a bot." if bots else "Play with other people. The match starts with 6 players."

func focus_first() -> void:
	cards[0].grab_focus()

func _draw_tab(tab: Button, bots: bool) -> void:
	var on := bots==with_bots
	tab.draw_rect(Rect2(0,tab.size.y-(3 if on else 1),tab.size.x,3 if on else 1),Sheet.GOLD if on else Sheet.LINE)

func _draw_card(card: Button, mode: String) -> void:
	var lit := card.has_focus()
	var box := Rect2(Vector2.ZERO,card.size)
	card.draw_rect(box,Color("2a2417b8") if lit else Color("14141485"))
	card.draw_rect(Rect2(0,0,3,box.size.y),Sheet.GOLD if lit else Sheet.LINE)
	if lit: card.draw_rect(box.grow(-0.5),Color(Sheet.GOLD,0.55),false,1.0)
	var face := card.get_theme_font("font")
	var tint := Sheet.GOLD if lit else Sheet.WHITE
	card.draw_string(face,Vector2(20,32),Config.get_mode_display_name(mode),HORIZONTAL_ALIGNMENT_LEFT,-1,19,tint)
	card.draw_string(face,Vector2(20,56),RULES[mode],HORIZONTAL_ALIGNMENT_LEFT,-1,14,MUTED)
	var size_text := "6 V 6"
	if mode in Config.Party.SOLO: size_text = "8 PLAYERS" if with_bots else "UP TO 12 PLAYERS"
	if mode == "infected": size_text = "18 PLAYERS" if with_bots else "UP TO 18 PLAYERS"
	card.draw_string(face,Vector2(20,box.size.y-15),size_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Sheet.GOLD)
	_draw_sign(card,mode,Vector2(box.size.x-48,box.size.y-50),Color(tint,0.95 if lit else 0.6))

# A small sign for each mode, drawn here so it stays sharp at every size.
func _draw_sign(on: Button, mode: String, c: Vector2, tint: Color) -> void:
	match mode:
		"tdm":
			for side in [-1,1]:
				on.draw_circle(c+Vector2(side*12,-11),6,tint,true,-1,true)
				on.draw_arc(c+Vector2(side*12,11),10,PI,TAU,20,tint,4,true)
		"ffa":
			on.draw_arc(c,17,0,TAU,40,tint,2.5,true)
			on.draw_circle(c,3,tint,true,-1,true)
			for way in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]: on.draw_line(c+way*11,c+way*24,tint,2.5,true)
		"dom":
			on.draw_line(c+Vector2(-12,-22),c+Vector2(-12,22),tint,3,true)
			on.draw_colored_polygon(PackedVector2Array([c+Vector2(-9,-21),c+Vector2(19,-12),c+Vector2(-9,-1)]),tint)
		"infected":
			for i in 3:
				var way := Vector2.UP.rotated(i*TAU/3)
				on.draw_arc(c+way*11,10,way.angle()+0.6,way.angle()+TAU-0.6,32,tint,3.5,true)
			on.draw_circle(c,4,tint,true,-1,true)
		"gun":
			for i in 4: on.draw_rect(Rect2(c+Vector2(-22+i*12,14-i*10),Vector2(9,8+i*10)),tint)
		"sticks":
			on.draw_line(c+Vector2(-20,20),c+Vector2(18,-18),tint,3,true)
			on.draw_colored_polygon(PackedVector2Array([c+Vector2(22,-22),c+Vector2(19,-8),c+Vector2(8,-19)]),tint)
			on.draw_line(c+Vector2(-20,8),c+Vector2(-20,20),tint,3,true)
			on.draw_line(c+Vector2(-8,20),c+Vector2(-20,20),tint,3,true)
		"chamber":
			on.draw_arc(c,22,0,TAU,48,tint,2.5,true)
			for i in 6:
				var hole := c+Vector2.UP.rotated(i*TAU/6)*13
				if i==0: on.draw_circle(hole,4.5,tint,true,-1,true)
				else: on.draw_arc(hole,4,0,TAU,16,tint,1.5,true)
