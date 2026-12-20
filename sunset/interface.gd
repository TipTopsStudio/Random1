extends RefCounted

static func make_theme() -> Theme:
	var ui := Theme.new()
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Bahnschrift", "Roboto Condensed", "Arial"])
	face.font_weight = 470
	var lettering := FontVariation.new()
	lettering.base_font = face
	lettering.spacing_glyph = 1
	ui.default_font = lettering
	ui.set_color("font_shadow_color","Label",Color("101010a0"))
	ui.set_constant("shadow_offset_x","Label",0)
	ui.set_constant("shadow_offset_y","Label",1)
	for type in ["Button","OptionButton","LineEdit"]:
		ui.set_color("font_outline_color",type,Color("17151142"))
		ui.set_constant("outline_size",type,2)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_width_bottom = 1
	focus.border_color = Color("ffe5a67a")
	ui.set_stylebox("focus","HSlider",focus)
	var dropdown := StyleBoxFlat.new()
	dropdown.bg_color = Color("302e29d6")
	dropdown.set_content_margin_all(9)
	ui.set_stylebox("panel","PopupMenu",dropdown)
	ui.set_stylebox("hover","PopupMenu",preload("res://sunset/menu_sheet.gd").wash(Color("ffe1a22d")))
	ui.set_color("font_color", "Label", Color("f4f5ef"))
	return ui

# Fixed menu groups may need less margin or a smaller footprint at high UI scales.
static func fit_menu(block: Control) -> void:
	var parent := block.get_parent() as Control
	var margin := block.position
	var fit := func():
		var extent := block.size.max(Vector2.ONE)
		var space := parent.size - Vector2(24,24)
		var factor := clampf(minf(space.x/extent.x,space.y/extent.y),0.1,1.0)
		block.scale = Vector2.ONE * factor
		block.position = margin.min((parent.size-extent*factor)*0.5)
	parent.resized.connect(fit)
	block.resized.connect(fit)
	block.visibility_changed.connect(fit)
	fit.call_deferred()
