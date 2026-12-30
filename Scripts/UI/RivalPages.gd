extends Reference
# The Market page: offers for your people, benchmark boards, rival companies and their news.

const UI = preload("res://Scripts/UI/UI.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

static func build(root, game):
	var c = game.company
	var sim = game.sim
	Rivals.ensure(c, sim)
	_offers(root, game)
	_boards(root, game)
	_companies(root, game)
	_moves(root, game)

static func _offers(root, game):
	var c = game.company
	for offer in Rivals.state(c).offers:
		var e = Staff.find(c.employees, offer.employee)
		if e == null:
			continue
		var v = UI.card(root, "%s wants to hire %s" % [Rivals.definition(game.sim, offer.rival).name, e.name])
		UI.badge(v, "%d days to answer, or %s leaves" % [int(max(0, offer.until - c.day)), e.name], "BAD")
		v.add_child(UI.note("Skill %d, morale %d. Matching costs %s now and raises pay by 25%%." % [e.skill, int(e.morale), UI.money(offer.bonus)]))
		var h = UI.hbox(v)
		h.add_child(UI.primary(UI.command("Match the offer", game, "counter_offer", [offer.id])))
		h.add_child(UI.command("Offer 1% in shares", game, "counter_with_options", [offer.id]))
		h.add_child(UI.command("Let them go", game, "let_go", [offer.id]))

# One small table per market that has a competitor or one of your products.
static func _boards(root, game):
	var c = game.company
	var card = UI.card(root, "Benchmark leaderboards")
	card.add_child(UI.note("Trailing the leader slows your customer growth. Leading a strong field speeds it up."))
	var grid = UI.grid(card, 3)
	for category in game.sim.products.categories:
		var entries = Rivals.leaderboard(c, game.sim, category)
		if entries.empty():
			continue
		var well = PanelContainer.new()
		UI.skin(well, "well")
		well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(well)
		var v = UI.vbox(well, 2)
		var title = UI.label(game.sim.products.categories[category].label, 14, UI.color("HEADING"), true)
		title.clip_text = true
		title.rect_min_size.x = 230
		v.add_child(title)
		if Rivals.at_war(c, category):
			UI.badge(v, "Price war", "BAD")
		for i in min(5, entries.size()):
			var entry = entries[i]
			UI.line(v, "%d.  %s%s" % [i + 1, entry.name, " (you)" if entry.mine else ""], str(int(round(entry.score))),
					UI.color("ACCENT" if entry.mine else "TEXT"))

static func _companies(root, game):
	var c = game.company
	var sim = game.sim
	var card = UI.card(root, "Rival companies")
	var grid = UI.grid(card, 2)
	for id in Rivals.state(c).companies:
		var company = Rivals.state(c).companies[id]
		var r = Rivals.definition(sim, id)
		var well = PanelContainer.new()
		UI.skin(well, "well")
		well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(well)
		var v = UI.vbox(well, 6)
		v.add_child(UI.label(r.name, 16, UI.color("HEADING"), true))
		var style = UI.note(r.style)
		style.rect_min_size.x = 340
		v.add_child(style)
		if company.status != "active":
			UI.badge(v, "Closed" if company.status == "closed" else "Bought by you", "MUTED")
			continue
		var struggling = company.health <= Rivals.STRUGGLING
		UI.badge(v, "Struggling" if struggling else ("Thriving" if company.health >= 75 else "Steady"),
				"WARN" if struggling else ("GOOD" if company.health >= 75 else "ACCENT"))
		var bonus = Rivals.signing_bonus(sim, company)
		var poach = UI.command("Poach a researcher (%s bonus)" % UI.money(bonus), game, "poach_researcher", [id], not Rivals.desk_free(c, sim))
		poach.clip_text = true
		poach.hint_tooltip = "Needs a free desk. Weakens them."
		v.add_child(poach)
		var buy = UI.command("Buy the company (%s)" % UI.money(Rivals.buyout_price(company)), game, "acquire", [id],
				not struggling or not Rivals.desk_free(c, sim))
		buy.clip_text = true
		buy.hint_tooltip = "Only a struggling company sells. Up to two of their people join."
		v.add_child(buy)

static func _moves(root, game):
	var c = game.company
	var s = Rivals.state(c)
	var v = UI.card(root, "Chip supply")
	if s.chips_until > c.day:
		UI.badge(v, "Your exclusivity deal runs %d more days" % (s.chips_until - c.day), "GOOD")
	else:
		v.add_child(UI.note("Lock up chip supply for %d days so rivals improve half as fast. Available from %d." % [Rivals.CHIP_DEAL_DAYS, Rivals.CHIP_DEAL_YEAR]))
		v.add_child(UI.command("Sign exclusivity deal (%s)" % UI.money(Rivals.CHIP_DEAL_COST), game, "chip_deal", [], Rivals.year(c) < Rivals.CHIP_DEAL_YEAR))
	var news = UI.card(root, "Rival news")
	if s.log.empty():
		news.add_child(UI.note("Nothing yet."))
	for i in range(s.log.size() - 1, int(max(-1, s.log.size() - 9)), -1):
		news.add_child(UI.note("%s: %s" % [Calendar.text(s.log[i].day), s.log[i].text]))
