extends Control
# One research branch as a pannable, zoomable tree. Columns follow prerequisite depth.
# Redraws only on change; a slow timer animates active research.

signal picked(id)

const UI = preload("res://Scripts/UI/UI.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const NODE = Vector2(198, 74)
const GAP = Vector2(46, 18)
const ZOOM_MIN = 0.55
const ZOOM_MAX = 1.5

var company
var cfg
var selected
var branch
var view = {} # shared with the screen, so pan and zoom survive rebuilds
var places = {}
var content_size = Vector2()
var bold = UI.font(13, true)
var small = UI.font(11, true)
var phase = 0
var _pressed_at = null
var _dragging = false

# [fill, accent, label] for a state; also used by the inspector.
static func state_style(state):
	var card = UI.color("CARD_BG")
	var dim = UI.color("BUTTON_DISABLED")
	match state:
		"completed":
			return [card.linear_interpolate(UI.color("GOOD"), 0.16), UI.color("GOOD"), "Unlocked"]
		"active":
			return [card.linear_interpolate(UI.color("WARN"), 0.12), UI.color("WARN"), "In progress"]
		"paused":
			return [card, UI.color("MUTED"), "Paused"]
		"available":
			return [card, UI.color("ACCENT"), "Available"]
		"waiting":
			return [dim, UI.color("MUTED"), "Not yet"]
	return [dim, UI.color("MUTED"), "Locked"]

func setup(c, config, branch_name, pick, shared_view = {}):
	company = c
	cfg = config
	selected = pick
	branch = branch_name
	view = shared_view
	rect_clip_content = true
	rect_min_size = Vector2(420, 496)
	size_flags_horizontal = SIZE_EXPAND_FILL
	_layout()
	var tools = HBoxContainer.new()
	tools.anchor_left = 1.0
	tools.anchor_right = 1.0
	tools.margin_left = -132
	tools.margin_top = 8
	tools.margin_right = -8
	tools.alignment = BoxContainer.ALIGN_END
	add_child(tools)
	for entry in [["-", "zoom_by", [0.85], "Zoom out"], ["+", "zoom_by", [1.18], "Zoom in"], ["Fit", "fit", [], "Show the whole branch"]]:
		var b = UI.button(entry[0], self, entry[1], entry[2])
		b.rect_min_size = Vector2(34, 30)
		b.hint_tooltip = entry[3]
		tools.add_child(b)
	for id in places:
		if company.projects.has(id) and company.projects[id].active:
			var timer = Timer.new()
			timer.wait_time = 0.12
			timer.autostart = true
			timer.connect("timeout", self, "_tick")
			add_child(timer)
			break

func _layout():
	places = {}
	var depth = {}
	var columns = {}
	for id in cfg.tech.order:
		if cfg.tech.techs[id].category == branch:
			var column = _depth(id, depth)
			if not columns.has(column):
				columns[column] = []
			columns[column].append(id)
	var keys = columns.keys()
	keys.sort()
	var rows = {}
	for column in keys:
		# Keep children near their parents so lines cross less.
		var taken = []
		for id in columns[column]:
			var wanted = 0.0
			var parents = 0
			for need in cfg.tech.techs[id].prerequisites:
				if rows.has(need):
					wanted += rows[need]
					parents += 1
			var row = int(round(wanted / parents)) if parents > 0 else 0
			while row in taken:
				row += 1
			taken.append(row)
			rows[id] = row
			places[id] = Rect2(Vector2(column, row) * (NODE + GAP), NODE)
	content_size = Vector2()
	for id in places:
		content_size.x = max(content_size.x, places[id].end.x)
		content_size.y = max(content_size.y, places[id].end.y)

func _depth(id, cache):
	if not cache.has(id):
		var value = 0
		for need in cfg.tech.techs[id].prerequisites:
			if cfg.tech.techs[need].category == branch:
				value = int(max(value, _depth(need, cache) + 1))
		cache[id] = value
	return cache[id]

func _state():
	if not view.has(branch):
		if rect_size.x < 10:
			return {"zoom": 1.0, "offset": Vector2(18, 48)}
		var zoom = clamp(min((rect_size.x - 36) / max(1, content_size.x), (rect_size.y - 66) / max(1, content_size.y)), 0.8, 1.0)
		view[branch] = {"zoom": zoom, "offset": Vector2(18, 48)}
	return view[branch]

func fit():
	view.erase(branch)
	var zoom = clamp(min((rect_size.x - 36) / max(1, content_size.x), (rect_size.y - 66) / max(1, content_size.y)), ZOOM_MIN, 1.0)
	view[branch] = {"zoom": zoom, "offset": Vector2(18, 48)}
	update()

func zoom_by(factor, around = null):
	var s = _state()
	var centre = rect_size / 2 if around == null else around
	var zoom = clamp(s.zoom * factor, ZOOM_MIN, ZOOM_MAX)
	s.offset = centre - (centre - s.offset) * (zoom / s.zoom)
	s.zoom = zoom
	update()

func _tick():
	phase += 1
	update()

# Splits a title over two lines when it is wider than the card.
func _wrap(text, width):
	if bold.get_string_size(text).x <= width:
		return [text]
	var words = text.split(" ")
	var first = words[0]
	var i = 1
	while i < words.size() and bold.get_string_size(first + " " + words[i]).x <= width:
		first += " " + words[i]
		i += 1
	var rest = ""
	while i < words.size():
		rest += ("" if rest == "" else " ") + words[i]
		i += 1
	return [first, rest]

func _draw():
	draw_style_box(UI.rounded(UI.color("PANEL_LIGHT"), 14), Rect2(Vector2(), rect_size))
	var s = _state()
	var dot = UI.alpha(UI.color("MUTED"), 0.28)
	var step = 24.0 * s.zoom
	var x = fposmod(s.offset.x, step)
	while x < rect_size.x:
		var y = fposmod(s.offset.y, step)
		while y < rect_size.y:
			draw_rect(Rect2(x, y, 2, 2), dot)
			y += step
		x += step
	draw_set_transform(s.offset, 0, Vector2(s.zoom, s.zoom))
	for id in places:
		for need in cfg.tech.techs[id].prerequisites:
			if places.has(need):
				_connector(places[need], places[id], need in company.completed)
	for id in places:
		_card(id, places[id])
	draw_set_transform(Vector2(), 0, Vector2(1, 1))

# An elbow line with an arrow head: it points from a prerequisite to what it unlocks.
func _connector(from, to, done):
	var colour = UI.color("ACCENT") if done else UI.color("LINE")
	var a = from.position + Vector2(from.size.x, from.size.y / 2)
	var b = to.position + Vector2(0, to.size.y / 2)
	var mid = b.x - GAP.x / 2
	draw_polyline(PoolVector2Array([a, Vector2(mid, a.y), Vector2(mid, b.y), b - Vector2(7, 0)]), colour, 2.5, true)
	draw_colored_polygon(PoolVector2Array([b, b + Vector2(-9, -5), b + Vector2(-9, 5)]), colour)

func _card(id, r):
	var t = cfg.tech.techs[id]
	var state = Research.status(company, cfg, id)
	var style = state_style(state)
	var locked = state in ["locked", "waiting"]
	if id == selected:
		draw_style_box(UI.rounded(UI.alpha(UI.color("ACCENT"), 0.28), 17), r.grow(5))
	if not locked:
		draw_style_box(UI.rounded(UI.color("SHADOW"), 13), Rect2(r.position + Vector2(0, 4), r.size))
	var width = 2 if state in ["available", "active", "completed"] else 1
	var edge = style[1] if not locked else UI.alpha(UI.color("LINE"), 0.8)
	draw_style_box(UI.rounded(style[0], 12, edge, width), r)
	var ink = UI.color("MUTED") if locked else UI.color("HEADING")
	var lines = _wrap(t.name, NODE.x - 42)
	for i in lines.size():
		draw_string(bold, r.position + Vector2(12, 22 + i * 16), lines[i], ink, NODE.x - 40)
	var icon = r.position + Vector2(NODE.x - 18, 18)
	var foot = r.position + Vector2(12, NODE.y - 12)
	match state:
		"completed":
			draw_circle(icon, 9, style[1])
			draw_polyline(PoolVector2Array([icon + Vector2(-4, 0), icon + Vector2(-1, 3), icon + Vector2(4, -3)]), Color.white, 2.0, true)
			draw_string(small, foot, "Unlocked", style[1])
		"locked":
			_lock(icon, UI.color("MUTED"))
			var note = "Locked"
			for need in t.prerequisites:
				if not places.has(need) and not need in company.completed:
					note = "Needs " + cfg.tech.branches[cfg.tech.techs[need].category]
					break
			draw_string(small, foot, note, UI.color("MUTED"), NODE.x - 20)
		"waiting":
			draw_arc(icon, 7, 0, TAU, 18, UI.color("MUTED"), 1.6, true)
			draw_line(icon, icon + Vector2(0, -4), UI.color("MUTED"), 1.6)
			draw_line(icon, icon + Vector2(3, 1), UI.color("MUTED"), 1.6)
			draw_string(small, foot, "Opens %d" % t.release_year, UI.color("MUTED"))
		"available":
			var price = UI.money(t.research_cost)
			var size = small.get_string_size(price)
			draw_style_box(UI.rounded(UI.alpha(style[1], 0.16), 8), Rect2(foot + Vector2(-4, -13), Vector2(size.x + 12, 19)))
			draw_string(small, foot + Vector2(2, 1), price, style[1])
		"active", "paused":
			var p = company.projects[id]
			var done = clamp(p.progress / t.research_duration, 0.0, 1.0)
			draw_string(small, foot + Vector2(NODE.x - 56, 1), "%d%%" % int(100 * done), style[1])
			var track = Rect2(foot + Vector2(0, -7), Vector2(NODE.x - 66, 8))
			draw_style_box(UI.rounded(UI.color("PANEL_LIGHT"), 4), track)
			if done > 0:
				var fill = Rect2(track.position, Vector2(max(8, track.size.x * done), track.size.y))
				draw_style_box(UI.rounded(style[1], 4), fill)
				if state == "active":
					# A travelling highlight shows that work is going on.
					var shine = fill.position.x + fposmod(phase * 7.0, max(1.0, fill.size.x))
					draw_rect(Rect2(shine - 3, fill.position.y + 1, min(6, fill.end.x - shine + 3), fill.size.y - 2), Color(1, 1, 1, 0.45))
			if state == "active":
				draw_arc(icon, 7, phase * 0.5, phase * 0.5 + 4.4, 16, style[1], 2.2, true)

func _lock(at, colour):
	draw_arc(at + Vector2(0, -2), 4, PI, TAU, 10, colour, 2.0, true)
	draw_rect(Rect2(at + Vector2(-6, -2), Vector2(12, 9)), colour)

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [BUTTON_WHEEL_UP, BUTTON_WHEEL_DOWN]:
			zoom_by(1.12 if event.button_index == BUTTON_WHEEL_UP else 0.89, event.position)
			accept_event()
		elif event.button_index == BUTTON_LEFT:
			if event.pressed:
				_pressed_at = event.position
				_dragging = false
			else:
				if _pressed_at != null and not _dragging:
					_pick(event.position)
				_pressed_at = null
	elif event is InputEventMouseMotion and _pressed_at != null and event.button_mask & BUTTON_MASK_LEFT:
		if _dragging or event.position.distance_to(_pressed_at) > 5:
			_dragging = true
			_state().offset += event.relative
			update()

func _pick(at):
	var s = _state()
	var point = (at - s.offset) / s.zoom
	for id in places:
		if places[id].has_point(point):
			emit_signal("picked", id)
			return
