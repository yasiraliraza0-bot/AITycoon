extends Reference
# Builds the content of each sidebar page from company state.

const UI = preload("res://Scripts/UI/UI.gd")
const LineChart = preload("res://Scripts/UI/LineChart.gd")
const OfficePages = preload("res://Scripts/UI/OfficePages.gd")
const StaffPages = preload("res://Scripts/UI/StaffPages.gd")
const InfrastructurePages = preload("res://Scripts/UI/InfrastructurePages.gd")
const ProductPages = preload("res://Scripts/UI/ProductPages.gd")
const Finance = preload("res://Scripts/Finance/Finance.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const ResearchPages = preload("res://Scripts/UI/ResearchPages.gd")
const NEWS_PAGE_SIZE = 12

static func build(page, root, game):
	var c = game.company
	var sim = game.sim
	match page:
		"Dashboard":
			var expenses = _daily_expenses(sim, c)
			var row = UI.hbox(root, 14)
			UI.stat(row, "Consulting a day", UI.money(sim.daily_revenue(c)))
			UI.stat(row, "Last product billing", UI.money(_product_billing(c)))
			UI.stat(row, "Daily expenses", UI.money(expenses))
			UI.stat(row, "Reputation", str(c.reputation))
			UI.stat(row, "Employees", str(c.employees.size()))
			_chart(root, c)
			_news_brief(root, game)
			_research(root, game)
		"Research":
			ResearchPages.build(root, game)
		"Products":
			ProductPages.build(root, game)
		"Office":
			OfficePages.build(root, game)
		"Market":
			var v = UI.card(root, "Market")
			v.add_child(UI.note("Competitors are not simulated yet. Product demand depends on category, quality, price, reputation and marketing. Industry events are on the News page."))
		"News":
			_news(root, game)
		"Employees":
			StaffPages.build(root, game)
		"Finance":
			var row = UI.hbox(root, 14)
			_ledger(row, "This month", c.finance.month)
			_ledger(row, "Since founding", c.finance.total)
			_chart(root, c)
		"Infrastructure":
			InfrastructurePages.build(root, game)
		"Marketing":
			_marketing(root, game)

static func _product_billing(c):
	var total = 0
	for p in c.products:
		if p.status == "released":
			total += p.revenue_last
	return total

static func _daily_expenses(sim, c):
	var total = sim.daily_research_cost(c)
	for p in c.products:
		if (p.status == "development" or p.update != "") and not p.assigned.empty():
			total += p.budget_per_day
		if p.status == "released":
			total += int(sim.products.categories[p.category].op_cost_per_day)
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
	for key in Finance.CATEGORIES:
		if key == "revenue":
			continue
		UI.line(v, Finance.label(key), UI.money(ledger[key]))
	var net = ledger.revenue - Finance.expenses_of(ledger)
	UI.line(v, "Net result", UI.money(net), UI.GOOD if net >= 0 else UI.BAD)

static func _research(root, game):
	ResearchPages.summary(root, game)
