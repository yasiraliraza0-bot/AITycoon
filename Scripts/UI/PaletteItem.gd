extends Button
# One buildable component: colour stripe, name, and price or a lock.

const UI = preload("res://Scripts/UI/UI.gd")

var stripe = "ACCENT"
var price = ""
var locked = false

func setup(text_value, colour_key, price_text, is_locked):
	text = "   " + text_value
	stripe = colour_key
	price = price_text
	locked = is_locked
	align = Button.ALIGN_LEFT
	clip_text = true
	rect_min_size = Vector2(0, 36)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_font_override("font", UI.font(12, true))

func _draw():
	var colour = UI.color(stripe)
	draw_style_box(UI.box(UI.alpha(colour, 0.35 if locked else 1.0), null, 0, 3), Rect2(Vector2(6, 9), Vector2(5, rect_size.y - 21)))
	if locked:
		var c = UI.alpha(UI.color("MUTED"), 0.9)
		var at = Vector2(rect_size.x - 20, rect_size.y / 2 - 1)
		draw_arc(at + Vector2(0, -3), 4, PI, TAU, 10, c, 2.0, true)
		draw_rect(Rect2(at + Vector2(-6, -3), Vector2(12, 9)), c)
	else:
		var f = UI.font(11, true)
		draw_string(f, Vector2(rect_size.x - f.get_string_size(price).x - 10, rect_size.y / 2 + 3), price, UI.color("MUTED"))
