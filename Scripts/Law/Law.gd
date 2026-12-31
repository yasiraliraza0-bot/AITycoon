extends Reference
# Legal cases, protections, content rules, compute permits and lobbying.
# Cases only reach companies big enough to be worth attacking.

const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const BIG_REVENUE = 5000
const ANSWER_DAYS = 30
const MAX_OPEN = 2
const CAP_YEAR = 2024
const PERMIT_COST = 200000
const LOBBY_COST = 100000
const LOBBY_TO_LIFT = 200000
const RULES_DAYS = 365
const LOG_LIMIT = 30
const MODERATION = ["strict", "balanced", "loose"]

static func empty_state():
	return {"protections": {}, "cases": [], "next": 1, "moderation": "balanced", "licensed": [],
		"permit": false, "lobbied": 0, "rules_until": 0, "log": []}

static func state(c):
	if not c.law.has("protections"):
		c.law = empty_state()
	return c.law

static func level(c, key):
	return int(state(c).protections.get(key, 0))

static func year(c):
	return Calendar.date_of(c.day).year

static func _note(c, text):
	var s = state(c)
	s.log.append({"day": c.day, "text": text})
	while s.log.size() > LOG_LIMIT:
		s.log.pop_front()

static func upkeep(c, sim):
	var total = 0
	for key in state(c).protections:
		if level(c, key) > 0:
			total += int(sim.law.protections[key].upkeep[level(c, key) - 1])
	return total

static func satisfaction_change(c):
	return {"strict": -3.0, "balanced": 0.0, "loose": 3.0}[state(c).moderation]

# Text for why a massive training run cannot start, or "" if it can.
static func permit_block(c, p):
	var s = state(c)
	if year(c) < CAP_YEAR or s.permit or s.lobbied >= LOBBY_TO_LIFT or p.model.model_size != "massive":
		return ""
	return "Compute caps: massive training runs need a permit (Business, then Law)."

static func _live(c):
	var list = []
	for p in c.products:
		if p.status == "released":
			list.append(p)
	return list

# The product a case would be about, or null if this kind cannot happen now.
static func _subject(c, kind, rng):
	var list = []
	for p in _live(c):
		if kind == "lawsuit" and p.id in state(c).licensed:
			continue
		if kind == "deepfake" and not p.category in ["image", "video", "voice"]:
			continue
		list.append(p)
	return null if list.empty() else list[rng.randi() % list.size()]

# Chance per month that a case of this kind opens against this product.
static func chance(c, kind, p):
	var run = p.get("run", {})
	var scraped = float(run.get("mix", {}).get("scraped", 0))
	var safety = int(run.get("safety", 0))
	var lab = 0.6 if level(c, "interpretability") > 0 else 1.0
	match kind:
		"lawsuit":
			return 0.02 + scraped * 0.001
		"hearing":
			return 0.02 if Board.monthly_revenue(c) >= 20000 else 0.0
		"jailbreak":
			return 0.03 * (1.0 - 0.15 * safety) * (0.6 if run.get("red_team", false) else 1.0) \
					* (0.4 if level(c, "patch_team") > 0 else 1.0) * lab
		"deepfake":
			return 0.025 * (0.3 if level(c, "watermark") > 0 else 1.0)
		"bias":
			return 0.015 * {"strict": 0.4, "balanced": 1.0, "loose": 2.5}[state(c).moderation] * lab
		"whistleblower":
			var risk = 0.004
			if p.get("bench", {}).get("gamed", false):
				risk += 0.04
			if scraped > 50:
				risk += 0.01
			var people = Staff.staff(c)
			var morale = 0.0
			for e in people:
				morale += e.morale
			if not people.empty() and morale / people.size() < 45:
				risk += 0.02
			return risk * (0.5 if level(c, "clearances") > 0 else 1.0)
		"breach":
			return 0.025 * [1.0, 0.5, 0.25, 0.1][level(c, "security")] * (0.7 if level(c, "clearances") > 0 else 1.0)
		"protest":
			return 0.02 if Board.monthly_revenue(c) >= 50000 else 0.0
	return 0.0

static func open_case(c, sim, kind, p):
	var s = state(c)
	s.cases.append({"id": s.next, "kind": kind, "product": p.id, "name": p.name, "until": c.day + ANSWER_DAYS,
			"revenue": Board.monthly_revenue(c)})
	s.next += 1
	_note(c, "%s: %s" % [sim.law.cases[kind].title, sim.law.cases[kind].text % p.name])

static func monthly(c, sim):
	if Board.monthly_revenue(c) < BIG_REVENUE:
		return
	var rng = RandomNumberGenerator.new()
	for kind in sim.law.cases:
		var s = state(c)
		if s.cases.size() >= MAX_OPEN or year(c) < int(sim.law.cases[kind].from_year):
			continue
		var taken = false
		for case in s.cases:
			taken = taken or case.kind == kind
		if taken:
			continue
		rng.seed = hash("%s|%s|%d|%s" % [c.name, c.founder, c.day, kind])
		var p = _subject(c, kind, rng)
		if p != null and rng.randf() < chance(c, kind, p):
			open_case(c, sim, kind, p)

