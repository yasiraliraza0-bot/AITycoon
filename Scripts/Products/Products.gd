extends Reference
# Product development, releases and customer rules. Commands return "" on
# success or a message for the player. All state lives in company.products.

const Staff = preload("res://Scripts/Employees/Staff.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Training = preload("res://Scripts/Products/Training.gd")
const ModelArchitecture = preload("res://Scripts/Products/ModelArchitecture.gd")

const STATUS = ["draft", "development", "testing", "ready", "released", "discontinued"]
# How much of a full work day each role contributes to a development project.
const FIT = {"developer": 1.0, "ml_engineer": 1.0, "data_scientist": 0.75,
		"ai_researcher": 0.75, "infrastructure": 0.5,
		"research_scientist": 0.6, "nlp_researcher": 0.8, "cv_engineer": 0.8}

static func find(c, id):
	for p in c.products:
		if p.id == id:
			return p
	return null

static func version_text(p):
	return "%d.%d.%d" % [p.version[0], p.version[1], p.version[2]]

static func status_text(p):
	return {"draft": "Draft", "development": "In development", "testing": "Testing",
			"ready": "Ready to launch", "released": "Released",
			"discontinued": "Discontinued"}[p.status]

# The Infrastructure system is the only source of computing capacity: baseline,
# hosted servers, cloud contracts and pay-as-you-go.
static func compute_capacity(c, sim):
	return int(floor(Infrastructure.total_capacity(c, sim.hardware) + TechEffects.totals(c, sim.office).compute_capacity + 0.0001))

# A cycle only occupies computers while someone is paid to work on it.
static func _working(p):
	return not p.assigned.empty() and p.budget_per_day > 0 and not Training.blocked(p)

# What every product asks for today: development needs plus live serving load.
static func estimated_daily_cost(c, sim):
	var total = 0
	for p in c.products:
		if (p.status == "development" or (p.status == "released" and p.update != "")) \
				and _working(p) and _team_power(c, sim, p) > 0.0:
			total += int(p.budget_per_day)
	return total

static func compute_demand(c, sim):
	var total = 0
	for p in c.products:
		var cat = sim.products.categories[p.category]
		if p.status == "development" and _working(p):
			total += int(ceil(float(cat.compute) * ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category)))))
		elif p.status == "released":
			total += int(ceil(float(cat.serving_compute) * serving_factor(c, sim, p) * Business.load_factor(c, p)))
			if p.update != "" and _working(p):
				total += int(ceil(cat.compute / 2.0 * ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category)))))
	return total

# Shared-capacity ratio against total company demand (products, research, extra).
static func compute_ratio(c, sim):
	var demand = sim.compute_demand(c)
	if demand <= 0.0:
		return 1.0
	return clamp(float(compute_capacity(c, sim)) / demand, 0.0, 1.0)

# Why a category is not available yet, or "" when it can be created.
static func requirement_text(c, sim, key):
	var req = sim.products.categories[key].required
	if req.research_done and not sim.research_done(c):
		return "needs the neural-network foundations research complete"
	if req.has("unlock"):
		var unlocks = TechEffects.totals(c, sim.office).unlock
		if not req.unlock in unlocks:
			return "needs the %s research unlock" % str(req.unlock).replace("_", " ")
	if c.day < int(req.min_day):
		return "needs the industry to be further along"
	if c.reputation < int(req.min_reputation):
		return "needs a reputation of %d" % int(req.min_reputation)
	return ""

static func create(c, sim, name, category):
	var cfg = sim.products
	if typeof(name) != TYPE_STRING or name.strip_edges().length() < 2 or name.strip_edges().length() > 40:
		return "Use a name of 2 to 40 characters."
	if not cfg.categories.has(category):
		return "Unknown product category."
	if c.products.size() >= int(cfg.max_products):
		return "You cannot run more than %d products at once." % int(cfg.max_products)
	var clean = name.strip_edges()
	for p in c.products:
		if p.name.to_lower() == clean.to_lower():
			return "You already have a product called %s." % clean
	var missing = requirement_text(c, sim, category)
	if missing != "":
		return "%s cannot be built yet: %s." % [cfg.categories[category].label, missing]
	c.products.append({"id": c.next_id, "name": clean, "category": category,
			"status": "draft", "version": [1, 0, 0], "assigned": [],
			"budget_per_day": 0, "dev_needed": 0, "progress": 0.0, "craft": 0.0,
			"spent": 0, "total_spent": 0, "days_left": 0, "update": "",
			"quality": 0.0, "reliability": 0.0, "price": 0, "launched_day": -1,
			"customers": 0, "enterprise": 0, "satisfaction": 60.0, "op_unpaid": 0,
			"revenue_last": 0, "opex_last": 0, "opex_month": 0, "history": [], "model": ModelStudio.defaults(category), "run": Training.defaults()})
	c.next_id += 1
	return ""

