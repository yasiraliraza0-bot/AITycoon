extends Reference
# The Products page: portfolio, the development workflow and product profiles.

const UI = preload("res://Scripts/UI/UI.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")

static func build(root, game):
	var c = game.company
	var p = Products.find(c, game.product_id)
	if p != null:
		_profile(root, game, p)
		return
	UI.tabs(root, game, "product_tab", ["Portfolio", "Develop"])
	if game.product_tab == "Develop":
		_develop(root, game)
	else:
		_portfolio(root, game)

# --- portfolio ----------------------------------------------------------------

static func _portfolio(root, game):
	var c = game.company
	var sim = game.sim
	var v = UI.card(root, "Consulting services")
	v.add_child(UI.note("Earn %s a day doing client work, more with developers and sales staff. Research runs at half speed while you consult." % UI.money(sim.consulting_rate(c))))
	v.add_child(UI.button("Stop consulting" if c.consulting else "Start consulting", game, "toggle_consulting"))
	_compute(root, game)
	var shown = 0
	for p in c.products:
		if p.status == "discontinued":
			continue
		shown += 1
		var card = UI.card(root, "%s — %s" % [p.name, sim.products.categories[p.category].label])
		UI.line(card, "Status", "%s v%s" % [Products.status_text(p), Products.version_text(p)])
		if p.status == "released":
			UI.line(card, "Quality / reliability", "%d / %d" % [int(round(p.quality)), int(round(p.reliability))])
			UI.line(card, "Customers", "%d (+%d enterprise contracts)" % [p.customers, p.enterprise])
			UI.line(card, "Last billing", UI.money(p.revenue_last), UI.GOOD if p.revenue_last >= p.opex_last else UI.BAD)
			UI.line(card, "Operating cost", "%s a month" % UI.money(max(p.opex_last, p.opex_month)))
		elif p.status in ["development", "testing", "ready"]:
			UI.line(card, "Progress", "%d%%" % int(100.0 * p.progress / max(1, p.dev_needed)) if p.dev_needed > 0 else "—")
		if p.update != "":
			UI.line(card, "Work in progress", "Version update %d%%" % int(100.0 * p.progress / max(1, p.dev_needed)))
		card.add_child(UI.button("Open", game, "show_product", [p.id]))
	if shown == 0:
		var none = UI.card(root, "Your products")
		none.add_child(UI.note("None yet. Open the Develop tab to build your first product."))
	var gone = []
	for p in c.products:
		if p.status == "discontinued":
			gone.append(p)
	if not gone.empty():
		var past = UI.card(root, "Discontinued")
		for p in gone:
			UI.line(past, "%s v%s" % [p.name, Products.version_text(p)], "retired %s" % Calendar.text(p.history[p.history.size() - 1].day))

static func _compute(root, game):
	var c = game.company
	var sim = game.sim
	var capacity = Products.compute_capacity(c, sim)
	var demand = Products.compute_demand(c, sim)
	var total_demand = int(round(sim.compute_demand(c)))
	var v = UI.card(root, "Computing capacity")
	UI.line(v, "Capacity", "%d units" % capacity)
	UI.line(v, "Product demand", "%d units" % demand)
	if total_demand != demand:
		UI.line(v, "Total demand (with research)", "%d units" % total_demand)
	if capacity == 0:
		v.add_child(UI.note("No computing yet. Add hosted servers or cloud capacity on the Infrastructure page."))
	elif total_demand > capacity:
		v.add_child(UI.note("Overloaded: development slows and released products lose reliability. Add servers or cloud capacity on the Infrastructure page."))

# --- development workflow ------------------------------------------------------

static func _develop(root, game):
	_new_product(root, game)
	for p in game.company.products:
		if p.status == "draft":
			_draft(root, game, p)
		elif p.status == "development" or (p.status == "released" and p.update != ""):
			_progress(root, game, p)
		elif p.status == "testing":
			_testing(root, game, p)
		elif p.status == "ready":
			_ready(root, game, p)

