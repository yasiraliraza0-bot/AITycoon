extends Button
# A labelled group button for the navigation dock, with a pill highlight and alert dot.

const UI = preload("res://Scripts/UI/UI.gd")
const IconButton = preload("res://Scripts/UI/IconButton.gd")

var badge = false setget _set_badge
var icon_view
var caption

func setup(icon_name, text_value, tip):
	rect_min_size = Vector2(72, 62)
	hint_tooltip = tip
	focus_mode = Control.FOCUS_NONE
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.skin(self, "dock")
	icon_view = IconButton.new()
	icon_view.setup(icon_name, null, 30, "")
	icon_view.plain_key = "SUBTLE"
	icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_view)
	icon_view.rect_position = Vector2(21, 6)
	icon_view.rect_size = Vector2(30, 30)
	caption = UI.ink(UI.label(text_value, 11, null, true), "SUBTLE")
	caption.align = Label.ALIGN_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	caption.rect_position = Vector2(0, 38)
	caption.rect_size = Vector2(72, 18)
	connect("toggled", self, "_on_toggled")

func _on_toggled(_on):
	_sync()

func _sync():
	var key = "ACCENT" if pressed else "SUBTLE"
	icon_view.plain_key = key
	UI.ink(caption, key)
	icon_view.update()
	update()

func apply_theme():
	_sync()

func _set_badge(on):
	badge = on
	update()

func _draw():
	if pressed:
		draw_style_box(UI.box(UI.color("ACCENT"), null, 0, 2), Rect2(Vector2(0, 14), Vector2(4, 34)))
	if badge:
		draw_circle(Vector2(rect_size.x - 14, 12), 5, UI.color("WARN"))