# Research decides which model options can be chosen. Keeping or lowering one is always allowed.
static func _locked(c, sim, key, value):
	return not value in TechEffects.totals(c, sim.office)[key]

static func _draft(c, id):
	var p = find(c, id)
	return p if p != null and p.status == "draft" else null

static func set_model_quantization(c, sim, id, value):
	var p = _draft(c, id)
	if p == null or not ModelStudio.QUANT_COST.has(value):
		return "Model settings can only be changed before development starts."
	if value != "fp16" and _locked(c, sim, "quantization", value):
		return "%s needs research first." % value.to_upper()
	p.model.quantization = value
	return ""

static func set_model_context(c, sim, id, value):
	var p = _draft(c, id)
	if p == null or not int(value) in [8, 32, 128]:
		return "Model settings can only be changed before development starts."
	if value > 8 and value > p.model.context_k and _locked(c, sim, "context", float(value)) and _locked(c, sim, "context", int(value)):
		return "That context length needs research first."
	p.model.context_k = int(value)
	return ""

static func set_model_training(c, sim, id, value):
	var p = _draft(c, id)
	if p == null or not ModelStudio.TRAINING.has(value):
		return "Model settings can only be changed before development starts."
	if value != "supervised" and _locked(c, sim, "training", value):
		return "That training method needs research first."
	p.model.training = value
	return ""

# Data acquisition: each step buys better training data.
static func data_price(p):
	return 1000 * int(p.model.dataset_quality / 10)

static func buy_data(c, _sim, id):
	var p = _draft(c, id)
	if p == null or p.model.dataset_quality >= 90:
		return "No better data can be bought for this product."
	if not c.finance.spend("development", data_price(p)):
		return "Not enough cash."
	p.model.dataset_quality = int(min(90, p.model.dataset_quality + 10))
	return ""

# Inference cost relative to a default model, after research.
static func serving_factor(c, sim, p):
	var model = p.get("model", ModelStudio.defaults(p.category))
	return ModelStudio.QUANT_COST[model.quantization] * (1.0 - TechEffects.totals(c, sim.office).serving_efficiency)

static func _count(graph, kind):
	var n = 0
	for node in graph.nodes:
		if node.type == kind:
			n += 1
	return n

static func locked_components(c, sim):
	var open = TechEffects.totals(c, sim.office).components
	var locked = []
	for kind in ["attention", "vision_encoder", "memory", "tool_router"]:
		if not kind in open:
			locked.append(kind)
	return locked

static func set_model_size(c, sim, id, value):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "draft":
		return "Model size can only be changed before development starts."
	if value != "small" and ModelStudio.SIZES.find(value) > ModelStudio.SIZES.find(p.model.model_size) and _locked(c, sim, "sizes", value):
		return "%s models need research first." % value.capitalize()
	return ModelStudio.set_model_size(p.model, value)

static func set_model_graph(c, sim, id, graph):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "draft":
		return "The architecture network can only be edited before development starts."
	if ModelArchitecture.validate_graph(graph):
		for kind in locked_components(c, sim):
			if _count(graph, kind) > _count(p.model.architecture_graph, kind):
				return "The %s component needs research first." % ModelArchitecture.NODE_LABELS[kind]
	return ModelStudio.set_architecture_graph(p.model, graph)

static func set_model_capability(c, _sim, id, key, value):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "draft":
		return "Model settings can only be changed before development starts."
	return ModelStudio.set_capability(p.model, key, value)

