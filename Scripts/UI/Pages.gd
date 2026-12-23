extends Reference
# Builds the content of each sidebar page from company state.

const UI = preload("res://Scripts/UI/UI.gd")
const LineChart = preload("res://Scripts/UI/LineChart.gd")
const OfficePages = preload("res://Scripts/UI/OfficePages.gd")
const StaffPages = preload("res://Scripts/UI/StaffPages.gd")
const ResearchPages = preload("res://Scripts/UI/ResearchPages.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Finance = preload("res://Scripts/Finance/Finance.gd")

static func build(page, root, game):
	var c = game.company
	var sim = game.sim
	match page:
		"Dashboard":
			var expenses = _daily_expenses(sim, c)
			var row = UI.hbox(root, 14)
			UI.stat(row, "Daily revenue", UI.money(sim.daily_revenue(c)))
			UI.stat(row, "Daily expenses", UI.money(expenses))
			UI.stat(row, "Reputation", str(c.reputation))
			UI.stat(row, "Employees", str(c.employees.size()))
			_chart(root, c)
			ResearchPages.summary(root, game)
		"Research":
			ResearchPages.build(root, game)
		"Products":
			var v = UI.card(root, "Consulting services")
			v.add_child(UI.note("Earn %s a day doing client work, more with developers and sales staff. The founder researches at half power while consulting." % UI.money(int(sim.data.consulting_revenue_per_day))))
			v.add_child(UI.button("Stop consulting" if c.consulting else "Start consulting", game, "toggle_consulting"))
			UI.card(root, "Your products").add_child(UI.note("No products yet. Product development is planned for Phase 4."))
		"Office":
			OfficePages.build(root, game)
		"Market":
			var v = UI.card(root, "The industry in 2014–2016")
			v.add_child(UI.note("Machine learning, neural networks, computer vision and early deep-learning applications lead the field. Competitors and demand are planned for Phase 5."))
		"Employees":
			StaffPages.build(root, game)
		"Finance":
			var row = UI.hbox(root, 14)
			_ledger(row, "This month", c.finance.month)
			_ledger(row, "Since founding", c.finance.total)
			_chart(root, c)

static func _daily_expenses(sim, c):
	var total = Research.cloud_cost(c, sim.office)
	for amount in sim.daily_costs(c).values():
		total += amount
	return total

static func _chart(root, c):
	var v = UI.card(root, "Cash, last %d days" % max(0, c.cash_history.size() - 1))
	var chart = LineChart.new()
	v.add_child(chart)
	chart.set_values(c.cash_history)
	if c.cash_history.size() < 2:
		v.add_child(UI.note("Press 1x to start time and build up history."))

static func _ledger(row, title, ledger):
	var v = UI.card(row, title)
	UI.line(v, "Revenue", UI.money(ledger.revenue), UI.GOOD)
	for key in ["salaries", "rent", "operations", "maintenance", "research", "compute", "hiring", "equipment"]:
		UI.line(v, key.capitalize(), UI.money(ledger[key]))
	var net = ledger.revenue - Finance.expenses_of(ledger)
	UI.line(v, "Net result", UI.money(net), UI.GOOD if net >= 0 else UI.BAD)

