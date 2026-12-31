extends Reference
# Rival AI companies: model scores, leaderboards, poaching, price wars, copying and buyouts.
# All chance is seeded from the company and the day, so reloading cannot change it.

const Staff = preload("res://Scripts/Employees/Staff.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const MAX_SCORE = 97.0
const OFFER_DAYS = 20
const LOG_LIMIT = 30
const STRUGGLING = 40.0
const WAR_DAYS = 90
const CHIP_DEAL_COST = 120000
const CHIP_DEAL_DAYS = 180
const CHIP_DEAL_YEAR = 2016
const CHEAT_COST = 2000
const CHEAT_BOOST = 8.0
const SHADOW_COST = 3000
const RESEARCH_ROLES = ["ai_researcher", "research_scientist", "ml_engineer", "data_scientist", "nlp_researcher", "cv_engineer"]

static func empty_state():
	return {"companies": {}, "offers": [], "chips_until": 0, "next_offer": 1, "log": []}

static func state(c):
	if not c.rivals.has("companies"):
		c.rivals = empty_state()
	return c.rivals

static func definition(sim, id):
	for r in sim.rivals:
		if r.id == id:
			return r
	return null

static func year(c):
	return Calendar.date_of(c.day).year

# Adds rivals whose founding year has arrived.
static func ensure(c, sim):
	var s = state(c)
	for r in sim.rivals:
		if year(c) >= int(r.from_year) and not s.companies.has(r.id):
			var scores = {}
			for category in r.categories:
				var base = r.categories[category]
				scores[category] = min(MAX_SCORE, base[0] + base[1] * (year(c) - int(r.from_year)))
			s.companies[r.id] = {"scores": scores, "health": 70.0, "status": "active", "war_until": 0, "war_in": ""}
			if c.day > 0:
				_note(c, "%s has entered the market." % r.name)

static func _note(c, text):
	var s = state(c)
	s.log.append({"day": c.day, "text": text})
	while s.log.size() > LOG_LIMIT:
		s.log.pop_front()

static func active(c):
	var list = []
	for id in state(c).companies:
		if state(c).companies[id].status == "active":
			list.append(id)
	return list

static func bench(p):
	if not p.has("bench"):
		p["bench"] = {"gamed": false, "caught": false, "shadow": false, "hit": false, "limited": false}
	return p.bench

# What a product shows on public leaderboards.
static func score(p):
	return min(100.0, p.quality + (CHEAT_BOOST if bench(p).gamed else 0.0))

static func best_rival(c, category):
	var best = 0.0
	for id in active(c):
		best = max(best, state(c).companies[id].scores.get(category, 0.0))
	return best

static func at_war(c, category):
	for id in active(c):
		var company = state(c).companies[id]
		if company.war_until > c.day and company.war_in == category:
			return true
	return false

# Ranked entries for one category: [{name, score, mine}].
static func leaderboard(c, sim, category):
	var entries = []
	for id in active(c):
		var company = state(c).companies[id]
		if company.scores.has(category):
			entries.append({"name": definition(sim, id).name, "score": company.scores[category], "mine": false})
	for p in c.products:
		if p.category == category and p.status == "released":
			entries.append({"name": p.name, "score": score(p), "mine": true})
	# Insertion sort, highest first.
	for i in range(1, entries.size()):
		var j = i
		while j > 0 and entries[j].score > entries[j - 1].score:
			var t = entries[j]
			entries[j] = entries[j - 1]
			entries[j - 1] = t
			j -= 1
	return entries

# How competition changes a product's customer growth. Weak early rivals change nothing.
static func market_factor(c, sim, p):
	var factor = 1.0
	var best = best_rival(c, p.category)
	var mine = score(p)
	if mine < best:
		factor = clamp(1.0 - (best - mine) / 80.0, 0.6, 1.0)
	elif best >= 40.0:
		factor = 1.1
	if at_war(c, p.category) and p.price > 0.7 * float(sim.products.categories[p.category].price_reference):
		factor *= 0.75
	if bench(p).limited:
		factor *= 0.97
	return factor

# A player price at 60% of the usual one or lower squeezes rivals in that category.
static func _player_undercuts(c, sim, category):
	for p in c.products:
		if p.category == category and p.status == "released" \
				and p.price <= 0.6 * float(sim.products.categories[category].price_reference):
			return true
	return false

static func _rng(c, salt):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|%s" % [c.name, c.founder, c.day, salt])
	return rng

static func monthly(c, sim):
	ensure(c, sim)
	var s = state(c)
	for id in active(c):
		var r = definition(sim, id)
		var company = s.companies[id]
		var rng = _rng(c, id)
		var slow = (0.75 if c.law.get("rules_until", 0) > c.day else 1.0) * (0.5 if s.chips_until > c.day else 1.0) * (0.5 if company.health <= 30.0 else 1.0)
		var leads = false
		var pressure = 0.0
		for category in company.scores:
			company.scores[category] = min(MAX_SCORE, company.scores[category] + r.categories[category][1] / 12.0 * rng.randf_range(0.4, 1.6) * slow)
			var mine = 0.0
			for p in c.products:
				if p.category == category and p.status == "released":
					mine = max(mine, score(p))
			leads = leads or company.scores[category] >= max(mine, best_rival(c, category))
			if _player_undercuts(c, sim, category):
				pressure += 4.0
		company.health = clamp(company.health + (1.0 if leads else -1.0) - pressure, 0.0, 100.0)
		if company.health <= 0.0:
			company.status = "closed"
			_note(c, "%s ran out of money and closed." % r.name)
			continue
		if rng.randf() < 0.125:
			var categories = company.scores.keys()
			var category = categories[rng.randi() % categories.size()]
			company.scores[category] = min(MAX_SCORE, company.scores[category] + rng.randf_range(2.0, 4.0) * slow)
			_note(c, "%s released a new %s model, scoring %d." % [r.name, sim.products.categories[category].label, int(company.scores[category])])
		_compete(c, sim, id, rng)

# Price wars, copying and recruiting, led by the more aggressive companies.
static func _compete(c, sim, id, rng):
	var r = definition(sim, id)
	var s = state(c)
	var company = s.companies[id]
	for p in c.products:
		if p.status != "released" or not company.scores.has(p.category):
			continue
		if company.war_until <= c.day and rng.randf() < r.aggression * 0.03:
			company.war_until = c.day + WAR_DAYS
			company.war_in = p.category
			_note(c, "%s started a price war in %s." % [r.name, sim.products.categories[p.category].label])
		var lead = score(p) - company.scores[p.category]
		if r.aggression >= 0.5 and lead > 5.0 and rng.randf() < 0.06 * (0.3 if bench(p).limited else 1.0):
			company.scores[p.category] += lead * 0.5
			_note(c, "%s seems to have trained on answers from %s. Its score jumped." % [r.name, p.name])
	if rng.randf() < r.aggression * 0.04:
		make_offer(c, sim, id)

# A rival approaches your strongest researcher or developer.
static func make_offer(c, sim, rival_id):
	var s = state(c)
	for offer in s.offers:
		if offer.rival == rival_id:
			return false
	var target = null
	var best = 0.0
	for e in Staff.staff(c):
		var taken = false
		for offer in s.offers:
			taken = taken or offer.employee == e.id
		var appeal = e.skill - e.morale * 0.25
		if not taken and e.skill >= 55 and (target == null or appeal > best):
			target = e
			best = appeal
	if target == null:
		return false
	s.offers.append({"id": s.next_offer, "rival": rival_id, "employee": target.id,
			"bonus": int(target.salary_per_day) * 60, "until": c.day + OFFER_DAYS})
	s.next_offer += 1
	_note(c, "%s wants to hire %s away." % [definition(sim, rival_id).name, target.name])
	return true

# Unanswered offers are accepted by the employee.
static func daily(c, sim):
	ensure(c, sim)
	for offer in state(c).offers.duplicate():
		var e = Staff.find(c.employees, offer.employee)
		if e == null:
			state(c).offers.erase(offer)
		elif c.day >= offer.until:
			_depart(c, sim, offer, e)

static func _depart(c, sim, offer, e):
	var s = state(c)
	Staff._leave(c, e, "poached")
	s.offers.erase(offer)
	if s.companies.has(offer.rival):
		var company = s.companies[offer.rival]
		for category in company.scores:
			company.scores[category] = min(MAX_SCORE, company.scores[category] + 2.0)
	_note(c, "%s left to join %s." % [e.name, definition(sim, offer.rival).name])

static func _offer(c, id):
	for offer in state(c).offers:
		if offer.id == id:
			return offer
	return null

static func desk_free(c, sim):
	var limit = int(min(Office.seats(c, sim.office).size(), Tiers.current(c, sim.office).staff))
	return Staff.staff(c).size() < limit

static func _person(c, sim, rng, role, skill, salary_factor):
	var cfg = sim.office
	var person = {"id": c.next_id,
		"name": "%s %s" % [cfg.first_names[rng.randi() % cfg.first_names.size()], cfg.last_names[rng.randi() % cfg.last_names.size()]],
		"role": role, "salary_per_day": int(cfg.roles[role].salary * salary_factor),
		"experience": rng.randi_range(4, 10) * 365, "skill": skill, "teamwork": rng.randi_range(45, 85),
		"morale": 75.0, "department": cfg.roles[role].department, "status": "employed", "low_days": 0}
	c.next_id += 1
	c.employees.append(person)
	return person

static func signing_bonus(sim, rival_company):
	var strongest = 0.0
	for category in rival_company.scores:
		strongest = max(strongest, rival_company.scores[category])
	return int(sim.office.roles.research_scientist.salary * (60 + strongest))

static func buyout_price(company):
	var total = 0.0
	for category in company.scores:
		total += company.scores[category]
	return int((total / max(1, company.scores.size())) * 1500 + company.health * 1500)

# --- commands: "" on success or a message for the player ---------------------

static func counter_offer(c, sim, id):
	var offer = _offer(c, id)
	var e = Staff.find(c.employees, offer.employee) if offer != null else null
	if e == null:
		return "That offer is no longer open."
	if not c.finance.spend("hiring", offer.bonus):
		return "Not enough cash for the retention bonus."
	e.salary_per_day = int(ceil(e.salary_per_day * 1.25))
	e.morale = min(100.0, e.morale + 10)
	state(c).offers.erase(offer)
	_note(c, "%s stayed after a counter-offer." % e.name)
	return ""

static func let_go(c, sim, id):
	var offer = _offer(c, id)
	var e = Staff.find(c.employees, offer.employee) if offer != null else null
	if e == null:
		return "That offer is no longer open."
	_depart(c, sim, offer, e)
	return ""

static func poach_researcher(c, sim, rival_id):
	var s = state(c)
	if not s.companies.has(rival_id) or s.companies[rival_id].status != "active":
		return "That company is not in the market."
	if not desk_free(c, sim):
		return "No free desk. Move to a bigger office first."
	var company = s.companies[rival_id]
	var bonus = signing_bonus(sim, company)
	if not c.finance.spend("hiring", bonus):
		return "The signing bonus is $%d." % bonus
	var rng = _rng(c, "poach%d" % c.next_id)
	var person = _person(c, sim, rng, RESEARCH_ROLES[rng.randi() % RESEARCH_ROLES.size()], rng.randi_range(80, 92), 1.5)
	for category in company.scores:
		company.scores[category] = max(0.0, company.scores[category] - 3.0)
	company.health = max(1.0, company.health - 6.0)
	_note(c, "%s left %s to join you." % [person.name, definition(sim, rival_id).name])
	return ""

static func acquire(c, sim, rival_id):
	var s = state(c)
	if not s.companies.has(rival_id) or s.companies[rival_id].status != "active":
		return "That company is not in the market."
	var company = s.companies[rival_id]
	if company.health > STRUGGLING:
		return "They will only sell when they are struggling."
	if not desk_free(c, sim):
		return "No free desk for their team."
	var price = buyout_price(company)
	if not c.finance.spend("hiring", price):
		return "The price is $%d." % price
	var rng = _rng(c, "buy" + rival_id)
	var joined = 0
	while joined < 2 and desk_free(c, sim):
		_person(c, sim, rng, RESEARCH_ROLES[rng.randi() % RESEARCH_ROLES.size()], rng.randi_range(60, 80), 1.0)
		joined += 1
	company.status = "acquired"
	for offer in s.offers.duplicate():
		if offer.rival == rival_id:
			s.offers.erase(offer)
	_note(c, "You bought %s. %d of their people joined." % [definition(sim, rival_id).name, joined])
	return ""

static func chip_deal(c, _sim):
	var s = state(c)
	if year(c) < CHIP_DEAL_YEAR:
		return "Chip makers sign exclusivity deals from %d." % CHIP_DEAL_YEAR
	if s.chips_until > c.day:
		return "Your deal is still running."
	if not c.finance.spend("infrastructure", CHIP_DEAL_COST):
		return "Not enough cash."
	s.chips_until = c.day + CHIP_DEAL_DAYS
	_note(c, "You locked up chip supply. Rivals will improve half as fast for %d days." % CHIP_DEAL_DAYS)
	return ""

static func _product(c, id):
	for p in c.products:
		if p.id == id:
			return p
	return null

static func cheat_benchmarks(c, _sim, id):
	var p = _product(c, id)
	if p == null or not p.status in ["ready", "released"]:
		return "Only a finished model can be tuned on test questions."
	if bench(p).gamed:
		return "This model already trains on the test questions."
	if not c.finance.spend("development", CHEAT_COST):
		return "Not enough cash."
	bench(p).gamed = true
	return ""

static func shadow_drop(c, sim, id):
	var p = _product(c, id)
	if p == null or p.status != "ready":
		return "A shadow drop needs a model that is ready to launch."
	if bench(p).shadow:
		return "This model has already been shadow dropped."
	if not c.finance.spend("operations", SHADOW_COST):
		return "Not enough cash."
	var mark = bench(p)
	mark.shadow = true
	var reputation = c.marketing.reputation
	if score(p) > best_rival(c, p.category):
		mark.hit = true
		reputation.innovation = min(100.0, reputation.innovation + 6.0)
		reputation.public_perception = min(100.0, reputation.public_perception + 4.0)
		_note(c, "A mystery model topped the %s board. It was yours." % sim.products.categories[p.category].label)
	else:
		reputation.public_perception = max(0.0, reputation.public_perception - 1.0)
		_note(c, "Your mystery model did not stand out.")
	return ""

static func set_rate_limit(c, _sim, id, on):
	var p = _product(c, id)
	if p == null or p.status != "released":
		return "Only a released product can be rate limited."
	bench(p).limited = bool(on)
	return ""

# Launch hype from a successful shadow drop.
static func on_launch(sim, p):
	if bench(p).hit:
		p.customers += int(float(sim.products.categories[p.category].demand) * 2)

# Cheating can be found out.
static func product_month(c, p):
	var mark = bench(p)
	if not mark.gamed or _rng(c, "audit%d" % p.id).randf() >= 0.10:
		return
	mark.gamed = false
	mark.caught = true
	var reputation = c.marketing.reputation
	reputation.technical_credibility = max(0.0, reputation.technical_credibility - 25.0)
	reputation.customer_trust = max(0.0, reputation.customer_trust - 10.0)
	p.customers = int(p.customers * 0.85)
	p.enterprise = int(p.enterprise * 0.8)
	_note(c, "Auditors found %s was trained on test questions. Your reputation suffered." % p.name)
