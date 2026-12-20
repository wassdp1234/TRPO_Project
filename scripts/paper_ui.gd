class_name PaperUI
extends RefCounted

const INK := Color("261c24")
const PAPER := Color("e9d8c8")
const RED := Color("8f3046")
const GOLD := Color("8a7378")

const DISPLAY := preload("res://art/fonts/RuslanDisplay-Regular.ttf")
const BODY := preload("res://art/fonts/body.tres")

static func font() -> Font:
	return preload("res://art/fonts/Kurale-Regular.ttf")

static func title(label: Label) -> void:
	label.add_theme_font_override("font", DISPLAY)
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color("160f16"))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)

static func card(fill: Color, edge: Color = PAPER) -> StyleBoxFlat:
	var style := UIKit.stylebox(fill, INK, 2, 1)
	style.shadow_color = Color(0.06, 0.035, 0.05, 0.8)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.border_color = edge
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

static func button(control: BaseButton, prominent: bool = false) -> void:
	control.add_theme_font_override("font", font())
	control.add_theme_color_override("font_color", PAPER)
	control.add_theme_color_override("font_hover_color", Color.WHITE)
	control.add_theme_stylebox_override("normal", card(RED if prominent else Color("2b2534"), GOLD))
	control.add_theme_stylebox_override("hover", card(Color("693347"), PAPER))
	control.add_theme_stylebox_override("pressed", card(Color("382331"), GOLD))
	control.add_theme_stylebox_override("focus", UIKit.stylebox(Color.TRANSPARENT, PAPER, 2, 2))

static func label(control: Label) -> void:
	control.add_theme_font_override("font", font())

# Shared styling for the campaign screens. Straight paper panels remain readable
# at small window sizes and clear focus borders work with keyboard and gamepad.
static func campaign_panel(fill: Color = Color("252a39"), edge: Color = Color("877e85"), padding: int = 14) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := UIKit.stylebox(fill, edge, 2, 1)
	box.shadow_color = Color(.05,.04,.08,.56)
	box.shadow_size = 6
	box.shadow_offset = Vector2(3,5)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	panel.add_theme_stylebox_override("panel",box)
	return panel

static func campaign_button(text_value: String, point_size: int = 16, prominent := false, height := 42.0) -> Button:
	var btn := UIKit.button(text_value,point_size,PAPER,Vector2(0,height))
	btn.add_theme_font_override("font",font())
	var normal := Color("983c50") if prominent else Color("302938")
	var border := Color("ddbd94") if prominent else Color("957776")
	for state in ["normal","hover","pressed","disabled"]:
		var fill := normal
		match state:
			"hover": fill=normal.lightened(.11)
			"pressed": fill=normal.darkened(.16)
			"disabled": fill=Color("2b2c37")
		var style := UIKit.stylebox(fill,border if state!="disabled" else Color("565664"),2,1)
		style.content_margin_top=7
		style.content_margin_bottom=7
		style.content_margin_left=12
		style.content_margin_right=12
		btn.add_theme_stylebox_override(state,style)
	btn.add_theme_stylebox_override("focus",UIKit.stylebox(Color.TRANSPARENT,Color("f1d59d"),2,2))
	btn.add_theme_color_override("font_color",PAPER)
	btn.add_theme_color_override("font_disabled_color",Color("8c8991"))
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return btn

static func crest(height := 36) -> Control:
	var mark := Control.new()
	mark.custom_minimum_size.y = height
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(_draw_crest.bind(mark))
	return mark

static func _draw_crest(crest: Control) -> void:
	var center := crest.size * 0.5
	var gold := Color("dfbb84")
	for side in [-1, 1]:
		var axis := Vector2(side, 0)
		crest.draw_line(center + axis * 34, center + axis * 184, gold, 1, true)
		var tip := center + axis * 32
		crest.draw_colored_polygon([tip - axis * 6, tip + Vector2.UP * 3, tip + axis * 6, tip + Vector2.DOWN * 3], gold)
	# Полумесяц и капля крови.
	var moon := PackedVector2Array()
	for i in 33:
		moon.append(center + Vector2.from_angle(PI * (0.25 + 1.5 * i / 32.0)) * 17)
	for i in 33:
		moon.append(center + Vector2(9, 0) + Vector2.from_angle(4.46 - 2.64 * i / 32.0) * 12.4)
	crest.draw_colored_polygon(moon, gold)
	crest.draw_colored_polygon([center + Vector2(8, -8), center + Vector2(13, 3), center + Vector2(8, 9), center + Vector2(3, 3)], Color("d95665"))



