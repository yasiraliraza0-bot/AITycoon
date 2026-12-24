extends Control
# Draws the office floor in one pass. Redraws only when rebuilt.

signal room_clicked(slot)
signal tile_clicked(slot, tile)

const UI = preload("res://Scripts/UI/UI.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const WOOD = Color("#b8895a")
const DARK = Color("#131721")

var company
var cfg
var selected = -1
var small = UI.font(12)
var bold = UI.font(13, true)

func _init():
	rect_min_size = Vector2(720, 340)

func setup(c, config, slot):
	company = c
	cfg = config
	selected = slot
	update()

func _room_rect(slot):
	var size = Vector2((rect_size.x - 24) / 4.0, (rect_size.y - 8) / 2.0)
	return Rect2(Vector2((slot % 4) * (size.x + 8), (slot / 4) * (size.y + 8)), size)

func _tile_rect(slot, tile):
	var r = _room_rect(slot)
	var size = Vector2((r.size.x - 8) / 4.0, (r.size.y - 30) / 2.0)
	return Rect2(r.position + Vector2(4 + (tile % 4) * size.x, 26 + (tile / 4) * size.y), size).grow(-2)

func _draw():
	var people = {}
	var seating = Staff.seating(company, cfg)
	for id in seating:
		people[[seating[id].slot, seating[id].tile]] = Staff.find(company.employees, id)
	for slot in company.rooms.size():
		var r = _room_rect(slot)
		var room = company.rooms[slot]
		if room == null:
			draw_rect(r, UI.color("BG"))
			draw_string(small, r.position + Vector2(10, 20), "Empty space", UI.color("MUTED"))
		else:
			draw_rect(r, _room_color(room.type))
			draw_string(bold, r.position + Vector2(8, 18), "%s  L%d" % [cfg.rooms[room.type].label, room.level], UI.color("TEXT"), r.size.x - 12)
			for tile in room.items.size():
				var t = _tile_rect(slot, tile)
				draw_rect(t, Color(1, 1, 1, 0.06))
				_item(t, room.items[tile])
				if people.has([slot, tile]):
					var at = t.position + Vector2(t.size.x / 2, t.size.y - 12)
					draw_circle(at, 11, UI.color("ACCENT"))
					draw_string(small, at + Vector2(-7, 4), _initials(people[[slot, tile]].name), Color.white)
		draw_rect(r, UI.color("ACCENT") if slot == selected else UI.color("LINE"), false, 2.0 if slot == selected else 1.0)

func _room_color(room_type):
	var base = UI.color("PANEL_LIGHT")
	if GameManager.ui_theme == "light":
		return base.lightened(0.02) if room_type == "workspace" else base
	match room_type:
		"reception":
			return base
		"workspace":
			return base.lightened(0.04)
		"lab":
			return UI.color("ACCENT").darkened(0.62)
		"development":
			return UI.color("ACCENT").darkened(0.72)
		"meeting":
			return UI.color("LINE").darkened(0.05)
		"server":
			return UI.color("BG").lightened(0.08)
		"executive":
			return UI.color("PANEL")
	return base

func _initials(name):
	var parts = name.split(" ", false)
	var text = parts[0].left(1)
	if parts.size() > 1:
		text += parts[parts.size() - 1].left(1)
	return text

func _box(t, x, y, w, h, color):
	draw_rect(Rect2(t.position + Vector2(t.size.x * x, t.size.y * y), Vector2(t.size.x * w, t.size.y * h)), color)

func _item(t, item):
	match item:
		"desk", "workstation":
			_box(t, 0.08, 0.42, 0.84, 0.2, WOOD)
			_box(t, 0.3, 0.12, 0.4, 0.28, UI.color("BG"))
			_box(t, 0.34, 0.15, 0.32, 0.22, Color("#8fd0ff"))
			if item == "workstation":
				_box(t, 0.74, 0.08, 0.16, 0.34, DARK)
				_box(t, 0.79, 0.12, 0.06, 0.05, UI.color("GOOD"))
		"coffee":
			_box(t, 0.3, 0.2, 0.4, 0.6, Color("#c9ced9"))
			_box(t, 0.4, 0.5, 0.2, 0.2, Color("#6b4226"))
		"plant":
			_box(t, 0.38, 0.6, 0.24, 0.25, Color("#b5623c"))
			draw_circle(t.position + t.size * Vector2(0.5, 0.45), min(t.size.x, t.size.y) * 0.25, Color("#4fae6d"))
		"whiteboard":
			_box(t, 0.1, 0.18, 0.8, 0.5, Color.white)
			_box(t, 0.2, 0.3, 0.5, 0.04, UI.color("ACCENT"))
			_box(t, 0.2, 0.45, 0.35, 0.04, UI.color("BAD"))
		"table":
			_box(t, 0.1, 0.3, 0.8, 0.4, WOOD)
			for x in [0.2, 0.45, 0.7]:
				_box(t, x, 0.14, 0.1, 0.12, DARK)
				_box(t, x, 0.74, 0.1, 0.12, DARK)
		"rack":
			_box(t, 0.25, 0.08, 0.5, 0.84, DARK)
			for i in 4:
				_box(t, 0.32, 0.16 + i * 0.19, 0.08, 0.06, UI.color("GOOD"))
				_box(t, 0.45, 0.16 + i * 0.19, 0.23, 0.06, UI.color("LINE"))

func _gui_input(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT):
		return
	for slot in company.rooms.size():
		if not _room_rect(slot).has_point(event.position):
			continue
		var room = company.rooms[slot]
		if room != null and slot == selected:
			for tile in room.items.size():
				if _tile_rect(slot, tile).has_point(event.position):
					emit_signal("tile_clicked", slot, tile)
					return
		emit_signal("room_clicked", slot)
