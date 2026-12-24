extends Button
# Side card: title, a few bars and one summary line. Click to open its page.

const UI = preload("res://Scripts/UI/UI.gd")
const BARS = 14

var title = ""
var values = []
var footer = ""
var title_font = UI.font(14, true)
var small = UI.font(12)

func setup(card_title):
	title = card_title
	rect_min_size = Vector2(216, 150)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	apply_theme()

func apply_theme():
	var style = UI.box(UI.color("CARD_BG"), UI.color("LINE"), 10)
	var hover = UI.box(UI.color("PANEL_LIGHT"), UI.color("ACCENT"), 10)
	add_stylebox_override("normal", style)
	add_stylebox_override("pressed", style)
	add_stylebox_override("hover", hover)
	update()

func set_data(new_values, text):
	values = new_values.duplicate()
	footer = text
	update()

func _centered(font, y, text, text_color = null):
	var x = max(6, (rect_size.x - font.get_string_size(text).x) / 2)
	draw_string(font, Vector2(x, y), text, UI.color("HEADING") if text_color == null else text_color, rect_size.x - 12)

func _draw():
	_centered(title_font, 24, title)
	var top = 1.0
	for v in values:
		top = max(top, float(v))
	var width = (rect_size.x - 32) / BARS
	for i in values.size():
		var height = max(2.0, 78.0 * max(0.0, float(values[i])) / top)
		draw_rect(Rect2(16 + i * width, 118 - height, width - 4, height), UI.color("ACCENT"))
	_centered(small, 138, footer, UI.color("MUTED"))