static func assign_dev(c, sim, id, employee_id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if not p.status in ["draft", "development", "released"]:
		return "This product is not accepting a development team."
	var e = Staff.find(c.employees, employee_id)
	if e == null or e.id == 0:
		return "The founder cannot be assigned to a product."
	if employee_id in p.assigned:
		return "%s is already on this product." % e.name
	for project_id in c.projects:
		if employee_id in c.projects[project_id].team:
			return "%s is already assigned to research." % e.name
	for other in c.products:
		if other != p and employee_id in other.assigned:
			return "%s is already working on %s." % [e.name, other.name]
	p.assigned.append(employee_id)
	return ""

static func unassign_dev(c, _sim, id, employee_id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if not employee_id in p.assigned:
		return "That person is not on this product."
	p.assigned.erase(employee_id)
	return ""

static func set_budget(c, sim, id, amount):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if not p.status in ["draft", "development", "released"] or p.update != "":
		return "This product's budget cannot be changed now."
	var value = int(round(amount))
	if value < 0 or value > int(sim.products.max_budget_per_day):
		return "Choose a budget between 0 and %s a day." % sim.products.max_budget_per_day
	p.budget_per_day = value
	return ""

# --- development cycle -------------------------------------------------------

static func start_development(c, sim, id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "draft":
		return "Development on this product has already started."
	if not ModelArchitecture.is_buildable(p.get("model", ModelStudio.defaults(p.category)).get("architecture_graph", ModelArchitecture.default_graph())):
		return "Connect every model component from Input through to Output before development."
	if p.assigned.empty():
		return "Assign at least one employee first."
	if p.budget_per_day <= 0:
		return "Set a development budget first."
	var cat = sim.products.categories[p.category]
	if sim.compute_demand(c) + int(ceil(float(cat.compute) * ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category))))) > compute_capacity(c, sim):
		return "Not enough computing capacity. Add servers or cloud capacity in Infrastructure."
	var capped = Law.permit_block(c, p)
	if capped != "":
		return capped
	var upfront = Training.upfront_cost(p)
	if upfront > 0 and not c.finance.spend("development", upfront):
		return "This training run needs $%d up front." % upfront
	p.total_spent += upfront
	var run = Training.of(p)
	run.days = 0
	run.incident = ""
	run.setback = 0
	run.red_team = false
	p.dev_needed = int(cat.dev_points)
	p.progress = 0.0
	p.craft = 0.0
	p.spent = 0
	p.status = "development"
	return ""

static func start_update(c, sim, id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "released" or p.update != "":
		return "Only a released product without work in progress can be improved."
	if p.assigned.empty():
		return "Assign at least one employee first."
	if p.budget_per_day <= 0:
		return "Set a development budget first."
	var cat = sim.products.categories[p.category]
	if sim.compute_demand(c) + int(ceil(cat.compute / 2.0 * ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category))))) > compute_capacity(c, sim):
		return "Not enough computing capacity. Add servers or cloud capacity in Infrastructure."
	p.dev_needed = int(round(cat.dev_points * sim.products.update_points_factor))
	p.progress = 0.0
	p.craft = 0.0
	p.spent = 0
	p.update = "quality"
	return ""

