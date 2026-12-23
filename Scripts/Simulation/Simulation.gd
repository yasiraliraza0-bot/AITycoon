extends Reference
# Scheduled daily rules. Deterministic and independent of any scene.

const Company = preload("res://Scripts/Companies/Company.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const TechData = preload("res://Scripts/Research/TechData.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const DATA_PATH = "res://Data/economy.json"

var data = {}

var office = {} # office and staff definitions

func _init():
	data = _load_json(DATA_PATH)
	office = _load_json("res://Data/office.json")
	office.tiers = _load_json("res://Data/office_tiers.json").tiers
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
	c.cash_history = [c.finance.cash]
	return c

# Running costs for one day, after difficulty, excluding research.
func daily_costs(c):
	var percent = int(data.difficulties[c.difficulty].cost_percent)
	var effects = Staff.effects(c, office)
	var salaries = 0
	for e in c.employees:
		salaries += int(e.salary_per_day)
	var saved = 1.0 - effects.savings - TechEffects.totals(c, office).ops_saving
	var infra = max(0.5, 1.0 - 0.25 * effects.infrastructure)
	return {
		"salaries": salaries * percent / 100,
		"rent": (int(data.rent_per_day) + Office.extra_rent(c, office) + int(Tiers.current(c, office).rent)) * percent / 100,
		"operations": int(round(int(data.operations_per_day) * percent / 100 * saved * infra)),
		"maintenance": int(round((Office.upkeep(c, office) + int(Tiers.current(c, office).upkeep)) * saved * infra))
	}

# Developers and sales staff raise what consulting earns.
func daily_revenue(c):
	if not c.consulting:
		return 0
	var effects = Staff.effects(c, office)
	return int(round(int(data.consulting_revenue_per_day) * (1.0 + effects.development + effects.sales + TechEffects.totals(c, office).consulting)))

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
	if not c.insolvent:
		Research.advance_day(c, office)
	if not c.insolvent:
		Staff.advance_day(c, office)
		if c.day % 30 == 0:
			# Marketing builds awareness, which builds reputation.
			c.reputation += int(Staff.effects(c, office).awareness + 0.5) + int(TechEffects.totals(c, office).trust)
			Staff.refresh_candidates(c, office)
	c.cash_history.append(c.finance.cash)
	if c.cash_history.size() > Company.HISTORY_LIMIT:
		c.cash_history.pop_front()
