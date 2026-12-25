extends Control
# One branch drawn as a tree: columns follow prerequisite depth. Draws only when rebuilt.

signal picked(id)

const UI = preload("res://Scripts/UI/UI.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const NODE = Vector2(236, 54)
const GAP = Vector2(22, 10)
var company
var cfg
var selected
var places = {}
var small = UI.font(12)
var bold = UI.font(12, true)

static func state_style(state):
	if GameManager.ui_theme == "light":
		match state:
			"completed":
				return [UI.color("PANEL_LIGHT"), UI.color("GOOD"), "Completed"]
			"active":
				return [UI.color("PANEL_LIGHT"), UI.color("ACCENT"), "Researching"]
			"paused":
				return [UI.color("PANEL_LIGHT"), UI.color("MUTED"), "Paused"]
			"available":
				return [UI.color("PANEL_LIGHT"), UI.color("ACCENT"), "Available"]
			"waiting":
				return [UI.color("PANEL"), UI.color("MUTED"), "Not yet"]
			_:
				return [UI.color("BG"), UI.color("MUTED"), "Locked"]
	match state:
		"completed":
			return [UI.color("GOOD").darkened(0.68), UI.color("GOOD"), "Completed"]
		"active":
			return [UI.color("ACCENT").darkened(0.64), UI.color("ACCENT"), "Researching"]
		"paused":
			return [UI.color("PANEL_LIGHT"), UI.color("MUTED"), "Paused"]
		"available":
			return [UI.color("PANEL_LIGHT").lightened(0.06), UI.color("ACCENT"), "Available"]
		"waiting":
			return [UI.color("PANEL"), UI.color("MUTED"), "Not yet"]
		_:
			return [UI.color("BG"), UI.color("MUTED"), "Locked"]


func setup(c, config, branch, pick):
	company = c
	cfg = config
	selected = pick
	var depth = {}
	var rows = {}
	var size = Vector2()
	for id in cfg.tech.order:
		if cfg.tech.techs[id].category == branch:
			var column = _depth(id, branch, depth)
			var row = rows.get(column, 0)
			rows[column] = row + 1
			places[id] = Rect2(Vector2(column, row) * (NODE + GAP), NODE)
			size.x = max(size.x, places[id].end.x)
			size.y = max(size.y, places[id].end.y)
	rect_min_size = size + Vector2(2, 2)

func _depth(id, branch, cache):
	if not cache.has(id):
		var value = 0
		for need in cfg.tech.techs[id].prerequisites:
			if cfg.tech.techs[need].category == branch:
				value = int(max(value, _depth(need, branch, cache) + 1))
		cache[id] = value
	return cache[id]

func _draw():
	for id in places:
		for need in cfg.tech.techs[id].prerequisites:
			if places.has(need):
				var a = places[need].position + Vector2(NODE.x, NODE.y / 2)
				var b = places[id].position + Vector2(0, NODE.y / 2)
				draw_line(a, b, UI.color("ACCENT") if need in company.completed else UI.color("LINE"), 2.0)
	for id in places:
		var t = cfg.tech.techs[id]
		var r = places[id]
		var state = Research.status(company, cfg, id)
		var style = state_style(state)
		draw_rect(r, style[0])
		draw_rect(r, UI.color("ACCENT") if id == selected else style[1], false, 2.0)
		draw_string(bold, r.position + Vector2(8, 20), t.name, UI.color("TEXT"), NODE.x - 12)
		var note = style[2] + (" until %d" % t.release_year if state == "waiting" else " · %d" % t.release_year)
		if company.projects.has(id):
			note += " · %d%%" % int(100 * company.projects[id].progress / t.research_duration)
		# Prerequisites from other branches have no line, so name the branch.
		for need in t.prerequisites:
			if not places.has(need) and not need in company.completed:
				note += " · + %s" % cfg.tech.branches[cfg.tech.techs[need].category]
				break
		draw_string(small, r.position + Vector2(8, 42), note, style[1], NODE.x - 12)

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
		for id in places:
			if places[id].has_point(event.position):
				emit_signal("picked", id)
				return