static func _new_product(root, game):
	var c = game.company
	var sim = game.sim
	var v = UI.card(root, "Start a new product")
	var input = LineEdit.new()
	input.max_length = 40
	input.text = game.product_name
	input.placeholder_text = "Product name"
	input.connect("text_changed", game, "set_field", ["product_name"])
	v.add_child(input)
	var keys = sim.products.categories.keys()
	var opts = OptionButton.new()
	for key in keys:
		opts.add_item(sim.products.categories[key].label)
	opts.selected = max(0, keys.find(game.product_category))
	opts.connect("item_selected", game, "_on_product_category", [keys])
	v.add_child(opts)
	var key = keys[max(0, keys.find(game.product_category))]
	var cat = sim.products.categories[key]
	var missing = Products.requirement_text(c, sim, key)
	if missing == "":
		v.add_child(UI.note("%s %s" % [cat.blurb, _cost_note(cat)]))
	else:
		v.add_child(UI.note("%s cannot be built yet: %s." % [cat.label, missing]))
	v.add_child(UI.command("Create draft", game, "create", []))

static func _cost_note(cat):
	var months = int(round(float(cat.dev_points) / 84.0 / 30.0))
	return "Needs %d compute units, roughly %d month(s) with a small team, %s a day to develop and %s a day to run." % [
			int(cat.compute), max(1, months), UI.money(int(cat.dev_cost_per_day)), UI.money(int(cat.op_cost_per_day))]

static func _draft(root, game, p):
	var v = UI.card(root, "%s — model configuration" % p.name)
	_model_configuration(v, game, p)
	_team(root, game, p, v)
	_budget(v, game, p)
	v.add_child(UI.command("Begin development", game, "start_development", [p.id],
			p.assigned.empty() or p.budget_per_day <= 0))
	v.add_child(UI.note("Budget pays for speed; a reference budget is %s a day." % UI.money(int(game.sim.products.categories[p.category].dev_cost_per_day))))


static func _model_configuration(root, game, p):
	var config = p.model
	var summary = ModelStudio.evaluation(config, p.category)
	var hero = UI.card(root, "MODEL DEVELOPMENT STUDIO")
	var intro = UI.hbox(hero, 10)
	var mark = IconButton.new()
	mark.setup("chip", Color("#3977c9"), 54, "AI model")
	intro.add_child(mark)
	var intro_text = UI.vbox(intro, 3)
	intro_text.add_child(UI.label(p.name, 20, null, true))
	intro_text.add_child(UI.note("%s model • Configure its strengths before training begins." % p.category.capitalize()))
	var stats = UI.grid(hero, 3)
	_model_stat(stats, "SCORE", "%d / 100" % summary.overall, "brain", "#7253c7")
	_model_stat(stats, "CATEGORY FIT", "%d / 100" % summary.category_fit, "target", "#258b78")
	_model_stat(stats, "COMPUTE LOAD", "%.2fx" % summary.compute_factor, "chip", "#b87925")

	var cap_head = UI.hbox(root, 8)
	var cap_icon = IconButton.new()
	cap_icon.setup("sliders", Color("#5264b5"), 34, "Capability controls")
	cap_head.add_child(cap_icon)
	cap_head.add_child(UI.label("CAPABILITY TUNING", 16, null, true))
	cap_head.add_child(UI.note("0–100 • Tune each skill, then apply your changes."))
	var grid = UI.grid(root, 2)
	var descriptions = {
		"coding": "Writing and completing software code.",
		"debugging": "Finding errors and suggesting fixes.",
		"reasoning": "Multi-step logic and problem solving.",
		"mathematics": "Arithmetic, algebra and quantitative tasks.",
		"language": "Understanding and producing natural language.",
		"knowledge": "Breadth and accuracy of learned information.",
		"creativity": "Original ideas and generated content.",
		"vision": "Understanding visual and image inputs.",
		"instruction_following": "Following prompts and user requirements."
	}
	var icon_names = {
		"coding": "code", "debugging": "wrench", "reasoning": "brain",
		"mathematics": "math", "language": "language", "knowledge": "book",
		"creativity": "sparkles", "vision": "eye",
		"instruction_following": "target"
	}
	var icon_colors = {
		"coding": "#2777bd", "debugging": "#b56a39", "reasoning": "#7654c7",
		"mathematics": "#258b78", "language": "#397bb4", "knowledge": "#a17a36",
		"creativity": "#b34f87", "vision": "#398d9b",
		"instruction_following": "#6573b7"
	}
	for key in ModelStudio.CAPABILITIES:
		var item = UI.card(grid, "")
		var head = UI.hbox(item, 8)
		var icon = IconButton.new()
		icon.setup(icon_names[key], Color(icon_colors[key]), 38, ModelStudio.LABELS[key])
		head.add_child(icon)
		var heading = UI.vbox(head, 2)
		heading.add_child(UI.label(ModelStudio.LABELS[key], 15, null, true))
		heading.add_child(UI.note(descriptions[key]))
		var controls = UI.hbox(item, 6)
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = 100
		spin.step = 5
		spin.value = config.capabilities[key]
		spin.rect_min_size.x = 88
		controls.add_child(spin)
		controls.add_child(UI.button("Apply", game, "apply_model_capability", [p.id, key, spin]))

	var tech = UI.card(root, "MODEL SCALE & ARCHITECTURE")
	var size_head = UI.hbox(tech, 8)
	var size_icon = IconButton.new()
	size_icon.setup("chip", Color("#3977c9"), 38, "Model size")
	size_head.add_child(size_icon)
	size_head.add_child(UI.label("Model size", 15, null, true))
	var size_option = OptionButton.new()
	for size_name in ["Small", "Medium", "Large", "Massive"]:
		size_option.add_item(size_name)
	size_option.selected = ["small", "medium", "large", "massive"].find(config.model_size)
	size_head.add_child(size_option)
	size_head.add_child(UI.button("Apply size", game, "apply_model_size", [p.id, size_option]))
	UI.line(tech, "Architecture", "Transformer")
	UI.line(tech, "Parameters", "%.1f billion" % float(config.parameters_b))
	UI.line(tech, "Context window", "%dK tokens" % int(config.context_k))
	UI.line(tech, "Training compute factor", "%.2fx" % ModelStudio.compute_factor(config))
	tech.add_child(UI.note("Larger models need more compute and take longer to develop. More architecture and context options can be unlocked in future research."))
	var eval = UI.card(root, "MODEL EVALUATION PREVIEW")
	_eval_bar(eval, "Overall capability", summary.overall)
	_eval_bar(eval, "Fit for %s" % p.category, summary.category_fit)
	_eval_bar(eval, "Training data quality", summary.data_quality)
	eval.add_child(UI.note("These are configuration-based estimates, not real-world benchmark results."))