static func fix_reliability(c, sim, id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "released" or p.update != "":
		return "Only a released product without work in progress can be patched."
	if p.reliability >= p.quality:
		return "Reliability is already as good as this product can be."
	var cat = sim.products.categories[p.category]
	if sim.compute_demand(c) + int(ceil(cat.compute / 2.0)) > compute_capacity(c, sim):
		return "Not enough computing capacity. Add servers or cloud capacity in Infrastructure."
	p.dev_needed = int(sim.products.fix_points)
	p.progress = 0.0
	p.craft = 0.0
	p.spent = 0
	p.update = "fix"
	return ""

static func launch(c, sim, id, price):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "ready":
		return "Finish development and testing first."
	var value = int(round(price))
	if value < 1 or value > int(sim.products.max_price):
		return "Choose a monthly price between $1 and $%d." % int(sim.products.max_price)
	p.price = value
	p.status = "released"
	p.launched_day = c.day
	p.satisfaction = 60.0
	Training.on_launch(c, p)
	Rivals.on_launch(sim, p)
	_history(c, p, "Initial release")
	return ""

# Cutting a price can start a price war that squeezes rivals.
static func set_price(c, sim, id, price):
	var p = find(c, id)
	if p == null or p.status != "released":
		return "Only a released product has a price to change."
	var value = int(round(price))
	if value < 1 or value > int(sim.products.max_price):
		return "Choose a monthly price between $1 and $%d." % int(sim.products.max_price)
	p.price = value
	return ""

static func discontinue(c, _sim, id):
	var p = find(c, id)
	if p == null:
		return "That product no longer exists."
	if p.status != "released":
		return "Only a released product can be discontinued."
	p.status = "discontinued"
	p.customers = 0
	p.enterprise = 0
	p.assigned = []
	p.update = ""
	_history(c, p, "Discontinued")
	return ""

# One day of a development cycle: team, budget and computing decide progress.
static func _dev_day(c, sim, p, fx, ratio):
	if _team_power(c, sim, p) <= 0.0:
		return false # nobody assigned: development pauses and costs nothing
	if p.budget_per_day <= 0:
		return false
	if Training.blocked(p):
		return false # waiting for the player's decision
	if not c.finance.spend("development", p.budget_per_day):
		return false # waiting for cash, never debt
	p.spent += p.budget_per_day
	p.total_spent += p.budget_per_day
	var cat = sim.products.categories[p.category]
	var points = _points(c, sim, p, fx, ratio)
	var budget_factor = p.budget_per_day / float(cat.dev_cost_per_day)
	var research_edge = min(1.0, fx.research)
	p.progress += points
	p.craft += points * _avg_skill(c, p) / 100.0 * (0.5 + 0.5 * research_edge) \
			* (0.6 + 0.4 * clamp(budget_factor, 0.5, 1.5))
	if p.status == "development" and p.progress < p.dev_needed:
		Training.training_day(c, sim, p)
	if p.progress >= p.dev_needed:
		_complete_cycle(c, sim, p, fx)
	return true

static func _complete_cycle(c, sim, p, fx):
	var cat = sim.products.categories[p.category]
	var craft_ratio = p.craft / float(p.dev_needed)
	var research_fx = TechEffects.totals(c, sim.office)
	if p.status == "development":
		var language_bonus = research_fx.language_quality if p.category == "language" else 0.0
		var model_bonus = ModelStudio.quality_bonus(p.get("model", ModelStudio.defaults(p.category)), p.category, research_fx.capability)
		p.quality = clamp(float(cat.quality_base) + 55.0 * craft_ratio + 20.0 * language_bonus + model_bonus
				+ 20.0 * Pipeline.bonus(c, p.category) + Training.quality_modifier(Training.of(p)), 5.0, 98.0)
		p.reliability = clamp(float(cat.reliability_base) + 0.55 * p.quality
				+ 20.0 * min(1.0, fx.infrastructure), 5.0, 95.0)
		p.status = "testing"
		p.days_left = int(cat.test_days)
	elif p.update == "quality":
		p.version[1] += 1
		p.version[2] = 0
		var language_bonus = research_fx.language_quality if p.category == "language" else 0.0
		var run = Training.of(p)
		# Real prompts help; a model fed mostly on its own output slowly gets worse.
		var data_change = (4.0 if run.telemetry else 0.0) - max(0.0, run.mix.synthetic - 40.0) * 0.2 * (run.generations + 1)
		if run.mix.synthetic > 40:
			run.generations += 1
		p.quality = clamp(p.quality + 25.0 * craft_ratio + 10.0 * language_bonus + data_change, 5.0, 98.0)
		p.update = ""
		_history(c, p, "Improved capabilities")
	elif p.update == "fix":
		p.version[2] += 1
		p.reliability = min(p.quality, p.reliability + 20.0)
		p.update = ""
		_history(c, p, "Reliability patch")
	p.progress = 0.0
	p.craft = 0.0
	p.spent = 0

# Daily tick, called from Simulation.advance_day.
static func advance_day(c, sim):
	var used_compute = 0.0
	var fx = Staff.effects(c, sim.office)
	var ratio = compute_ratio(c, sim)
	for p in c.products:
		if p.status == "development" or (p.status == "released" and p.update != ""):
			var cat = sim.products.categories[p.category]
			var is_update = p.status == "released"
			if is_update:
				used_compute += float(cat.serving_compute)
			if _dev_day(c, sim, p, fx, ratio):
				if is_update:
					used_compute += float(ceil(cat.compute / 2.0 * ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category)))))
				else:
					used_compute += float(cat.compute)
		elif p.status == "testing":
			p.reliability = clamp(p.reliability + 0.25 * (p.quality - p.reliability), 5.0, 95.0)
			p.days_left -= 1
			if p.days_left <= 0:
				p.status = "ready"
		elif p.status == "released":
			var cat = sim.products.categories[p.category]
			used_compute += float(cat.serving_compute)
			if c.finance.spend("product_ops", int(round(int(cat.op_cost_per_day) * serving_factor(c, sim, p)))):
				p.opex_month += int(cat.op_cost_per_day)
			else:
				p.op_unpaid += 1 # unpaid bills anger customers
			if ratio < 1.0:
				p.reliability = max(5.0, p.reliability - 0.3) # overloaded serving
	return used_compute