static func backdrop(parent: Control) -> void:
	var bg := TextureRect.new()
	bg.texture = preload("res://art/menu/chapel.png")
	bg.modulate = Color(.68, .64, .72)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UIKit.set_full_rect(bg)
	parent.add_child(bg)


static func frame(padding := 30) -> PanelContainer:
	var panel := campaign_panel(Color("191521f7"), Color("7e5655"), padding)
	panel.draw.connect(_draw_frame.bind(panel))
	return panel


static func _draw_frame(panel: Control) -> void:
	var bounds := Rect2(Vector2.ZERO, panel.size).grow(-8)
	panel.draw_texture_rect(preload("res://art/paper_fibers.png"), bounds, true, Color(1, .84, .72, .045))
	panel.draw_rect(bounds, Color("987051"), false, 1)
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := bounds.get_center() + bounds.size * Vector2(x, y) * .5
			var across := Vector2(-x, 0)
			var down := Vector2(0, -y)
			panel.draw_colored_polygon([corner, corner + across * 31, corner + down * 31], Color("7a293b"))
			panel.draw_line(corner + across * 32, corner + down * 32, UIKit.ACCENT, 1.5, true)
			var dot := corner + (across + down) * 8
			panel.draw_colored_polygon([dot + across * 5, dot + down * 5, dot - across * 5, dot - down * 5], UIKit.GOLD)


static func caption(text: String, points := 19) -> Label:
	var result := UIKit.label(text, points, UIKit.GOLD)
	label(result)
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return result


static func tab(text: String, width: int) -> Button:
	var btn := campaign_button(text, 18, false, 42)
	btn.custom_minimum_size.x = width
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return btn


static func select_tab(btn: Button, active: bool) -> void:
	var fill := RED if active else Color("211b29")
	var border := UIKit.ACCENT if active else Color("59404a")
	var box := UIKit.stylebox(fill, border, 2, 1)
	box.set_content_margin_all(5)
	box.border_width_bottom = 3 if active else 1
	btn.add_theme_stylebox_override("normal", box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(.1)
	hover.border_color = UIKit.GOLD
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_color_override("font_color", Color("fff0cb") if active else PAPER)


static func menu_button(back: Callable) -> Button:
	var btn := campaign_button("← В меню", 17, false, 40)
	btn.custom_minimum_size.x = 130
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.pressed.connect(back)
	return btn


static func page(parent: Control, heading: String, status: Label, exit: Button) -> VBoxContainer:
	backdrop(parent)
	var panel := frame(26)
	UIKit.set_full_rect(panel)
	panel.offset_left = 54
	panel.offset_right = -54
	panel.offset_top = 24
	panel.offset_bottom = -24
	parent.add_child(panel)
	var column := UIKit.vbox(6)
	panel.add_child(column)
	var top := UIKit.hbox(8)
	column.add_child(top)
	var left := UIKit.hbox(0)
	left.custom_minimum_size.x = 234
	top.add_child(left)
	left.add_child(exit)
	var title_label := UIKit.title(heading, 38, UIKit.GOLD)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_label)
	status.custom_minimum_size.x = 234
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(status)
	column.add_child(crest())
	return column


static func entries() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var bar := scroll.get_v_scroll_bar()
	var track := UIKit.stylebox(Color("17131c"), Color.TRANSPARENT, 1, 0)
	track.set_content_margin_all(5)
	bar.add_theme_stylebox_override("scroll", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := UIKit.stylebox(Color("af7958") if state == "grabber" else UIKit.GOLD, INK, 3)
		thumb.set_content_margin_all(5)
		bar.add_theme_stylebox_override(state, thumb)
	return scroll
