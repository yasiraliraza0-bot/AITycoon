extends Reference

const UI = preload("res://Scripts/UI/UI.gd")
const TechTree = preload("res://Scripts/UI/TechTree.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const EFFECT_TEXT = {"consulting": "Consulting income +%d%%", "research_speed": "Research speed +%d%%",
	"compute_efficiency": "Compute needed -%d%%", "cloud_discount": "Cloud price -%d%%",
	"ops_saving": "Operations and upkeep -%d%%", "language_quality": "Language product quality +%d%% at release"}

static func summary(root, game):
	var c = game.company
	var v = UI.card(root, "Research: %d completed, compute %d of %d in use" % [c.completed.size(), int(Research.usage(c, game.sim.office)), int(Research.capacity(c, game.sim.office, true, game.sim))])
	if c.projects.empty():
		v.add_child(UI.note("No projects. Open Research to start one."))
	for id in c.projects:
		var t = game.sim.office.tech.techs[id]
		UI.line(v, Research.project_name(c, game.sim.office, id), "%d%% %s" % [int(100 * c.projects[id].progress / t.research_duration), "" if c.projects[id].active else "(paused)"])

static func build(root, game):
	UI.tabs(root, game, "research_tab", ["Tree", "Projects", "Team", "Compute", "History"])
	var c = game.company
	var cfg = game.sim.office
	match game.research_tab:
		"Tree":
			_tree_screen(root, game)
		"Projects":
			if c.projects.empty():
				UI.card(root, "Projects").add_child(UI.note("No projects. Pick an available technology on the Tree tab."))
			for id in c.projects:
				_detail(root, game, id)
		"Team":
			var v = UI.card(root, "Researchers")
			var seats = Staff.seating(c, cfg)
			for e in Research.researchers(c):
				var on = Research.project_of(c, e.id)
				UI.line(v, "%s, %s. Skill %d, %d years" % [e.name, "Founder" if e.id == 0 else cfg.roles[e.role].label, e.skill, e.experience / 365],
					"Output %d%%, %s" % [int(100 * Research.power(c, cfg, e, seats)), "idle" if on == "" else Research.project_name(c, cfg, on)])
		"Compute":
			var row = UI.hbox(root, 14)
			UI.stat(row, "Capacity", str(int(Research.capacity(c, cfg, true, game.sim))))
			UI.stat(row, "In use", str(int(ceil(game.sim.compute_demand(c)))))
			UI.stat(row, "On-demand cloud units", str(c.cloud))
			UI.stat(row, "Cloud cost a day", UI.money(Research.cloud_cost(c, cfg, game.sim)))
			var v = UI.card(root, "Capacity")
			v.add_child(UI.note("Compute comes from the company infrastructure system: baseline capacity, hosted servers, reserved cloud and metered cloud. Office furniture does not create server compute. Products and research share this capacity."))
			if game.sim.compute_demand(c) > Research.capacity(c, cfg, true, game.sim):
				v.add_child(UI.label("Compute shortage: research is slowed.", 0, UI.color("BAD")))
			var h = UI.hbox(v)
			h.add_child(_command("Rent 10 more", game, "rent_cloud", [Research.CLOUD_STEP], c.cloud_payg_units + Research.CLOUD_STEP > Research.cloud_limit(c, cfg, game.sim)))
			h.add_child(_command("Release 10", game, "rent_cloud", [-int(min(Research.CLOUD_STEP, c.cloud_payg_units))], c.cloud_payg_units <= 0))
			v.add_child(UI.note("Cloud limit: %d units." % Research.cloud_limit(c, cfg, game.sim)))
		"History":
			var v = UI.card(root, "Research spending so far: %s, cloud %s" % [UI.money(c.finance.total.research), UI.money(c.finance.total.cloud)])
			var fx = TechEffects.totals(c, cfg)
			v.add_child(UI.note("Unlocked for future products: " + (PoolStringArray(fx.unlock).join(", ").replace("_", " ") if not fx.unlock.empty() else "nothing yet") + "."))
			for i in range(c.research_log.size() - 1, -1, -1):
				v.add_child(UI.note("%s: %s" % [Calendar.text(c.research_log[i].day), c.research_log[i].text]))

