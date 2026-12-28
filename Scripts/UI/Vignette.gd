extends Control
# Soft darkening toward the edges, so the artwork sits in the space instead of in a frame.

const UI = preload("res://Scripts/UI/UI.gd")

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	connect("resized", self, "update")

func _draw():
	var edge = UI.color("BG").darkened(0.35)
	edge.a = 0.28 if GameManager.ui_theme == "light" else 0.55
	var clear = Color(edge.r, edge.g, edge.b, 0.0)
	var w = rect_size.x
	var h = rect_size.y
	var d = min(w, h) * 0.22
	_band([Vector2(0, 0), Vector2(w, 0), Vector2(w - d, d), Vector2(d, d)], edge, clear)
	_band([Vector2(w, h), Vector2(0, h), Vector2(d, h - d), Vector2(w - d, h - d)], edge, clear)
	_band([Vector2(0, h), Vector2(0, 0), Vector2(d, d), Vector2(d, h - d)], edge, clear)
	_band([Vector2(w, 0), Vector2(w, h), Vector2(w - d, h - d), Vector2(w - d, d)], edge, clear)

func _band(points, outer, inner):
	draw_polygon(PoolVector2Array(points), PoolColorArray([outer, outer, inner, inner]))
