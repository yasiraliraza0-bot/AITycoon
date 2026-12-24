extends Control
# Isometric picture of the company's own rooms, desks and staff.
# Redraws only when the game screen asks, never per frame.

signal room_clicked(slot)

const UI = preload("res://Scripts/UI/UI.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")

const COLUMNS = 4
const ROOM_W = 4.0
const ROOM_D = 3.4
const FLOORS = {"reception": Color("#cbb89c"), "workspace": Color("#b9a78d"), "lab": Color("#c6c3dc"),
	"development": Color("#a9bfb6"), "meeting": Color("#c2a586"), "server": Color("#8d96ab"), "executive": Color("#b89aa6")}
const WALL = Color("#ece8f2")
const WOOD = Color("#c49563")
const DARK = Color("#2b2d42")
const GLASS = Color("#3a3566")
const SHIRTS = [Color("#e8604c"), Color("#4c8be8"), Color("#57b894"), Color("#e8b04c"), Color("#9a6ce0"), Color("#d96aa8")]

var company
var cfg
var unit = 30.0
var origin = Vector2()
var font = UI.font(13, true)
var hovered = -1 # only this room shows its name, to keep the picture clear

func _ready():
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	connect("mouse_exited", self, "_hover", [-1])

func _hover(slot):
	if slot != hovered:
		hovered = slot
		update()

func setup(c, config):
	company = c
	cfg = config
	update()

func _notification(what):
	if what == NOTIFICATION_RESIZED:
		update()

func _rows():
	return int(ceil(company.rooms.size() / float(COLUMNS)))

func _fit():
	var w = COLUMNS * ROOM_W
	var d = _rows() * ROOM_D
	unit = max(1.0, min(rect_size.x / (w + d + 1.0), rect_size.y / ((w + d) / 2.0 + 3.6)))
	origin = Vector2((rect_size.x - (w - d) * unit) / 2.0,
		(rect_size.y - ((w + d) / 2.0 + 2.6) * unit) / 2.0 + 2.6 * unit)

func project(x, y, z = 0.0):
	return origin + Vector2((x - y) * unit, (x + y) * unit * 0.5 - z * unit)

# Floor point under a screen position, as a room slot, or -1.
func slot_at(position):
	_fit()
	var d = (position - origin) / unit
	var x = (2.0 * d.y + d.x) / 2.0
	var y = (2.0 * d.y - d.x) / 2.0
	if x < 0 or y < 0 or x >= COLUMNS * ROOM_W:
		return -1
	var slot = int(x / ROOM_W) + COLUMNS * int(y / ROOM_D)
	return slot if slot < company.rooms.size() else -1

func _quad(a, b, c, d, color):
	draw_colored_polygon(PoolVector2Array([a, b, c, d]), color)

func _floor(x, y, w, d, color, z = 0.0):
	_quad(project(x, y, z), project(x + w, y, z), project(x + w, y + d, z), project(x, y + d, z), color)

# A solid block: the top and the two faces the camera can see.
func _block(x, y, w, d, h, color, z = 0.0):
	_quad(project(x, y + d, z), project(x + w, y + d, z), project(x + w, y + d, z + h), project(x, y + d, z + h), color.darkened(0.14))
	_quad(project(x + w, y, z), project(x + w, y + d, z), project(x + w, y + d, z + h), project(x + w, y, z + h), color.darkened(0.3))
	_floor(x, y, w, d, color, z + h)

func _draw():
	if company == null:
		return
	_fit()
	var w = COLUMNS * ROOM_W
	var d = _rows() * ROOM_D
	_block(-0.25, -0.25, w + 0.25, d + 0.25, 0.35, Color("#9d95ab"), -0.36)
	_floor(0, 0, w, d, Color("#a39d97"))
	_windows(w)
	_block(-0.25, 0, 0.25, d, 1.5, WALL)
	var people = {}
	var seating = Staff.seating(company, cfg)
	for id in seating:
		people[[seating[id].slot, seating[id].tile]] = Staff.find(company.employees, id)
	for slot in company.rooms.size():
		_room(slot, company.rooms[slot], people)
	if hovered >= 0 and hovered < company.rooms.size():
		_name_tag(hovered, company.rooms[hovered])

# The tall glazed wall along the back.
func _windows(w):
	_block(0, -0.25, w, 0.25, 2.5, Color("#4b4478"))
	for i in int(w * 2):
		var x = i * 0.5 + 0.05
		for z in [0.15, 0.95, 1.75]:
			_quad(project(x, 0, z), project(x + 0.4, 0, z), project(x + 0.4, 0, z + 0.68), project(x, 0, z + 0.68), GLASS)