static func daily(c, sim):
	var s = state(c)
	for case in s.cases.duplicate():
		if c.day >= case.until:
			var choices = sim.law.cases[case.kind].choices
			_resolve(c, sim, case, choices[choices.size() - 1], true)
	var bill = upkeep(c, sim)
	if bill > 0 and not c.finance.spend("operations", bill):
		s.protections = {}
		_note(c, "You could not pay for your protections. They have lapsed.")

static func cost_of(option, case):
	return int(max(option.get("min", 0), float(option.get("rate", 0)) * case.revenue))

static func _apply(c, case, effects):
	var reputation = c.marketing.reputation
	for pair in [["perception", "public_perception"], ["trust", "customer_trust"], ["credibility", "technical_credibility"]]:
		if effects.has(pair[0]):
			reputation[pair[1]] = clamp(reputation[pair[1]] + effects[pair[0]], 0.0, 100.0)
	if effects.has("confidence") and Board.state(c).round > 0:
		Board.state(c).confidence = clamp(Board.state(c).confidence + effects.confidence, 0.0, 100.0)
	for key in ["customers", "enterprise"]:
		if effects.has(key):
			for p in _live(c):
				p[key] = int(p[key] * (1.0 - effects[key]))
	if effects.has("rivals"):
		for id in Rivals.active(c):
			var scores = Rivals.state(c).companies[id].scores
			for category in scores:
				scores[category] = min(Rivals.MAX_SCORE, scores[category] + effects.rivals)
	if effects.has("license"):
		state(c).licensed.append(case.product)

# A bill that cannot be fully paid takes what is there; it never creates debt.
static func _pay(c, amount):
	c.finance.spend("operations", int(min(amount, c.finance.cash)))

static func _resolve(c, sim, case, option, automatic):
	var title = sim.law.cases[case.kind].title
	_pay(c, cost_of(option, case))
	_apply(c, case, option.get("effects", {}))
	_note(c, "%s: %s%s." % [title, option.label, " (no answer in time)" if automatic else ""])
	if option.has("risk"):
		var rng = RandomNumberGenerator.new()
		rng.seed = hash("%s|%s|%d|%s" % [c.name, c.founder, case.id, option.id])
		var odds = option.risk.chance
		if case.kind == "lawsuit":
			for p in c.products:
				if p.id == case.product:
					odds += float(p.get("run", {}).get("mix", {}).get("scraped", 0)) * 0.0025
		if rng.randf() < odds:
			_pay(c, cost_of(option.risk, case))
			_apply(c, case, option.risk.get("effects", {}))
			_note(c, "%s: it went badly." % title)
		else:
			_note(c, "%s: you got away with it." % title)
	state(c).cases.erase(case)

# --- commands: "" on success or a message for the player ---------------------

static func resolve_case(c, sim, case_id, choice):
	for case in state(c).cases:
		if case.id == case_id:
			for option in sim.law.cases[case.kind].choices:
				if option.id == choice:
					if c.finance.cash < cost_of(option, case):
						return "That costs $%d." % cost_of(option, case)
					_resolve(c, sim, case, option, false)
					return ""
	return "That case is closed."

static func buy_protection(c, sim, key):
	if not sim.law.protections.has(key):
		return "Unknown protection."
	var info = sim.law.protections[key]
	var now = level(c, key)
	if now >= info.costs.size():
		return "Already at the highest level."
	if year(c) < int(info.from_year):
		return "Available from %d." % int(info.from_year)
	if not c.finance.spend("equipment", int(info.costs[now])):
		return "Not enough cash."
	state(c).protections[key] = now + 1
	return ""

static func drop_protection(c, _sim, key):
	state(c).protections.erase(key)
	return ""

static func set_moderation(c, _sim, value):
	if not value in MODERATION:
		return "Unknown setting."
	state(c).moderation = value
	return ""

static func buy_permit(c, _sim):
	var s = state(c)
	if year(c) < CAP_YEAR:
		return "There are no compute caps yet."
	if s.permit:
		return "You already hold a permit."
	if not c.finance.spend("operations", PERMIT_COST):
		return "A permit costs $%d." % PERMIT_COST
	s.permit = true
	_note(c, "You received a permit for massive training runs.")
	return ""

# Lobbying works, but it can be exposed.
static func lobby(c, _sim, goal):
	var s = state(c)
	if not goal in ["caps", "rules"]:
		return "Unknown goal."
	if year(c) < 2019:
		return "AI policy is not yet on the agenda (from 2019)."
	if goal == "caps" and s.lobbied >= LOBBY_TO_LIFT:
		return "The caps are already off your back."
	if goal == "rules" and s.rules_until > c.day:
		return "The rules you lobbied for are already in force."
	if not c.finance.spend("operations", LOBBY_COST):
		return "Lobbying costs $%d." % LOBBY_COST
	if goal == "caps":
		s.lobbied += LOBBY_COST
		_note(c, "You lobbied against compute caps.")
	else:
		s.rules_until = c.day + RULES_DAYS
		_note(c, "Licensing rules you pushed for now slow your rivals.")
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|lobby%s" % [c.name, c.founder, c.day, goal])
	if rng.randf() < 0.25:
		var reputation = c.marketing.reputation
		reputation.public_perception = max(0.0, reputation.public_perception - 12.0)
		_note(c, "Your lobbying was exposed. The public is angry.")
	return ""