# Calendar-month tick: subscriptions, customer movement, satisfaction.
static func monthly(c, sim):
	var fx = Staff.effects(c, sim.office)
	var ratio = compute_ratio(c, sim)
	for p in c.products:
		if p.status != "released":
			continue
		var cat = sim.products.categories[p.category]
		var price_rel = p.price / float(cat.price_reference)
		var target = 0.4 * p.quality + 0.4 * p.reliability + 25.0
		target -= 25.0 * (price_rel - 1.0)
		target += min(12.0, fx.support) * 0.8
		target -= (1.0 - ratio) * 30.0
		target -= p.op_unpaid * 20.0
		target -= Training.satisfaction_penalty(p)
		target += Law.satisfaction_change(c)
		target += Business.satisfaction_change(p)
		target += Facility.satisfaction_bonus(c) # edge nodes answer faster
		target = clamp(target, 0.0, 100.0)
		p.satisfaction += clamp(target - p.satisfaction, -8.0, 8.0)
		p.satisfaction = clamp(p.satisfaction, 0.0, 100.0)
		var growth = cat.demand * (p.quality / 60.0) * (0.6 + c.reputation / 100.0)
		growth *= 1.0 + 0.5 * fx.awareness
		# Public reputation is 50 at the start, which leaves growth unchanged.
		growth *= (c.marketing.reputation.customer_trust + c.marketing.reputation.public_perception) / 100.0
		growth *= clamp(1.6 - price_rel, 0.2, 1.6)
		growth *= p.satisfaction / 75.0
		growth *= 1.0 + 2.0 * Pipeline.bonus(c, p.category) # a stronger model wins more users
		growth *= Rivals.market_factor(c, sim, p)
		growth *= Business.growth_factor(c, p)
		var churn = p.customers * clamp(float(cat.churn_base)
				+ max(0.0, 75.0 - p.satisfaction) * 0.004, 0.02, 0.5)
		p.customers = int(max(0, p.customers + int(round(growth)) - int(round(churn))))
		if float(cat.enterprise_base) > 0.0:
			if p.reliability >= 45.0:
				var deals = cat.enterprise_base * (p.reliability / 70.0) \
						* (0.5 + c.reputation / 100.0) * (p.satisfaction / 75.0) \
						* (c.marketing.reputation.enterprise_reputation / 50.0)
				p.enterprise += int(round(deals))
			else:
				p.enterprise = int(round(p.enterprise * 0.5)) # reliability scares contracts away
		# Subscriptions are billed for the month that is just starting.
		var revenue = int(p.customers * p.price * Business.subscription_factor(p))
		if Calendar.date_of(c.day).month in [1, 4, 7, 10]:
			# Enterprise contracts are paid quarterly.
			revenue += p.enterprise * p.price * 3
		revenue += Business.extra_revenue(c, sim, p, ratio)
		if revenue > 0:
			c.finance.earn(revenue)
		Training.monthly(c, p)
		Rivals.product_month(c, p)
		Business.product_month(c, p)
		p.revenue_last = revenue
		p.opex_last = p.opex_month
		p.opex_month = 0
		p.op_unpaid = 0

# --- helpers -----------------------------------------------------------------

# Development points this product earns per day with its current setup.
static func daily_points(c, sim, p):
	return _points(c, sim, p, Staff.effects(c, sim.office), compute_ratio(c, sim))

static func _points(c, sim, p, fx, ratio):
	var cat = sim.products.categories[p.category]
	var budget_factor = p.budget_per_day / float(cat.dev_cost_per_day)
	var research_edge = min(1.0, fx.research)
	var model_factor = ModelStudio.compute_factor(p.get("model", ModelStudio.defaults(p.category)))
	var checkpoint_speed = Training.CHECKPOINTS[Training.of(p).checkpoints].speed
	return _team_power(c, sim, p) * budget_factor * ratio * (1.0 + 0.25 * research_edge) * checkpoint_speed / model_factor

# Called when someone leaves the company.
static func release_employee(c, employee_id):
	for p in c.products:
		p.assigned.erase(employee_id)

static func _team_power(c, sim, p):
	var seats = Staff.seating(c, sim.office)
	var total = 0.0
	for id in p.assigned:
		var e = Staff.find(c.employees, id)
		if e == null:
			continue # resigned or dismissed since assignment
		total += Staff.productivity(c, sim.office, e, seats) * FIT.get(e.role, 0.5)
	return total

static func _avg_skill(c, p):
	var sum = 0
	var n = 0
	for id in p.assigned:
		var e = Staff.find(c.employees, id)
		if e == null:
			continue
		sum += int(e.skill)
		n += 1
	return float(sum) / n if n > 0 else 0.0

static func _history(c, p, note):
	p.history.append({"day": c.day, "version": version_text(p),
			"quality": int(round(p.quality)), "reliability": int(round(p.reliability)),
			"note": note})
