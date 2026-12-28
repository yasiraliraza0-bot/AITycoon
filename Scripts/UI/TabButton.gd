extends Button
# A pill tab in a page header, with an optional alert dot.

const UI = preload("res://Scripts/UI/UI.gd")

var badge = false setget _set_badge

func setup(text_value):
	text = text_value
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	rect_min_size = Vector2(0, 34)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.skin(self, "tab")

func _set_badge(on):
	badge = on
	update()

func _draw():
	if badge:
		draw_circle(Vector2(rect_size.x - 7, 7), 4, UI.color("WARN"))
