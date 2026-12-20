extends Control
# The rank emblem: a shield in the colour of the prestige with the level on it and a star per prestige.
# Draw it with paint() on any canvas item, or add this node as the XP bar along the bottom of a match.

const Progress = preload("res://sunset/progress.gd")
const TINTS := ["c9d1d6", "d99a5b", "8fd0f2", "f3cd5e", "77d98a", "e2685e", "b58cf0", "f29a3c", "5fe0d0", "f07ab5", "ffe9a8"]
const GOLD := Color("ffc361")

static var face: Font

var shown := ""
var match_xp := Callable() # what this match has earned


static func font() -> Font:
	if face == null:
		var made := SystemFont.new()
		made.font_names = PackedStringArray(["Bahnschrift", "Arial"])
		made.font_weight = 620
		face = made
	return face


# code is prestige * 100 + level, the way it travels between players. 0 is nobody's rank.
static func paint(on: CanvasItem, at: Vector2, r: float, code: int, alpha := 1.0) -> void:
	if not Progress.valid_rank(code):
		return
	var prestige := code / 100
	var tint := Color(TINTS[prestige])
	var shape := PackedVector2Array([Vector2(-0.8, -0.82), Vector2(0, -1), Vector2(0.8, -0.82), Vector2(0.8, 0.3), Vector2(0, 1), Vector2(-0.8, 0.3)])
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var shades := PackedColorArray()
	for p in shape:
		outer.append(at + p * r)
		inner.append(at + p * r * 0.84)
		shades.append(Color(tint.darkened(0.62 + 0.2 * p.y), alpha))
	on.draw_colored_polygon(outer, Color(tint, alpha))
	on.draw_polygon(inner, shades)
	var text := str(code % 100)
	var px := maxi(8, roundi(r * 0.92))
	var wide := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	on.draw_string(font(), at + Vector2(-wide * 0.5, px * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, alpha))
	# Five stars in a row, the next five in a second one. Small badges show the number instead.
	if r < 24.0:
		return
	for i in prestige:
		var row := i / 5
		var many := mini(prestige - row * 5, 5)
		var middle := at + Vector2((i % 5 - (many - 1) * 0.5) * r * 0.24, r * (1.2 + row * 0.26))
		var star := PackedVector2Array()
		for k in 10:
			star.append(middle + Vector2.UP.rotated(TAU * k / 10.0) * r * (0.12 if k % 2 == 0 else 0.052))
		on.draw_colored_polygon(star, Color(tint, alpha))


static func label(code: int) -> String:
	if not Progress.valid_rank(code):
		return ""
	return ("PRESTIGE %d    •    " % (code / 100) if code >= 100 else "") + "LEVEL %d" % (code % 100)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var now := "%d %s" % [Progress.lifetime_xp(), size]
	if is_visible_in_tree() and now != shown:
		shown = now
		queue_redraw()


func _draw() -> void:
	var way := Progress.player_toward()
	var full := Rect2(0, size.y - 4, size.x, 4)
	draw_rect(full, Color(0, 0, 0, 0.45))
	draw_rect(Rect2(full.position, Vector2(size.x * Progress.share(way), 4)), Color(GOLD, 0.9))
	for i in range(1, 10):
		draw_rect(Rect2(size.x * i * 0.1 - 1, size.y - 4, 2, 4), Color(0, 0, 0, 0.6))
