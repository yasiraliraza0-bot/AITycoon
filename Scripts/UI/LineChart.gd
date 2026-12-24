extends Control
# Cheap line chart; redraws only when the data changes.

const UI = preload("res://Scripts/UI/UI.gd")

var values = []

func _init():
	rect_min_size = Vector2(300, 170)

func set_values(new_values):
	values = new_values.duplicate()
	update()

func _draw():
	for i in 3:
		var y = 4 + (rect_size.y - 8) * i / 2.0
		draw_line(Vector2(0, y), Vector2(rect_size.x, y), UI.color("LINE"))
	if values.size() < 2:
		return
	var top = max(1, values.max())
	var points = PoolVector2Array()
	for i in values.size():
		points.append(Vector2(rect_size.x * i / float(values.size() - 1),
			rect_size.y - 4 - (rect_size.y - 8) * values[i] / float(top)))
	draw_polyline(points, UI.color("ACCENT"), 2.0, true)
