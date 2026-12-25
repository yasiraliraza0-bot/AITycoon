extends Button
# Rounded colour tile with a vector icon, so the toolbar needs no image assets.

const UI = preload("res://Scripts/UI/UI.gd")

var icon_name = ""
var tint = null # null draws a flat button (speed controls)
var badge = false setget _set_badge

func setup(name_of_icon, color, side, tip):
	icon_name = name_of_icon
	tint = color
	rect_min_size = Vector2(side, side)
	hint_tooltip = tip
	focus_mode = Control.FOCUS_NONE # Space stays the pause key.
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_stylebox_override(state, StyleBoxEmpty.new())
	connect("mouse_entered", self, "update")
	connect("mouse_exited", self, "update")
	connect("toggled", self, "_redraw")

func _redraw(_on):
	update()

func _set_badge(on):
	badge = on
	update()

# Icons are described on a 24 x 24 grid.
func _p(x, y):
	var unit = min(rect_size.x, rect_size.y) * (0.62 if tint != null else 0.7) / 24.0
	return rect_size / 2 + Vector2(x - 12, y - 12) * unit

func _line(points, width = 2.2, color = Color.white):
	var list = PoolVector2Array()
	for i in range(0, points.size(), 2):
		list.append(_p(points[i], points[i + 1]))
	draw_polyline(list, color, width * min(rect_size.x, rect_size.y) / 48.0, true)

func _fill(points, color = Color.white):
	var list = PoolVector2Array()
	for i in range(0, points.size(), 2):
		list.append(_p(points[i], points[i + 1]))
	draw_colored_polygon(list, color, PoolVector2Array(), null, null, true)

func _dot(x, y, r, color = Color.white):
	draw_circle(_p(x, y), _p(x + r, y).x - _p(x, y).x, color)

func _ring(x, y, r):
	var points = []
	for i in 25:
		var a = TAU * i / 24.0
		points.append(x + cos(a) * r)
		points.append(y + sin(a) * r)
	_line(points)

func _draw():
	var on = pressed or is_hovered()
	if tint != null:
		var style = UI.box(tint.lightened(0.18) if on else tint, Color.white if pressed else null, 0)
		style.set_corner_radius_all(int(rect_size.x * 0.24))
		style.set_border_width_all(2 if pressed else 0)
		style.shadow_color = Color(0, 0, 0, 0.25)
		style.shadow_size = 3
		draw_style_box(style, Rect2(Vector2(), rect_size))
	elif on:
		draw_rect(Rect2(Vector2(4, rect_size.y - 4), Vector2(rect_size.x - 8, 3)), Color.white)
	match icon_name:
		"build":
			_line([12, 3, 12, 21], 3.6)
			_line([3, 12, 21, 12], 3.6)
		"flask":
			_line([8, 3, 16, 3])
			_line([10, 3, 10, 10, 4, 20, 20, 20, 14, 10, 14, 3])
			_fill([7, 15, 17, 15, 20, 20, 4, 20])
		"news":
			_ring(12, 12, 9)
			_line([12, 6, 12, 12, 16, 14])
		"product":
			_line([12, 2, 21, 7, 21, 17, 12, 22, 3, 17, 3, 7, 12, 2])
			_line([3, 7, 12, 12, 21, 7])
			_line([12, 12, 12, 22])
		"office":
			_line([3, 11, 12, 3, 21, 11])
			_line([6, 10, 6, 21, 18, 21, 18, 10])
			_fill([10, 14, 14, 14, 14, 21, 10, 21])
		"people":
			_dot(12, 7, 4.5)
			_fill([4, 21, 5, 16, 9, 13, 15, 13, 19, 16, 20, 21])
		"finance":
			_line([14, 6, 9, 6, 7, 9, 9, 12, 15, 12, 17, 15, 15, 18, 8, 18])
			_line([12, 2, 12, 22])
		"dashboard":
			for x in [3, 14]:
				for y in [3, 14]:
					_fill([x, y, x + 7, y, x + 7, y + 7, x, y + 7])
		"marketing":
			_fill([3, 9, 8, 9, 19, 3, 19, 18, 8, 13, 3, 13])
			_line([7, 13, 9, 21], 3.0)
		"market":
			_line([2, 4, 6, 4, 9, 16, 19, 16, 22, 7, 7, 7])
			_dot(10, 20, 2)
			_dot(18, 20, 2)
		"servers":
			for y in [3, 10, 17]:
				_line([3, y, 21, y, 21, y + 5, 3, y + 5, 3, y])
				_dot(7, y + 2.5, 1.2)
		"datacenter":
			for x in [3, 10, 17]:
				_line([x, 4, x + 4, 4, x + 4, 20, x, 20, x, 4])
				for y in [8, 12, 16]:
					_dot(x + 2, y, 0.9)
		"production":
			_line([6, 12, 12, 12, 18, 5])
			_line([12, 12, 18, 19])
			for at in [[5, 12], [19, 5], [19, 19]]:
				_dot(at[0], at[1], 3.2)
		"save":
			_line([4, 4, 17, 4, 20, 7, 20, 20, 4, 20, 4, 4])
			_fill([8, 4, 15, 4, 15, 9, 8, 9])
			_fill([7, 13, 17, 13, 17, 20, 7, 20])
		"menu":
			for y in [6, 12, 18]:
				_line([4, y, 20, y], 3.0)
		"close":
			_line([6, 6, 18, 18], 3.0)
			_line([18, 6, 6, 18], 3.0)
		"pause":
			_fill([6, 4, 10, 4, 10, 20, 6, 20])
			_fill([14, 4, 18, 4, 18, 20, 14, 20])
		"play":
			_fill([7, 4, 20, 12, 7, 20])
		"fast":
			_fill([2, 5, 12, 12, 2, 19])
			_fill([12, 5, 22, 12, 12, 19])
		"faster":
			for x in [1, 8, 15]:
				_fill([x, 6, x + 8, 12, x, 18])
	if badge:
		draw_circle(Vector2(rect_size.x - 5, 5), 7, Color("#ff4d5e"))