static func _model_stat(parent, heading, value, icon_name, tint):
	var card = UI.card(parent, heading)
	var row = UI.hbox(card, 6)
	var icon = IconButton.new()
	icon.setup(icon_name, Color(tint), 30, heading)
	row.add_child(icon)
	row.add_child(UI.label(value, 18, null, true))

static func _eval_bar(parent, title, score):
	var row = UI.hbox(parent, 8)
	row.add_child(UI.clipped(title))
	var bar = ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = score
	bar.percent_visible = false
	bar.rect_min_size = Vector2(120, 13)
	row.add_child(bar)
	row.add_child(UI.label("%d" % score, 14, null, true))

static func _progress(root, game, p):
	var c = game.company
	var sim = game.sim
	var title = "%s — version update" % p.name if p.status == "released" else "%s — in development" % p.name
	var v = UI.card(root, title)
	var bar = ProgressBar.new()
	bar.max_value = p.dev_needed
	bar.value = p.progress
	bar.percent_visible = false
	bar.rect_min_size.y = 14
	v.add_child(bar)
	var days = int(ceil((p.dev_needed - p.progress) / max(0.01, Products.daily_points(c, game.sim, p))))
	UI.line(v, "Progress", "%d%%, about %d days left" % [int(100.0 * p.progress / max(1, p.dev_needed)), days])
	UI.line(v, "Team", "%d people, %s a day" % [p.assigned.size(), UI.money(p.budget_per_day)])
	if p.update == "":
		_budget(v, game, p)
	_team(root, game, p, v)

static func _testing(root, game, p):
	var v = UI.card(root, "%s — testing" % p.name)
	UI.line(v, "Reliability", "%d%%, moving toward quality %d%%" % [int(round(p.reliability)), int(round(p.quality))])
	UI.line(v, "Days of testing left", str(max(0, p.days_left)))

static func _ready(root, game, p):
	var v = UI.card(root, "%s — ready to launch" % p.name)
	UI.line(v, "Quality", str(int(round(p.quality))))
	UI.line(v, "Reliability", str(int(round(p.reliability))))
	var h = UI.hbox(v)
	var spin = _spin(game, "product_price", int(game.sim.products.max_price))
	spin.min_value = 1
	h.add_child(spin)
	h.add_child(UI.command("Launch at this monthly price", game, "launch", [p.id]))
	var cat = game.sim.products.categories[p.category]
	v.add_child(UI.note("Customers compare the price with the usual %s a month for this market." % UI.money(int(cat.price_reference))))

# --- profile ------------------------------------------------------------------

