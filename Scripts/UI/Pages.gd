extends Reference
# Builds the content of each sidebar page from company state.

const UI = preload("res://Scripts/UI/UI.gd")
const LineChart = preload("res://Scripts/UI/LineChart.gd")
const Finance = preload("res://Scripts/Finance/Finance.gd")

static func build(page, root, game):
	var c = game.company
	var sim = game.sim
	match page:
		"Dashboard":
			var expenses = _daily_expenses(sim, c)
			var row = UI.hbox(root, 14)
			_stat(row, "Daily revenue", UI.money(sim.daily_revenue(c)))
			_stat(row, "Daily expenses", UI.money(expenses))
			_stat(row, "Reputation", str(c.reputation))
			_stat(row, "Employees", str(c.employees.size()))
			_chart(root, c)
			_research(root, game)
		"Research":
			_research(root, game)
		"Products":
			var v = UI.card(root, "Consulting services")
			v.add_child(UI.note("Earn %s a day doing client work. Research runs at half speed while you consult." % UI.money(int(sim.data.consulting_revenue_per_day))))
			v.add_child(UI.button("Stop consulting" if c.consulting else "Start consulting", game, "toggle_consulting"))
			UI.card(root, "Your products").add_child(UI.note("No products yet. Product development is planned for Phase 4."))
		"Office":
			var v = UI.card(root, "Small rented office")
			v.add_child(UI.note("Rent: %s a day. Team: %d. The office floor view and upgrades are planned for Phase 2." % [UI.money(sim.daily_costs(c).rent), c.employees.size()]))
		"Market":
			var v = UI.card(root, "The industry in 2014–2016")
			v.add_child(UI.note("Machine learning, neural networks, computer vision and early deep-learning applications lead the field. Competitors and demand are planned for Phase 5."))
		"Employees":
			var v = UI.card(root, "Team")
			for e in c.employees:
				_line(v, "%s, %s" % [e.name, e.role], "%s a day before difficulty" % UI.money(e.salary_per_day))
			v.add_child(UI.note("Hiring is planned for Phase 2."))
		"Finance":
			var row = UI.hbox(root, 14)
			_ledger(row, "This month", c.finance.month)
			_ledger(row, "Since founding", c.finance.total)
			_chart(root, c)

static func _daily_expenses(sim, c):
	var total = sim.daily_research_cost(c)
	for amount in sim.daily_costs(c).values():
		total += amount
	return total

static func _stat(row, title, value):
	UI.card(row, title).add_child(UI.label(value, 24, null, true))

static func _line(parent, left, right, color = null):
	var h = UI.hbox(parent)
	var l = UI.label(left)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	h.add_child(UI.label(right, 0, color))

static func _chart(root, c):
	var v = UI.card(root, "Cash, last %d days" % max(0, c.cash_history.size() - 1))
	var chart = LineChart.new()
	v.add_child(chart)
	chart.set_values(c.cash_history)
	if c.cash_history.size() < 2:
		v.add_child(UI.note("Press 1x to start time and build up history."))

static func _ledger(row, title, ledger):
	var v = UI.card(row, title)
	_line(v, "Revenue", UI.money(ledger.revenue), UI.GOOD)
	for key in ["salaries", "rent", "operations", "research"]:
		_line(v, key.capitalize(), UI.money(ledger[key]))
	var net = ledger.revenue - Finance.expenses_of(ledger)
	_line(v, "Net result", UI.money(net), UI.GOOD if net >= 0 else UI.BAD)

static func _research(root, game):
	var c = game.company
	var sim = game.sim
	var info = sim.data.research
	var v = UI.card(root, "Research: " + info.name)
	var bar = ProgressBar.new()
	bar.max_value = sim.research_required()
	bar.value = c.research_points
	bar.percent_visible = false
	bar.rect_min_size.y = 14
	v.add_child(bar)
	v.add_child(UI.label("%d%% complete" % (100 * c.research_points / sim.research_required())))
	if sim.research_done(c):
		v.add_child(UI.note("Complete. Your reputation rose by %d." % int(info.reputation_reward)))
		return
	var text = "%s a day, %d days at full speed." % [UI.money(int(info.cost_per_day)), int(info.days)]
	if c.research_active and c.finance.cash < int(info.cost_per_day):
		text = "Waiting: not enough cash to fund research."
	v.add_child(UI.note(text))
	v.add_child(UI.button("Pause research" if c.research_active else "Start research", game, "toggle_research"))
