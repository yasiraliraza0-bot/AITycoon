extends Reference
# Scheduled daily rules. Deterministic and independent of any scene.

const Company = preload("res://Scripts/Companies/Company.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const News = preload("res://Scripts/Simulation/News.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const TechData = preload("res://Scripts/Research/TechData.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const DATA_PATH = "res://Data/economy.json"

var data = {}

var office = {} # office and staff definitions
var hardware = {} # hardware, data-center and cloud definitions

var news = News.new() # deterministic industry events (GDD section 14)

var products = {} # product category definitions (Phase 4)

var rivals = []
var investors = {}
var law = {}
var business = {}

func _init():
	rivals = _load_json("res://Data/rivals.json").rivals
	investors = _load_json("res://Data/investors.json")
	law = _load_json("res://Data/law.json")
	business = _load_json("res://Data/business.json")
	data = _load_json(DATA_PATH)
	office = _load_json("res://Data/office.json")
	office.tiers = _load_json("res://Data/office_tiers.json").tiers
	products = _load_json("res://Data/Products/categories.json")
	hardware = _load_json("res://Data/hardware.json")
	office.tech = TechData.load_data()
	for error in office.tech.errors:
		push_error("research.json: " + error)

func _load_json(path):
	var file = File.new()
	if file.open(path, File.READ) != OK:
		push_error("Cannot open " + path)
		return {}
	var parsed = JSON.parse(file.get_as_text())
	file.close()
	if parsed.error != OK:
		push_error("%s line %d: %s" % [path, parsed.error_line, parsed.error_string])
		return {}
	return parsed.result

func new_company(company_name, founder, difficulty):
	var c = Company.new()
	c.name = company_name.strip_edges()
	c.founder = founder.strip_edges()
	c.difficulty = difficulty
	c.reputation = int(data.starting_reputation)
	c.finance.cash = int(data.starting_cash)
	c.employees = [Staff.founder(c.founder, int(data.founder_salary_per_day))]
	c.rooms = Office.starting_rooms(office)
	Staff.refresh_candidates(c, office)
	Rivals.ensure(c, self)
	c.cash_history = [c.finance.cash]
	return c

# Running costs for one day, after difficulty, excluding research.
func daily_costs(c):
	var percent = int(data.difficulties[c.difficulty].cost_percent)
	var effects = Staff.effects(c, office)
	var salaries = 0
	for e in c.employees:
		salaries += int(e.salary_per_day)
	var tech_saving = TechEffects.totals(c, office).ops_saving
	var saved = clamp(1.0 - effects.savings - tech_saving, 0.5, 1.0)
	var infra = max(0.5, 1.0 - 0.25 * effects.infrastructure)
	var infra_costs = Infrastructure.operating_costs(c, hardware, compute_demand(c))
	var cloud_discount = clamp(TechEffects.totals(c, office).cloud_discount, 0.0, 0.75)
	var office_maintenance = int(round((Office.upkeep(c, office) + int(Tiers.current(c, office).upkeep)) * saved * infra))
	var extra_maintenance = int(round(float(infra_costs.maintenance) * infra))
	var extra_utilities = int(round(float(infra_costs.utilities)))
	var extra_cloud = int(round(float(infra_costs.cloud_contracts) + float(infra_costs.cloud_payg) * (1.0 - cloud_discount)))
	return {
		"salaries": salaries * percent / 100,
		"rent": (int(data.rent_per_day) + Office.extra_rent(c, office) + int(Tiers.current(c, office).rent)) * percent / 100,
		"operations": int(round(int(data.operations_per_day) * percent / 100 * saved * infra)),
		"maintenance": office_maintenance + extra_maintenance,
		"utilities": extra_utilities,
		"cloud": extra_cloud
	}

# Compute units a day used by research, products and future systems.
func compute_demand(c):
	var demand = float(c.extra_compute_demand)
	demand += Research.usage(c, office)
	if c.research_active and c.projects.empty() and not ("nn_foundations" in c.completed):
		demand += 10.0 # legacy founder-only starter research compute
	demand += float(Products.compute_demand(c, self))
	demand += Business.compute_demand(c, self)
	demand += Pipeline.flow(c).compute
	return max(0.0, demand)

# Developers and sales staff raise what consulting earns, and the market
# pays more or less during industry events (News).
func consulting_rate(c):
	return int(round(int(data.consulting_revenue_per_day) * news.consulting_multiplier(c.day)))

func daily_revenue(c):
	if not c.consulting:
		return 0
	var effects = Staff.effects(c, office)
	return int(round(consulting_rate(c) * (1.0 + effects.development + effects.sales + TechEffects.totals(c, office).consulting)))

func research_speed(c):
	# Kept as a compatibility display for the original single-project research bar.
	var compute_factor = Infrastructure.research_compute_factor(c, hardware, compute_demand(c))
	return (1.0 + Staff.effects(c, office).research) * (0.5 if c.consulting else 1.0) * compute_factor

# Share of today's compute demand that the company can supply.
func compute_capacity_ratio(c):
	return Products.compute_ratio(c, self)

func research_required():
	return int(data.research.days) * 2

func research_done(c):
	return "nn_foundations" in c.completed or c.research_points >= research_required()

func research_cost_today(c):
	return 0

func daily_research_cost(c):
	return 0

func advance_day(c):
	if c.insolvent:
		return
	var old_month = Calendar.date_of(c.day).month
	c.day += 1
	var new_month = Calendar.date_of(c.day).month != old_month
	# Reset the month first, so charges made today stay in the new month.
	if new_month:
		c.finance.start_month()
	Marketing.advance_day(c)
	Rivals.daily(c, self)
	Law.daily(c, self)
	Business.daily(c, self)
	if c.day % 180 == 0:
		Marketing.add_pr_event(c, "Industry conference invitation", "Your team has been invited to present its work at an industry conference. Decide how to respond.", [
			{"label": "Attend and present", "cost": 2500, "reputation": {"technical_credibility": 2.0, "public_perception": 1.0}},
			{"label": "Decline politely", "cost": 0, "reputation": {"enterprise_reputation": 0.2}},
			{"label": "Publish a written statement", "cost": 500, "reputation": {"public_perception": 0.5}}
		])
	c.finance.earn(daily_revenue(c))
	var costs = daily_costs(c)
	# PAYG is shown in daily_costs for the UI, but reserved and reconciled below
	# only after we know which compute work can actually execute.
	var displayed_payg = int(round(float(Infrastructure.operating_costs(c, hardware, compute_demand(c)).cloud_payg) * (1.0 - clamp(TechEffects.totals(c, office).cloud_discount, 0.0, 0.75))))
	costs.cloud = max(0, int(costs.cloud) - displayed_payg)
	for category in costs:
		if not c.finance.spend(category, costs[category]):
			c.finance.spend(category, c.finance.cash) # pay what is left
			c.insolvent = true
	if not c.insolvent:
		# Reserve the maximum metered-cloud charge before work starts. If the
		# company cannot cover it, disable PAYG for today's workload. After work,
		# refund any reserved amount that was not actually consumed.
		var cloud_units = int(c.cloud_payg_units)
		var cloud_discount = clamp(TechEffects.totals(c, office).cloud_discount, 0.0, 0.75)
		var potential = compute_demand(c)
		var reserved_cloud = int(round(float(Infrastructure.summary(c, hardware, potential).payg_cost) * (1.0 - cloud_discount)))
		var estimated_work = Research.estimated_daily_cost(c, office, self) + Products.estimated_daily_cost(c, self)
		var payg_reserved = c.finance.cash >= reserved_cloud + estimated_work
		if payg_reserved:
			payg_reserved = c.finance.spend("cloud", reserved_cloud)
		if not payg_reserved:
			c.cloud_payg_units = 0
			c.cloud = 0
		var research_used = Research.advance_day(c, office, self)
		var products_used = Products.advance_day(c, self)
		var pipeline_used = Pipeline.advance_day(c, compute_capacity_ratio(c))
		var actual_demand = max(0.0, float(c.extra_compute_demand) + float(research_used) + float(products_used) + pipeline_used)
		if payg_reserved:
			var actual_cloud = int(round(float(Infrastructure.summary(c, hardware, actual_demand).payg_cost) * (1.0 - cloud_discount)))
			if reserved_cloud > actual_cloud:
				c.finance.refund("cloud", reserved_cloud - actual_cloud)
			elif actual_cloud > reserved_cloud and not c.finance.spend("cloud", actual_cloud - reserved_cloud):
				c.insolvent = true
		c.cloud_payg_units = cloud_units
		c.cloud = cloud_units
		if not c.insolvent:
			Staff.advance_day(c, office)
			# Wear reflects only compute actually executed today.
			var restored_units = c.cloud_payg_units
			if not payg_reserved:
				c.cloud_payg_units = 0
				c.cloud = 0
			Infrastructure.advance_day(c, hardware, actual_demand)
			c.cloud_payg_units = restored_units
			c.cloud = restored_units
		if c.day % 30 == 0:
			# Marketing builds awareness; research trust improves customer confidence.
			c.reputation += int(Staff.effects(c, office).awareness + 0.5) + int(TechEffects.totals(c, office).trust)
			c.marketing.reputation.customer_trust = clamp(float(c.marketing.reputation.customer_trust) + TechEffects.totals(c, office).trust, 0.0, 100.0)
			Staff.refresh_candidates(c, office)
		if new_month:
			Rivals.monthly(c, self)
			Products.monthly(c, self)
			Facility.monthly(c, Infrastructure.summary(c, hardware, 0.0))
			Business.monthly(c, self, compute_capacity_ratio(c))
			Board.monthly(c, self)
			Law.monthly(c, self)
	c.cash_history.append(c.finance.cash)
	if c.cash_history.size() > Company.HISTORY_LIMIT:
		c.cash_history.pop_front()
