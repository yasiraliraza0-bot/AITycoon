extends Reference
# The Ventures page, and the sales options shown on a released product.

const UI = preload("res://Scripts/UI/UI.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

static func build(root, game):
	var c = game.company
	var sim = game.sim
	var s = Business.state(c)
	var rent = UI.card(root, "Idle servers")
	rent.add_child(UI.note("Rent spare capacity of your own servers to other start-ups. Today it would earn %s." % UI.money(Business.rent_income(c, sim))))
	rent.add_child(UI.command("Stop renting out" if s.rent else "Rent out idle servers", game, "set_rent", [not s.rent]))
	var grid = UI.grid(UI.card(root, "Ventures (%s last month)" % UI.money(s.last_income)), 2)
	for v in sim.business.ventures:
		var well = PanelContainer.new()
		UI.skin(well, "well")
		well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(well)
		var box = UI.vbox(well, 6)
		box.add_child(UI.label(v.name, 15, UI.color("HEADING"), true))
		var about = UI.note(v.about)
		about.rect_min_size.x = 340
		box.add_child(about)
		UI.line(box, "Cost %s, then %s a month" % [UI.money(v.cost), UI.money(v.upkeep)], "%d compute" % int(v.compute))
		if s.ventures.has(v.id):
			var flop = s.ventures[v.id].flop
			UI.badge(box, "%s about %s a month" % ["Flopped, earns" if flop else "Running, earns", UI.money(Business.venture_income(c, sim, v.id))], "WARN" if flop else "GOOD")
			box.add_child(UI.command("Close", game, "close_venture", [v.id]))
		else:
			var reason = Business.blocked_reason(c, sim, v.id)
			if reason != "":
				var why = UI.badge(box, reason, "MUTED", true)
				why.rect_min_size.x = 340
			var b = UI.command("Launch", game, "launch_venture", [v.id], reason != "" or c.finance.cash < v.cost)
			box.add_child(b)
	var news = UI.card(root, "Business news")
	if s.log.empty():
		news.add_child(UI.note("Nothing yet."))
	for i in range(s.log.size() - 1, int(max(-1, s.log.size() - 7)), -1):
		news.add_child(UI.note("%s: %s" % [Calendar.text(s.log[i].day), s.log[i].text]))

static func _switch(parent, game, p, key, text, on, blocked = ""):
	var row = UI.hbox(parent, 8)
	var label = UI.clipped(text)
	row.add_child(label)
	if blocked != "":
		UI.badge(row, blocked, "MUTED")
	row.add_child(UI.command("Stop" if on else "Start", game, "set_sale", [p.id, key, not on], blocked != "" and not on))

# Sales options for one released product.
static func selling(v, game, p):
	var c = game.company
	var s = Business.sales(p)
	var ratio = game.sim.compute_capacity_ratio(c)
	var extras = Business.extras(c, game.sim, p, ratio)
	var card = UI.card(v, "Ways to sell")
	_switch(card, game, p, "free_tier", "Free tier: faster growth, doubles server load", s.free_tier)
	_switch(card, game, p, "ads", "Ads on the free tier (about %s a month), users like it less" % UI.money(Business.estimate(c, game.sim, p, "ads", ratio)), s.ads, "" if s.free_tier else "Needs free tier")
	_switch(card, game, p, "ultra", "Ultra plan at ten times the price (about %s a month)" % UI.money(Business.estimate(c, game.sim, p, "ultra", ratio)), s.ultra,
			"" if p.quality >= Business.ULTRA_QUALITY else "Needs quality %d" % int(Business.ULTRA_QUALITY))
	_switch(card, game, p, "white_label", "White label, others rebrand it (about %s a month)" % UI.money(Business.estimate(c, game.sim, p, "white_label", ratio)), s.white_label)
	var api = UI.hbox(card, 4)
	api.add_child(UI.clipped("Developer API (%s a month)" % UI.money(extras.api)))
	for level in Business.API_LEVELS:
		var b = UI.skin(UI.toggle(level.capitalize(), game, "run", ["set_sale", [p.id, "api", level]], s.api == level), "tab")
		b.disabled = c.insolvent or (s.open and level != "off")
		api.add_child(b)
	card.add_child(UI.note("Low price sells more calls and needs more compute. Auto picks the best price each month."))
	if s.open:
		UI.badge(card, "Weights are public: goodwill, weaker rivals, fewer subscribers pay", "GOOD")
	else:
		card.add_child(UI.danger(UI.command("Release the weights to everyone (cannot be undone)", game, "open_weights", [p.id])))
