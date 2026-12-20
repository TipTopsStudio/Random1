extends Control
# Cards below the minimap for weapon levels and everything that gets unlocked.

const SIZE := Vector2(316, 62)
const STAY := 3.6
const SLIDE := 0.22
const ROOM := 3
const Badge = preload("res://sunset/rank_badge.gd")
const TINTS := {"rank": Color("ffc361"), "level": Color("9fd0ff"), "item": Color("f4f1e6"), "attachment": Color("ffda89"), "camo": Color("ff9c6b"), "pro": Color("a9f0a0")}

var waiting: Array[Dictionary] = []
var cards: Array[Dictionary] = []
var face := SystemFont.new()
var chime := AudioStreamPlayer.new()
var blocked := Callable() # true while the HUD is out of sight


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	face.font_weight = 520
	chime.volume_db = -9.0
	add_child(chime)


func push(item: Dictionary) -> void:
	# Several levels at once need one card, not one each.
	if item.kind == "level" or item.title == "LEVEL UP":
		for old in waiting:
			if old.kind == item.kind and (old.name == item.name if item.kind == "level" else old.title == item.title):
				old.merge(item, true)
				return
	waiting.append(item)


func _process(delta: float) -> void:
	if (cards.is_empty() and waiting.is_empty()) or (blocked.is_valid() and blocked.call()):
		return
	for card in cards:
		card.age += delta
	cards = cards.filter(func(card): return card.age < STAY)
	if cards.size() < ROOM and not waiting.is_empty() and (cards.is_empty() or cards[-1].age > 0.3):
		var card: Dictionary = waiting.pop_front()
		card.age = 0.0
		card.row = float(cards.size())
		card.picture = load(card.icon) if ResourceLoader.exists(card.icon) else null
		cards.append(card)
		if chime.stream: chime.play()
	for i in cards.size():
		cards[i].row = move_toward(cards[i].row, float(i), delta * 5.0)
	queue_redraw()


func _draw() -> void:
	for card in cards:
		var here: float = smoothstep(0.0, SLIDE, card.age) * (1.0 - smoothstep(STAY - SLIDE, STAY, card.age))
		var at := Vector2(20.0 - (1.0 - here) * 46.0, size.y * 0.34 + card.row * (SIZE.y + 8.0))
		var tint: Color = TINTS[card.kind]
		draw_rect(Rect2(at, SIZE), Color(0.055, 0.06, 0.065, 0.82 * here))
		draw_rect(Rect2(at, Vector2(3, SIZE.y)), Color(tint, here))
		if card.kind == "rank": Badge.paint(self, at + Vector2(46, SIZE.y * 0.5), 23.0, card.rank, here)
		if card.picture:
			var art: Vector2 = card.picture.get_size()
			var fit := art * minf(70.0 / art.x, 46.0 / art.y)
			draw_texture_rect(card.picture, Rect2(at + Vector2(46, SIZE.y * 0.5) - fit * 0.5, fit), false, Color(1, 1, 1, here))
		draw_string(face, at + Vector2(90, 25), card.title, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 98, 13, Color(tint, here))
		var px := 16
		while px > 11 and face.get_string_size(card.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > SIZE.x - 98: px -= 1
		draw_string(face, at + Vector2(90, 46), card.name, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 98, px, Color(1, 1, 1, here))
