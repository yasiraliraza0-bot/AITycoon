extends Reference
# Builds the content of each sidebar page from company state.

const UI = preload("res://Scripts/UI/UI.gd")
const LineChart = preload("res://Scripts/UI/LineChart.gd")
const OfficePages = preload("res://Scripts/UI/OfficePages.gd")
const StaffPages = preload("res://Scripts/UI/StaffPages.gd")
const InfrastructurePages = preload("res://Scripts/UI/InfrastructurePages.gd")
const ProductPages = preload("res://Scripts/UI/ProductPages.gd")
const BusinessPages = preload("res://Scripts/UI/BusinessPages.gd")
const LawPages = preload("res://Scripts/UI/LawPages.gd")
const BoardPages = preload("res://Scripts/UI/BoardPages.gd")
const RivalPages = preload("res://Scripts/UI/RivalPages.gd")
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
			RivalPages.build(root, game)
		"Investors":
			BoardPages.build(root, game)
		"Law":
			LawPages.build(root, game)
		"Ventures":
			BusinessPages.build(root, game)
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
	UI.line(v, "Revenue", UI.money(ledger.revenue), UI.color("GOOD"))
	UI.line(v, "Asset sales", UI.money(ledger.asset_sales), UI.color("GOOD"))
	UI.line(v, "Funding and grants", UI.money(ledger.investment), UI.color("GOOD"))
	for key in Finance.CATEGORIES:
		if key in ["revenue", "asset_sales", "investment"]:
			continue
		UI.line(v, Finance.label(key), UI.money(ledger[key]))
	var net = ledger.revenue + ledger.asset_sales - Finance.expenses_of(ledger)
	UI.line(v, "Net result", UI.money(net), UI.color("GOOD") if net >= 0 else UI.color("BAD"))

static func _research(root, game):
	ResearchPages.summary(root, game)

# One-line market note for pages that show consulting or research rates.
static func _boost_note(sim, c):
	var text = ""
	var effects = sim.news.active_effect_groups(c.day)
	if effects.empty():
		return text
	text += " Industry effects: "
	for i in effects.size():
		if i > 0:
			text += ", "
		text += _effect_text(effects[i])
	text += "."
	return text

static func _effect_text(effect):
	var change = int(round(100 * (effect.multiplier - 1.0)))
	var label = "Consulting demand" if effect.kind == "consulting_demand" else "Research cost"
	return "%s %s%d%%" % [label, "+" if change >= 0 else "", change]

# The Dashboard's compact view of the news.
static func _news_brief(root, game):
	var c = game.company
	var items = game.sim.news.latest(c.day, 1)
	var v = UI.card(root, "Latest industry news")
	if items.empty():
		v.add_child(UI.note("Advance time to follow the industry."))
		return
	v.add_child(UI.label("%s — %s" % [Calendar.text(items[0].day), items[0].headline], 0, null, true))
	var effects = game.sim.news.active_effect_groups(c.day)
	if not effects.empty():
		var note = "Combined active effects: "
		for i in effects.size():
			if i > 0:
				note += ", "
			note += _effect_text(effects[i]) + " (next change %s)" % Calendar.text(effects[i].next_change)
		v.add_child(UI.note(note))

static func _news(root, game):
	var c = game.company
	var news = game.sim.news
	var feed = UI.card(root, "Industry news")
	var total = news.published(c.day).size()
	var pages = int(ceil(float(total) / NEWS_PAGE_SIZE))
	var current_page = clamp(game.news_page, 0, max(0, pages - 1))
	var items = news.latest(c.day, NEWS_PAGE_SIZE, current_page * NEWS_PAGE_SIZE)
	if items.empty():
		feed.add_child(UI.note("Nothing has been published yet."))
	for e in items:
		feed.add_child(UI.label("%s — %s" % [Calendar.text(e.day), e.headline], 0, null, true))
		feed.add_child(UI.note(e.text))
	if pages > 1:
		var controls = UI.hbox(feed, 8)
		controls.add_child(UI.button("Newer", game, "set_view", ["news_page", max(0, current_page - 1)]))
		controls.add_child(UI.label("Page %d of %d" % [current_page + 1, pages], 0, UI.color("MUTED")))
		controls.add_child(UI.button("Older", game, "set_view", ["news_page", min(pages - 1, current_page + 1)]))
	var v = UI.card(root, "Combined active industry effects")
	var effects = news.active_effect_groups(c.day)
	if effects.empty():
		v.add_child(UI.note("No industry-wide effects are active today."))
	for effect in effects:
		var color = UI.color("GOOD") if effect.multiplier >= 1.0 else UI.color("BAD")
		UI.line(v, _effect_text(effect), "next change " + Calendar.text(effect.next_change), color)
		v.add_child(UI.note("Sources: " + PoolStringArray(effect.sources).join(", ")))


# Marketing dashboard: all actions call company-domain rules, not UI-side math.
static func _marketing(root, game):
	var c = game.company
	var m = c.marketing
	var intro = UI.card(root, "Marketing and reputation")
	intro.add_child(UI.note("Campaign budgets are charged from company cash when launched. Campaigns build reach and bring customers to your released products. Reputation changes are based on campaign outcomes and PR decisions."))
	var reputation = UI.card(root, "Company reputation")
	for key in Marketing.REP_KEYS:
		UI.line(reputation, key.replace("_", " ").capitalize(), "%.1f / 100" % float(m.reputation[key]))
	var create = UI.card(root, "Launch a campaign — $5,000 / 10 days")
	for kind in Marketing.CAMPAIGN_TYPES:
		create.add_child(UI.button("Launch " + Marketing.CAMPAIGN_TYPES[kind].label, game, "start_campaign", [kind]))
	var campaigns = UI.card(root, "Campaign history")
	if m.campaigns.empty():
		campaigns.add_child(UI.note("No campaigns launched yet."))
	for campaign in m.campaigns:
		var details = "%s — %s | $%d | %d customers | %s" % [campaign.name, campaign.type.replace("_", " ").capitalize(), int(campaign.budget), int(campaign.customers), campaign.status.capitalize()]
		campaigns.add_child(UI.note(details))
		if campaign.status == "active":
			campaigns.add_child(UI.button("Cancel " + campaign.name, game, "cancel_campaign", [campaign.id]))
	var pr = UI.card(root, "Public relations")
	if m.pr_events.empty():
		pr.add_child(UI.note("No PR decisions are waiting. New invitations can arrive as the company progresses."))
	for event in m.pr_events:
		pr.add_child(UI.label(event.title, 0, null, true))
		pr.add_child(UI.note(event.body))
		if event.resolved:
			pr.add_child(UI.note("Decision: " + event.resolution))
		else:
			for i in event.options.size():
				pr.add_child(UI.button(event.options[i].label, game, "resolve_pr_event", [event.id, i]))