func _room(slot, room, people):
	var x = (slot % COLUMNS) * ROOM_W
	var y = (slot / COLUMNS) * ROOM_D
	if room == null:
		_floor(x + 0.15, y + 0.15, ROOM_W - 0.3, ROOM_D - 0.3, Color(0, 0, 0, 0.08))
		var at = project(x + ROOM_W / 2, y + ROOM_D / 2)
		if Tiers.rooms_built(company) < int(Tiers.current(company, cfg).rooms):
			draw_line(at - Vector2(10, 0), at + Vector2(10, 0), Color(1, 1, 1, 0.7), 3.0)
			draw_line(at - Vector2(0, 10), at + Vector2(0, 10), Color(1, 1, 1, 0.7), 3.0)
		return
	_floor(x + 0.04, y + 0.04, ROOM_W - 0.08, ROOM_D - 0.08, FLOORS[room.type])
	if slot >= COLUMNS:
		_block(x, y, ROOM_W * 0.72, 0.1, 0.85, WALL)
	if slot % COLUMNS > 0:
		_block(x, y, 0.1, ROOM_D * 0.72, 0.85, WALL)
	# Tiles are drawn back row first so nearer furniture overlaps farther.
	for tile in room.items.size():
		var tx = x + 0.3 + (tile % 4) * 0.9
		var ty = y + 0.45 + (tile / 4) * 1.5
		_item(tx, ty, room.items[tile], people.get([slot, tile]))

func _item(x, y, item, person):
	match item:
		"desk", "workstation":
			for leg in [0.02, 0.62]:
				_block(x + leg, y + 0.05, 0.08, 0.4, 0.42, DARK)
			_block(x, y, 0.72, 0.5, 0.07, WOOD, 0.42)
			_block(x + 0.2, y + 0.08, 0.34, 0.06, 0.28, DARK, 0.53)
			_block(x + 0.22, y + 0.14, 0.3, 0.01, 0.22, Color("#8fd0ff"), 0.56)
			if item == "workstation":
				_block(x + 0.6, y + 0.05, 0.11, 0.24, 0.4, DARK, 0.49)
		"coffee":
			_block(x + 0.15, y + 0.1, 0.4, 0.35, 0.75, Color("#d5d9e3"))
			_block(x + 0.26, y + 0.45, 0.18, 0.02, 0.2, Color("#6b4226"), 0.3)
		"plant":
			_block(x + 0.22, y + 0.18, 0.26, 0.26, 0.28, Color("#b5623c"))
			for leaf in [[0, 0.55, 0.22], [-0.14, 0.45, 0.16], [0.15, 0.5, 0.17], [0.02, 0.76, 0.16]]:
				draw_circle(project(x + 0.35 + leaf[0], y + 0.31, leaf[1]), leaf[2] * unit, Color("#3f9d5f"))
		"whiteboard":
			_block(x + 0.05, y + 0.1, 0.75, 0.08, 0.55, Color.white, 0.35)
			_block(x + 0.15, y + 0.19, 0.5, 0.01, 0.05, UI.ACCENT, 0.7)
			_block(x + 0.15, y + 0.19, 0.35, 0.01, 0.05, UI.BAD, 0.55)
		"table":
			_block(x + 0.1, y + 0.1, 0.65, 0.8, 0.4, WOOD)
		"rack":
			_block(x + 0.12, y + 0.05, 0.45, 0.55, 1.15, DARK)
			for i in 4:
				_block(x + 0.18, y + 0.61, 0.3, 0.01, 0.06, UI.GOOD, 0.2 + i * 0.23)
	if person != null:
		var shirt = SHIRTS[person.id % SHIRTS.size()]
		_block(x + 0.22, y + 0.66, 0.28, 0.22, 0.45, shirt, 0.18)
		draw_circle(project(x + 0.36, y + 0.77, 0.79), 0.15 * unit, Color("#e0ac86"))

func _name_tag(slot, room):
	if room == null:
		return
	var text = "%s  L%d" % [cfg.rooms[room.type].label, room.level]
	var size = font.get_string_size(text)
	var at = project((slot % COLUMNS) * ROOM_W + ROOM_W / 2, (slot / COLUMNS) * ROOM_D + ROOM_D - 0.25)
	at.x -= size.x / 2
	draw_rect(Rect2(at + Vector2(-6, -13), Vector2(size.x + 12, 19)), Color(0.17, 0.12, 0.35, 0.82))
	draw_string(font, at + Vector2(0, 1), text, Color.white)

func _gui_input(event):
	if event is InputEventMouseMotion:
		_hover(slot_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
		var slot = slot_at(event.position)
		if slot >= 0:
			emit_signal("room_clicked", slot)
