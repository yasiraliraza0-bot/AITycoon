extends Reference
# The Products page: portfolio, the development workflow and product profiles.

const UI = preload("res://Scripts/UI/UI.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Training = preload("res://Scripts/Products/Training.gd")
const BusinessPages = preload("res://Scripts/UI/BusinessPages.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")
const ModelGraph = preload("res://Scripts/UI/ModelGraph.gd")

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
			UI.line(card, "Last billing", UI.money(p.revenue_last), UI.color("GOOD") if p.revenue_last >= p.opex_last else UI.color("BAD"))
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
	_training_setup(root, game, p)
	_team(root, game, p, v)
	_budget(v, game, p)
	var graph_ready = ModelStudio.architecture_report(p.model).connected
	var upfront = Training.upfront_cost(p)
	var begin = "Begin development" if upfront == 0 else "Begin training run (%s up front)" % UI.money(upfront)
	v.add_child(UI.command(begin, game, "start_development", [p.id],
			p.assigned.empty() or p.budget_per_day <= 0 or not graph_ready))
	v.add_child(UI.note("Budget pays for speed; a reference budget is %s a day." % UI.money(int(game.sim.products.categories[p.category].dev_cost_per_day))))


static func _model_configuration(root, game, p):
	var config = p.model
	var card = UI.card(root, "Model capabilities")
	card.add_child(UI.note("Tune what this model is good at. Higher settings improve category fit, but larger model configurations require more compute and take longer to train."))
	for key in ModelStudio.CAPABILITIES:
		var row = UI.hbox(card, 8)
		row.add_child(UI.clipped(ModelStudio.LABELS[key]))
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = 100
		spin.step = 5
		spin.value = config.capabilities[key]
		row.add_child(spin)
		row.add_child(UI.button("Apply", game, "apply_model_capability", [p.id, key, spin]))
	var tech = UI.card(root, "Model architecture and scale")
	UI.line(tech, "Architecture", "Transformer (more architectures can be unlocked later)")
	var size_row = UI.hbox(tech, 8)
	size_row.add_child(UI.clipped("Model size"))
	var size_option = OptionButton.new()
	for size_name in ["Small", "Medium", "Large", "Massive"]:
		size_option.add_item(size_name)
	size_option.selected = ["small", "medium", "large", "massive"].find(config.model_size)
	size_row.add_child(size_option)
	size_row.add_child(UI.button("Apply size", game, "apply_model_size", [p.id, size_option]))
	UI.line(tech, "Parameters", "%.1f billion" % float(config.parameters_b))
	var fx = preload("res://Scripts/Research/TechEffects.gd").totals(game.company, game.sim.office)
	_options(tech, game, p, "Context window", "set_model_context", [8, 32, 128], int(config.context_k), [8] + fx.context, "%dK")
	_options(tech, game, p, "Serving precision", "set_model_quantization", ["fp16", "int8", "int4"], config.quantization, ["fp16"] + fx.quantization, "%s")
	_options(tech, game, p, "Training method", "set_model_training", ["supervised", "reinforcement", "instruction", "synthetic"], config.get("training", "supervised"), ["supervised"] + fx.training, "%s")
	var data_row = UI.hbox(tech, 8)
	data_row.add_child(UI.clipped("Training data quality %d" % int(config.dataset_quality)))
	var buy = UI.button("Buy better data for " + UI.money(Products.data_price(p)), game, "run", ["buy_data", [p.id]])
	buy.disabled = config.dataset_quality >= 90 or game.company.insolvent
	data_row.add_child(buy)
	tech.add_child(UI.note("Greyed options need research. Medium, large and massive models need data parallelism, distributed training and model parallelism."))
	UI.line(tech, "Training compute factor", "%.2fx" % ModelStudio.compute_factor(config))
	var report = ModelStudio.evaluation(config, p.category)
	UI.line(tech, "Current capability average", "%d / 100" % report.overall)
	UI.line(tech, "Category fit", "%d / 100" % report.category_fit)
	var graph_card = UI.card(root, "Model architecture network")
	graph_card.add_child(UI.note("Every model has its own computation graph. Drag a block to arrange it, then drag from a right-side port to a left-side port to connect components. Add branches, memory, vision or tool-routing blocks. Every block must have a path from Input to Output before development can begin."))
	var graph = ModelGraph.new()
	graph.setup(config.get("architecture_graph", ModelStudio.defaults(p.category).architecture_graph))
	graph.connect("graph_changed", game, "apply_model_graph", [p.id])
	graph_card.add_child(graph)
	graph.lock(Products.locked_components(game.company, game.sim))
	var architecture = report.architecture
	graph_card.add_child(UI.note("%d blocks · %d wires · network compute ×%.2f · %s" % [
			architecture.node_count, architecture.connection_count, architecture.compute_factor,
			"Connected and ready" if architecture.connected else "Network needs connections"]))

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
	if p.status == "development":
		_training_live(v, game, p)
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
	_hallucination_line(v, p)
	var run = Training.of(p)
	if not run.red_team:
		var cost = Training.RED_TEAM_COST * Training.SIZE_SCALE[p.model.model_size]
		v.add_child(UI.command("Red team it first (%s, %d days, fewer made-up answers)" % [UI.money(cost), Training.RED_TEAM_DAYS], game, "red_team", [p.id]))
	_shadow_and_cheat(v, game, p)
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
	var architecture_report = ModelStudio.architecture_report(p.model)
	var architecture_card = UI.card(root, "Model architecture")
	UI.line(architecture_card, "Network", "%d blocks · %d connections · compute ×%.2f" % [
			architecture_report.node_count, architecture_report.connection_count, architecture_report.compute_factor])
	var architecture_graph = ModelGraph.new()
	architecture_graph.setup(p.model.get("architecture_graph", ModelStudio.defaults(p.category).architecture_graph))
	architecture_graph.set_read_only(p.status != "draft")
	if p.status == "draft":
		architecture_graph.connect("graph_changed", game, "apply_model_graph", [p.id])
		architecture_card.add_child(UI.note("Draft model: drag from an output port to an input port to edit this network."))
	architecture_card.add_child(architecture_graph)
	if p.launched_day >= 0:
		UI.line(v, "Released", Calendar.text(p.launched_day))
	if p.status in ["ready", "released", "discontinued"]:
		UI.line(v, "Quality", str(int(round(p.quality))))
		UI.line(v, "Reliability", str(int(round(p.reliability))))
	if p.status == "released":
		UI.line(v, "Customers", "%d (+%d enterprise contracts)" % [p.customers, p.enterprise])
		UI.line(v, "Satisfaction", "%d%%" % int(round(p.satisfaction)))
		UI.line(v, "Price", UI.money(p.price) + " a month")
		UI.line(v, "Revenue last month", UI.money(p.revenue_last), UI.color("GOOD") if p.revenue_last >= p.opex_last else UI.color("BAD"))
		UI.line(v, "Operating cost", "%s a day" % UI.money(int(cat.op_cost_per_day)))
		_hallucination_line(v, p)
		_market_controls(v, game, p)
		BusinessPages.selling(v, game, p)
		var run = Training.of(p)
		v.add_child(UI.command("Stop training on user prompts" if run.telemetry else "Train on user prompts (better updates, privacy complaints)", game, "set_telemetry", [p.id, not run.telemetry]))
		_training_log(v, run)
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
		for project_id in c.projects:
			if e.id in c.projects[project_id].team:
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

static func _options(parent, game, p, title, command, values, current, allowed, format):
	var row = UI.hbox(parent, 8)
	row.add_child(UI.clipped(title))
	for value in values:
		var text = format % (value if typeof(value) == TYPE_INT else value.capitalize())
		var b = UI.toggle(text, game, "run", [command, [p.id, value]], value == current)
		var open = value == current or value in allowed or (typeof(value) == TYPE_INT and float(value) in allowed)
		b.disabled = not open or game.company.insolvent
		row.add_child(b)

# --- training run -------------------------------------------------------------

static func _hallucination_line(v, p):
	var rate = Training.hallucination(Training.of(p))
	UI.line(v, "Made-up answers", "%d%%" % int(round(rate)), UI.color("GOOD" if rate <= 12 else ("WARN" if rate <= 18 else "BAD")))

static func _choice(parent, game, p, title, key, values, labels):
	var row = UI.hbox(parent, 6)
	row.add_child(UI.clipped(title))
	for i in values.size():
		var on = str(Training.of(p)[key]) == str(values[i])
		var b = UI.skin(UI.toggle(labels[i], game, "run", ["set_training_option", [p.id, key, values[i]]], on), "tab")
		b.disabled = game.company.insolvent
		row.add_child(b)

# Data mix and protections, with what they will cost and do.
static func _training_setup(root, game, p):
	var run = Training.of(p)
	var v = UI.card(root, "Training data and run")
	for source in Training.SOURCES:
		var row = UI.hbox(v, 6)
		var name = UI.clipped(Training.SOURCE_LABELS[source])
		name.hint_tooltip = Training.SOURCE_HELP[source]
		name.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(name)
		var less = UI.command("-10", game, "set_training_mix", [p.id, source, -10], run.mix[source] <= 0)
		row.add_child(less)
		var share = UI.label("%d%%" % run.mix[source], 15, UI.color("HEADING"), true)
		share.rect_min_size.x = 48
		share.align = Label.ALIGN_CENTER
		row.add_child(share)
		row.add_child(UI.command("+10", game, "set_training_mix", [p.id, source, 10], Training.public_share(run) < 10))
	v.add_child(UI.note("The other %d%% is free public datasets. Licensed, human and synthetic data cost more for bigger models. Hover a source to see what it does." % Training.public_share(run)))
	_choice(v, game, p, "Data cleaning (stops poisoned data)", "cleaning", [0, 1, 2], Training.CLEANING)
	_choice(v, game, p, "Safety training (safer, slightly weaker)", "safety", [0, 1, 2], Training.SAFETY)
	_choice(v, game, p, "Checkpoints (safer, slower)", "checkpoints", ["off", "regular", "frequent"], ["Off", "Regular", "Frequent"])
	UI.line(v, "Paid up front", UI.money(Training.upfront_cost(p)))
	UI.line(v, "Quality from data and safety", "%+d" % int(round(Training.quality_modifier(run))))
	_hallucination_line(v, p)
	var risk = 100.0 * (1.0 - pow(1.0 - Training.daily_risk(game.company, game.sim, p), 30))
	UI.line(v, "Chance of trouble each month", "%d%%" % int(round(risk)) if risk > 0 else "None for small models")

static func _training_live(v, game, p):
	var run = Training.of(p)
	if Training.blocked(p):
		UI.badge(v, "Loss spike: training is paused until you decide", "BAD", true)
		var h = UI.hbox(v)
		h.add_child(UI.primary(UI.command("Lower the learning rate (redo 5%)", game, "resolve_incident", [p.id, "lower"])))
		h.add_child(UI.danger(UI.command("Push through (half the time lose 25%)", game, "resolve_incident", [p.id, "push"])))
	if Training.daily_risk(game.company, game.sim, p) > 0:
		_choice(v, game, p, "Checkpoints", "checkpoints", ["off", "regular", "frequent"], ["Off", "Regular", "Frequent"])
	_training_log(v, run)

static func _training_log(v, run):
	for i in range(run.log.size() - 1, -1, -1):
		var line = UI.note("%s: %s" % [Calendar.text(run.log[i].day), run.log[i].text])
		v.add_child(line)

# --- competition --------------------------------------------------------------

static func _rank_line(v, game, p):
	var entries = Rivals.leaderboard(game.company, game.sim, p.category)
	for i in entries.size():
		if entries[i].mine and entries[i].name == p.name:
			UI.line(v, "Benchmark score", "%d, rank %d of %d" % [int(round(entries[i].score)), i + 1, entries.size()])

static func _cheat_button(v, game, p):
	if Rivals.bench(p).gamed:
		v.add_child(UI.note("Trained on test questions: the score is inflated. Auditors may find out."))
	else:
		v.add_child(UI.danger(UI.command("Train on test questions (%s, risky)" % UI.money(Rivals.CHEAT_COST), game, "cheat_benchmarks", [p.id])))

static func _shadow_and_cheat(v, game, p):
	if not Rivals.bench(p).shadow:
		v.add_child(UI.command("Shadow drop on leaderboards first (%s)" % UI.money(Rivals.SHADOW_COST), game, "shadow_drop", [p.id]))
	elif Rivals.bench(p).hit:
		UI.badge(v, "Shadow drop topped the board: extra users at launch", "GOOD")
	else:
		UI.badge(v, "Shadow drop did not stand out", "MUTED")
	_cheat_button(v, game, p)

static func _market_controls(v, game, p):
	_rank_line(v, game, p)
	var h = UI.hbox(v)
	var spin = SpinBox.new()
	spin.min_value = 1
	spin.max_value = int(game.sim.products.max_price)
	spin.value = p.price
	h.add_child(spin)
	var apply = UI.button("Change price", game, "apply_price", [p.id, spin])
	apply.disabled = game.company.insolvent
	h.add_child(apply)
	var limited = Rivals.bench(p).limited
	v.add_child(UI.command("Stop rate limiting" if limited else "Rate limit outputs (harder to copy, slightly slower growth)", game, "set_rate_limit", [p.id, not limited]))
	_cheat_button(v, game, p)
