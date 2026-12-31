extends Reference
# The Law page: open cases, protections, content rules, permits and lobbying.

const UI = preload("res://Scripts/UI/UI.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

static func build(root, game):
	var c = game.company
	var sim = game.sim
	var s = Law.state(c)
	if s.cases.empty():
		var quiet = UI.card(root, "No open cases")
		quiet.add_child(UI.note("Legal trouble reaches companies earning at least %s a month from products." % UI.money(Law.BIG_REVENUE)))
	for case in s.cases:
		var info = sim.law.cases[case.kind]
		var v = UI.card(root, info.title)
		UI.badge(v, "%d days to answer, or the last choice happens" % int(max(0, case.until - c.day)), "BAD")
		v.add_child(UI.note(info.text % case.name))
		for option in info.choices:
			var cost = Law.cost_of(option, case)
			var text = "%s%s" % [option.label, "" if cost == 0 else "  (%s)" % UI.money(cost)]
			var b = UI.command(text, game, "resolve_case", [case.id, option.id], c.finance.cash < cost)
			b.clip_text = true
			v.add_child(b)
	_protections(root, game)
	_policy(root, game)
	var news = UI.card(root, "Legal record")
	if s.log.empty():
		news.add_child(UI.note("Nothing yet."))
	for i in range(s.log.size() - 1, int(max(-1, s.log.size() - 9)), -1):
		news.add_child(UI.note("%s: %s" % [Calendar.text(s.log[i].day), s.log[i].text]))

static func _protections(root, game):
	var c = game.company
	var v = UI.card(root, "Protections (%s a day)" % UI.money(Law.upkeep(c, game.sim)))
	for key in game.sim.law.protections:
		var info = game.sim.law.protections[key]
		var now = Law.level(c, key)
		var row = UI.hbox(v)
		var name = UI.clipped("%s%s" % [info.label, "" if info.costs.size() == 1 else ", level %d of %d" % [now, info.costs.size()]])
		name.hint_tooltip = info.note
		name.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(name)
		if now > 0:
			UI.badge(row, "Active", "GOOD")
			row.add_child(UI.command("Stop", game, "drop_protection", [key]))
		if now < info.costs.size():
			var later = Law.year(c) < int(info.from_year)
			var text = "From %d" % int(info.from_year) if later else "%s %s" % ["Upgrade" if now > 0 else "Buy", UI.money(info.costs[now])]
			row.add_child(UI.command(text, game, "buy_protection", [key], later))

static func _policy(root, game):
	var c = game.company
	var s = Law.state(c)
	var v = UI.card(root, "Content rules and policy")
	var row = UI.hbox(v, 6)
	row.add_child(UI.clipped("Guardrails (strict annoys users, loose invites bias complaints)"))
	for value in Law.MODERATION:
		row.add_child(UI.skin(UI.toggle(value.capitalize(), game, "run", ["set_moderation", [value]], s.moderation == value), "tab"))
	if Law.year(c) >= Law.CAP_YEAR:
		if s.lobbied >= Law.LOBBY_TO_LIFT:
			UI.badge(v, "Compute caps no longer apply to you", "GOOD")
		elif s.permit:
			UI.badge(v, "You hold a permit for massive training runs", "GOOD")
		else:
			v.add_child(UI.command("Buy a permit for massive training runs (%s)" % UI.money(Law.PERMIT_COST), game, "buy_permit", []))
	else:
		v.add_child(UI.note("Compute caps on massive models arrive in %d." % Law.CAP_YEAR))
	var h = UI.hbox(v)
	var later = Law.year(c) < 2019
	var caps = UI.command("Lobby against caps (%s)" % UI.money(Law.LOBBY_COST), game, "lobby", ["caps"], later or s.lobbied >= Law.LOBBY_TO_LIFT)
	var rules = UI.command("Lobby for licensing rules (%s)" % UI.money(Law.LOBBY_COST), game, "lobby", ["rules"], later or s.rules_until > c.day)
	rules.hint_tooltip = "Rivals improve a quarter slower for a year. Lobbying can be exposed."
	for b in [caps, rules]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		h.add_child(b)