# Branch list, the tree itself, and the selected technology pinned beside it.
static func _tree_screen(root, game):
	var c = game.company
	var cfg = game.sim.office
	var row = UI.hbox(root, 10)
	var rail = UI.vbox(row, 2)
	rail.size_flags_horizontal = 0
	rail.rect_min_size.x = 184
	for key in cfg.tech.branches:
		var total = 0
		var done = 0
		for id in cfg.tech.order:
			if cfg.tech.techs[id].category == key:
				total += 1
				if id in c.completed:
					done += 1
		var b = UI.skin(UI.toggle("%s  %d/%d" % [cfg.tech.branches[key], done, total], game, "select_branch", [key], game.branch == key), "tab")
		b.align = Button.ALIGN_LEFT
		b.rect_min_size.y = 36
		b.add_font_override("font", UI.font(13, true))
		rail.add_child(b)
	var tree = TechTree.new()
	tree.setup(c, cfg, game.branch, game.tech_id, game.tree_view)
	row.add_child(tree)
	tree.connect("picked", game, "select_tech")
	var card = PanelContainer.new()
	card.rect_min_size = Vector2(326, 496)
	row.add_child(card)
	var scroller = ScrollContainer.new()
	scroller.scroll_horizontal_enabled = false
	card.add_child(scroller)
	var inspector = UI.vbox(scroller, 8)
	_fill(inspector, game, game.tech_id, 2)
	scroller.set_deferred("scroll_vertical", game.inspector_scroll)
	scroller.get_v_scrollbar().connect("value_changed", game, "_on_inspector_scroll")

static func _command(text, game, name, args, disabled = false):
	var b = UI.button(text, game, "research", [name, args])
	b.disabled = disabled or game.company.insolvent
	return b

static func _effects(t):
	var list = []
	for key in t.effects:
		var value = t.effects[key]
		match key:
			"unlock":
				for u in value:
					list.append("Capability: %s" % u.replace("_", " "))
			"reputation":
				list.append("Reputation +%d" % value)
			"trust":
				list.append("Customer trust: reputation +%d every 30 days" % value)
			"compute_capacity":
				list.append("Compute capacity +%d" % value)
			"cloud_limit":
				list.append("Cloud limit +%d" % value)
			"components":
				list.append("Model editor component: " + PoolStringArray(value).join(", ").replace("_", " "))
			"sizes":
				list.append("Model size: " + PoolStringArray(value).join(", "))
			"quantization":
				list.append("Serving precision: " + PoolStringArray(value).join(", ").to_upper())
			"context":
				list.append("Context window up to %dK" % int(value[0]))
			"training":
				list.append("Training method: " + PoolStringArray(value).join(", "))
			"capability":
				for skill in value:
					list.append("Models gain +%d %s" % [value[skill], skill.replace("_", " ")])
			"serving_efficiency":
				list.append("Serving compute and running cost -%d%%" % int(round(value * 100)))
			_:
				list.append(EFFECT_TEXT[key] % int(round(value * 100)))
	return list

static func _detail(root, game, id):
	var t = game.sim.office.tech.techs[id]
	_fill(UI.card(root, Research.project_name(game.company, game.sim.office, id)), game, id, 5, false)

