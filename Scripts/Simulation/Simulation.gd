extends Reference
# Scheduled daily rules. Deterministic and independent of any scene.

const Company = preload("res://Scripts/Companies/Company.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const DATA_PATH = "res://Data/economy.json"

var data = {}

var office = {} # office and staff definitions
var hardware = {} # hardware, data-center and cloud definitions

func _init():
	data = _load_json(DATA_PATH)
	office = _load_json("res://Data/office.json")
	office.tiers = _load_json("res://Data/office_tiers.json").tiers
	hardware = _load_json("res://Data/hardware.json")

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
	c.cash_history = [c.finance.cash]
	return c

# Running costs for one day, after difficulty, excluding research.
func daily_costs(c):
	var percent = int(data.difficulties[c.difficulty].cost_percent)
	var effects = Staff.effects(c, office)
	var salaries = 0
	for e in c.employees:
		salaries += int(e.salary_per_day)
	var saved = 1.0 - effects.savings
	var infra = max(0.5, 1.0 - 0.25 * effects.infrastructure)
	var infra_costs = Infrastructure.daily_costs(c, hardware, compute_demand(c))
	var office_maintenance = int(round((Office.upkeep(c, office) + int(Tiers.current(c, office).upkeep)) * saved * infra))
	var extra_maintenance = int(round(float(infra_costs["maintenance"]) * infra))
	var extra_utilities = int(infra_costs["utilities"])
	var extra_cloud = int(infra_costs["cloud"])
	return {
		"salaries": salaries * percent / 100,
		"rent": (int(data.rent_per_day) + Office.extra_rent(c, office) + int(Tiers.current(c, office).rent)) * percent / 100,
		"operations": int(round(int(data.operations_per_day) * percent / 100 * saved * infra)),
		"maintenance": office_maintenance + extra_maintenance,
		"utilities": extra_utilities,
		"cloud": extra_cloud
	}

# Compute units a day used by research and by any future product system.
func compute_demand(c):
	var demand = float(c.extra_compute_demand)
	if c.research_active and not research_done(c):
		demand += float(hardware.research_demand)
	return max(0.0, demand)

# Developers and sales staff raise what consulting earns.
func daily_revenue(c):
	if not c.consulting:
		return 0
	var effects = Staff.effects(c, office)
	return int(round(int(data.consulting_revenue_per_day) * (1.0 + effects.development + effects.sales)))

func research_speed(c):
	# Hardware capacity is an integration hook: at the baseline capacity this is exactly 1.0.
	var compute_factor = Infrastructure.research_compute_factor(c, hardware, compute_demand(c))
	return (1.0 + Staff.effects(c, office).research) * (0.5 if c.consulting else 1.0) * compute_factor

func research_required():
	return int(data.research.days) * 2

func research_done(c):
	return c.research_points >= research_required()

func daily_research_cost(c):
	return int(data.research.cost_per_day) if c.research_active and not research_done(c) else 0

func advance_day(c):
	if c.insolvent:
		return
	var old_month = Calendar.date_of(c.day).month
	c.day += 1
	if Calendar.date_of(c.day).month != old_month:
		c.finance.start_month()
	c.finance.earn(daily_revenue(c))
	var costs = daily_costs(c)
	for category in costs:
		if not c.finance.spend(category, costs[category]):
			c.finance.spend(category, c.finance.cash) # pay what is left
			c.insolvent = true
	var cost = daily_research_cost(c)
	if cost > 0 and not c.insolvent:
		# Unaffordable research waits; it never creates debt.
		if c.finance.spend("research", cost):
			c.research_points = min(research_required(), c.research_points + 2.0 * research_speed(c))
			if research_done(c):
				c.research_active = false
				c.reputation += int(data.research.reputation_reward)
	if not c.insolvent:
		Staff.advance_day(c, office)
		Infrastructure.advance_day(c, hardware, compute_demand(c))
		if c.day % 30 == 0:
			# Marketing builds awareness, which builds reputation.
			c.reputation += int(Staff.effects(c, office).awareness + 0.5)
			Staff.refresh_candidates(c, office)
	c.cash_history.append(c.finance.cash)
	if c.cash_history.size() > Company.HISTORY_LIMIT:
		c.cash_history.pop_front()
