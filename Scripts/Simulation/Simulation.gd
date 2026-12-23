extends Reference
# Scheduled daily rules. Deterministic and independent of any scene.

const Company = preload("res://Scripts/Companies/Company.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const DATA_PATH = "res://Data/economy.json"

var data = {}

func _init():
	var file = File.new()
	if file.open(DATA_PATH, File.READ) != OK:
		push_error("Cannot open " + DATA_PATH)
		return
	var parsed = JSON.parse(file.get_as_text())
	file.close()
	if parsed.error != OK:
		push_error("%s line %d: %s" % [DATA_PATH, parsed.error_line, parsed.error_string])
		return
	data = parsed.result

func new_company(company_name, founder, difficulty):
	var c = Company.new()
	c.name = company_name.strip_edges()
	c.founder = founder.strip_edges()
	c.difficulty = difficulty
	c.reputation = int(data.starting_reputation)
	c.finance.cash = int(data.starting_cash)
	c.employees = [{"name": c.founder, "role": "Founder and AI researcher",
		"salary_per_day": int(data.founder_salary_per_day)}]
	c.cash_history = [c.finance.cash]
	return c

# Running costs for one day, after difficulty, excluding research.
func daily_costs(c):
	var percent = int(data.difficulties[c.difficulty].cost_percent)
	var salaries = 0
	for e in c.employees:
		salaries += int(e.salary_per_day)
	return {
		"salaries": salaries * percent / 100,
		"rent": int(data.rent_per_day) * percent / 100,
		"operations": int(data.operations_per_day) * percent / 100
	}

func daily_revenue(c):
	return int(data.consulting_revenue_per_day) if c.consulting else 0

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
			c.research_points = int(min(research_required(), c.research_points + (1 if c.consulting else 2)))
			if research_done(c):
				c.research_active = false
				c.reputation += int(data.research.reputation_reward)
	c.cash_history.append(c.finance.cash)
	if c.cash_history.size() > Company.HISTORY_LIMIT:
		c.cash_history.pop_front()