# Everything about one technology: state, cost tiles, effects, requirements and project controls.
static func _fill(v, game, id, columns, with_title = true):
	var c = game.company
	var cfg = game.sim.office
	var t = cfg.tech.techs[id]
	var state = Research.status(c, cfg, id)
	var style = TechTree.state_style(state)
	var keys = {"completed": "GOOD", "active": "WARN", "paused": "MUTED", "available": "ACCENT", "waiting": "MUTED", "locked": "MUTED"}
	UI.badge(v, "%s · %s" % [style[2], cfg.tech.branches[t.category]], keys[state])
	if with_title:
		var title = UI.label(t.name, 18, UI.color("HEADING"), true)
		title.autowrap = true
		title.rect_min_size.x = 260
		v.add_child(title)
	var about = UI.note(t.description)
	about.rect_min_size.x = 260
	v.add_child(about)
	var tiles = UI.grid(v, columns)
	for entry in [["Cost", UI.money(t.research_cost)], ["Time", "%d days" % t.research_duration],
			["Team", "%d researcher%s" % [t.required_researchers, "" if t.required_researchers == 1 else "s"]],
			["Compute", "%d units" % t.compute_requirement], ["Difficulty", "%d of 5" % t.difficulty], ["From", str(t.release_year)]]:
		var tile = PanelContainer.new()
		UI.skin(tile, "well")
		tile.rect_min_size.x = 132 if columns == 2 else 150
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiles.add_child(tile)
		var cell = UI.vbox(tile, -2)
		cell.add_child(UI.label(entry[0], 11, UI.color("MUTED")))
		cell.add_child(UI.label(entry[1], 14, UI.color("HEADING"), true))
	v.add_child(UI.label("Effects", 13, UI.color("MUTED"), true))
	for effect in _effects(t):
		UI.badge(v, effect, "GOOD" if state == "completed" else "ACCENT", true)
	if not t.prerequisites.empty():
		v.add_child(UI.label("Requires", 13, UI.color("MUTED"), true))
		for need in t.prerequisites:
			var met = need in c.completed
			var other = cfg.tech.techs[need].category
			var text = ("✓  " if met else "✗  ") + cfg.tech.techs[need].name
			if other != t.category:
				text += "  (%s)" % cfg.tech.branches[other]
			var line = UI.label(text, 13, UI.color("GOOD" if met else "MUTED"))
			line.autowrap = true
			line.rect_min_size.x = 260
			v.add_child(line)
	if state == "available":
		v.add_child(UI.primary(_command("Start research", game, "start", [id])))
		return
	if not c.projects.has(id):
		return
	var p = c.projects[id]
	var naming = UI.hbox(v, 8)
	var input = LineEdit.new()
	input.max_length = 40
	input.placeholder_text = "Project name"
	input.text = Research.project_name(c, cfg, id)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	naming.add_child(input)
	naming.add_child(UI.button("Rename", game, "rename_research", [id, input]))
	var bar = ProgressBar.new()
	bar.max_value = t.research_duration
	bar.value = p.progress
	bar.percent_visible = false
	bar.rect_min_size.y = 14
	bar.add_stylebox_override("fg", UI.named("progress_warn"))
	v.add_child(bar)
	var speed = Research.speed(c, cfg, id, true, game.sim)
	var text = "%d%% done, %s spent. " % [int(100 * p.progress / t.research_duration), UI.money(p.paid)]
	if not p.active:
		text += "Paused."
	elif p.team.size() < t.required_researchers:
		text += "Stalled: needs %d researchers, has %d." % [t.required_researchers, p.team.size()]
	elif speed <= 0:
		text += "Stalled: the team cannot work (check desks)."
	else:
		var cost = int(ceil(t.research_cost * speed / t.research_duration * p.funding / 100.0))
		text += "Speed %d%%, about %d days left, %s a day. Breakthrough chance %s." % [int(100 * speed), int(ceil((t.research_duration - p.progress) / speed)), UI.money(cost), "used" if p.rolled else "%d%%" % int(100 * Research.chance(c, cfg, id))]
		if c.finance.cash < cost:
			text += " Waiting for cash."
	text += " About %s a month for data, experiments and equipment. Salaries and cloud are billed separately." % UI.money(Research.day_cost(c, cfg, id, max(speed, 0.0), game.sim) * 30)
	if p.delay > 0:
		text += " Delayed for %d more days." % p.delay
	v.add_child(UI.note(text))
	v.add_child(UI.label("Funding", 13, UI.color("MUTED"), true))
	var funding = UI.hbox(v, 4)
	for level in [50, 100, 150]:
		var b = UI.skin(_command("%d%%" % level, game, "fund", [id, level]), "tab")
		b.toggle_mode = true
		b.pressed = int(p.funding) == level
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		funding.add_child(b)
	var h = UI.hbox(v)
	var pause = _command("Pause", game, "pause", [id]) if p.active else UI.primary(_command("Resume", game, "resume", [id]))
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(pause)
	var cancel = UI.danger(UI.button("Confirm cancel" if game.confirm_cancel == id else "Cancel project", game, "cancel_research", [id]))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cancel)
	if p.active:
		v.add_child(UI.label("Team", 13, UI.color("MUTED"), true))
		var grid = UI.grid(v, 1 if columns == 2 else 3)
		var seats = Staff.seating(c, cfg)
		for e in Research.researchers(c):
			var on = e.id in p.team
			var label = "%s%s (%d%%)%s" % [e.name, " ★" if Research.specialty(e.role, t.category) > 1.0 else "", int(100 * Research.power(c, cfg, e, seats)), " · busy" if not on and Research.project_of(c, e.id) != "" else ""]
			var b = _command(label, game, "unassign" if on else "assign", [id, e.id])
			b.toggle_mode = true
			b.pressed = on
			b.clip_text = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(b)
