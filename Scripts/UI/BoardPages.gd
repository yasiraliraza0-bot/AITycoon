extends Reference
# The Investors page: control, board goal, funding, charter, partnership and share options.

const UI = preload("res://Scripts/UI/UI.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

static func build(root, game):
	var c = game.company
	var s = Board.state(c)
	var row = UI.hbox(root, 10)
	UI.stat(row, "Company value", UI.money(Board.valuation(c)))
	UI.stat(row, "You own", "%d%%" % int(round(s.ownership)))
	UI.stat(row, "Board confidence", "%d of 100" % int(round(s.confidence)) if s.round > 0 else "No board yet")
	UI.stat(row, "Investor mood", Board.mood_label(c))
	if s.warning_until > 0:
		UI.badge(root, "The board may remove you in %d days. Meet the goal or buy back shares to reach 50%%." % int(max(0, s.warning_until - c.day)), "BAD", true)
	if not s.goal.empty():
		var goal = UI.card(root, "Board goal")
		UI.line(goal, Board.goal_text(s.goal), "%d days left" % int(max(0, s.goal.deadline - c.day)))
		var bar = ProgressBar.new()
		bar.max_value = max(1, s.goal.target)
		bar.value = min(s.goal.target, Board.goal_progress(c))
		bar.percent_visible = false
		bar.rect_min_size.y = 12
		goal.add_child(bar)
		goal.add_child(UI.note("Meeting it raises confidence by 20. Missing it lowers it by %d." % (35 if s.goal.hype else 25)))
	_funding(root, game)
	_control(root, game)
	var news = UI.card(root, "Board and market news")
	if s.log.empty():
		news.add_child(UI.note("Nothing yet."))
	for i in range(s.log.size() - 1, int(max(-1, s.log.size() - 9)), -1):
		news.add_child(UI.note("%s: %s" % [Calendar.text(s.log[i].day), s.log[i].text]))

static func _funding(root, game):
	var c = game.company
	var s = Board.state(c)
	var r = Board.next_round(c, game.sim)
	var v = UI.card(root, "Funding" if r == null else "Next: %s" % r.name)
	if s.charter == "nonprofit":
		v.add_child(UI.note("As a non-profit you get a small grant every month and no board can remove you."))
		v.add_child(UI.command("Become a for-profit company (the public dislikes this)", game, "choose_charter", ["profit"]))
		return
	if s.round == 0:
		v.add_child(UI.note("For-profit: you can sell shares for large sums, but investors expect results. Below half the shares, the board can remove you."))
		v.add_child(UI.command("Become a non-profit instead (grants, no investors)", game, "choose_charter", ["nonprofit"]))
	if r == null:
		v.add_child(UI.note("The company is listed. There are no more rounds."))
		return
	var reason = Board.blocked_reason(c, game.sim)
	UI.line(v, "Investors take", "%d%% of the company" % int(r.equity))
	if reason != "":
		UI.badge(v, reason, "WARN", true)
	var h = UI.hbox(v)
	var honest = UI.primary(UI.command("Pitch honestly: %s" % UI.money(Board.offer_amount(c, game.sim, false)), game, "raise_round", [false], reason != ""))
	var hype = UI.command("Pitch the hype: %s" % UI.money(Board.offer_amount(c, game.sim, true)), game, "raise_round", [true], reason != "")
	hype.hint_tooltip = "More money, but a goal half as high again and a harsher penalty."
	for b in [honest, hype]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		h.add_child(b)

static func _control(root, game):
	var c = game.company
	var s = Board.state(c)
	if s.charter != "profit":
		return
	var v = UI.card(root, "Shares and partners")
	if s.partner_units > 0:
		UI.badge(v, "Cloud partner: %d compute units for %d more days" % [s.partner_units, int(max(0, s.partner_until - c.day))], "GOOD")
	else:
		v.add_child(UI.command("Cloud partnership: give %d%% for %d compute units for a year" % [int(Board.PARTNER_EQUITY), Board.PARTNER_UNITS], game, "sign_partnership", []))
	v.add_child(UI.command("Buy back %d%% of shares (%s)" % [int(Board.BUYBACK_STEP), UI.money(Board.buyback_price(c))], game, "buy_back", [], s.ownership >= 100.0))
	var people = Staff.staff(c)
	if not people.empty():
		v.add_child(UI.note("Share options cost %.1f%% each and lift morale." % Board.OPTION_GRANT))
	for e in people:
		var row = UI.hbox(v)
		row.add_child(UI.clipped("%s, morale %d" % [e.name, int(e.morale)]))
		row.add_child(UI.command("Give options", game, "grant_options", [e.id]))