static func _profile(root, game, p):
	var c = game.company
	var sim = game.sim
	var cat = sim.products.categories[p.category]
	var v = UI.card(root, "%s — %s" % [p.name, cat.label])
	UI.line(v, "Status", "%s v%s" % [Products.status_text(p), Products.version_text(p)])
	if p.launched_day >= 0:
		UI.line(v, "Released", Calendar.text(p.launched_day))
	if p.status in ["ready", "released", "discontinued"]:
		UI.line(v, "Quality", str(int(round(p.quality))))
		UI.line(v, "Reliability", str(int(round(p.reliability))))
	if p.status == "released":
		UI.line(v, "Customers", "%d (+%d enterprise contracts)" % [p.customers, p.enterprise])
		UI.line(v, "Satisfaction", "%d%%" % int(round(p.satisfaction)))
		UI.line(v, "Price", UI.money(p.price) + " a month")
		UI.line(v, "Revenue last month", UI.money(p.revenue_last), UI.GOOD if p.revenue_last >= p.opex_last else UI.BAD)
		UI.line(v, "Operating cost", "%s a day" % UI.money(int(cat.op_cost_per_day)))
		var actions = UI.card(root, "Actions")
		var busy = p.update != ""
		actions.add_child(UI.command("Improve capabilities (new version)", game, "start_update", [p.id], busy or p.assigned.empty() or p.budget_per_day <= 0))
		actions.add_child(UI.command("Fix reliability", game, "fix_reliability", [p.id], busy))
		var sure = game.confirm_discontinue == p.id
		actions.add_child(UI.button("Confirm discontinue" if sure else "Discontinue", game, "discontinue_product", [p.id]))
		if busy:
			actions.add_child(UI.note("A version update is in progress."))
		else:
			_budget(actions, game, p)
	if p.status == "released":
		_team(root, game, p, v)
	var history = UI.card(root, "Version history")
	if p.history.empty():
		history.add_child(UI.note("No releases yet."))
	for entry in p.history:
		UI.line(history, "%s v%s" % [Calendar.text(entry.day), entry.version],
				"quality %d, reliability %d — %s" % [entry.quality, entry.reliability, entry.note])
	v.add_child(UI.button("Back to the product list", game, "show_product", [-1]))

# The field starts at this product's own budget, so products do not share one value.
static func _budget(v, game, p):
	var h = UI.hbox(v)
	var spin = SpinBox.new()
	spin.max_value = int(game.sim.products.max_budget_per_day)
	spin.step = 10
	spin.value = p.budget_per_day if p.budget_per_day > 0 else int(game.sim.products.categories[p.category].dev_cost_per_day)
	h.add_child(spin)
	var b = UI.button("Set daily budget", game, "apply_budget", [p.id, spin])
	b.disabled = game.company.insolvent
	h.add_child(b)

# --- shared team block ----------------------------------------------------------

static func _team(root, game, p, v):
	var c = game.company
	var sim = game.sim
	var names = []
	for id in p.assigned:
		var e = Staff.find(c.employees, id)
		if e != null:
			names.append(e.name)
	v.add_child(UI.note("Team: %s" % (PoolStringArray(names).join(", ") if not names.empty() else "no one assigned yet.")))
	var free = []
	for e in c.employees:
		if e.id == 0:
			continue
		var taken = false
		for other in c.products:
			if other != p and e.id in other.assigned:
				taken = true
		if not taken and not e.id in p.assigned:
			free.append(e)
	if not free.empty():
		var add = UI.card(root, "Available staff")
		for e in free:
			var h = UI.hbox(add)
			h.add_child(UI.clipped("%s, %s" % [e.name, sim.office.roles[e.role].label]))
			h.add_child(UI.command("Assign", game, "assign_dev", [p.id, e.id]))
	if not p.assigned.empty():
		var remove = UI.card(v, "Assigned staff")
		for id in p.assigned:
			var e = Staff.find(c.employees, id)
			if e == null:
				continue
			var h = UI.hbox(remove)
			h.add_child(UI.clipped("%s, %s" % [e.name, sim.office.roles[e.role].label]))
			h.add_child(UI.command("Remove", game, "unassign_dev", [p.id, e.id]))

static func _spin(game, property, maximum):
	var spin = SpinBox.new()
	spin.min_value = 0
	spin.max_value = max(1, maximum)
	spin.step = 10 if property == "product_budget" else 1
	spin.value = game.get(property)
	spin.connect("value_changed", game, "set_field", [property])
	return spin
