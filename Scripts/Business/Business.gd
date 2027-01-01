extends Reference
# Ways of selling a released model, ventures built on models, and renting out idle servers.
# With nothing switched on, products earn exactly as before.

const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const API_LEVELS = ["off", "low", "standard", "high", "auto"]
const API_PRICE = {"low": 6.0, "standard": 10.0, "high": 16.0}
const API_VOLUME = {"low": 1.6, "standard": 1.0, "high": 0.55}
const API_WAR_VOLUME = {"low": 1.0, "standard": 0.7, "high": 0.5}
const ULTRA_QUALITY = 70.0
const RENT_PER_UNIT = 0.6
const VIRAL_CHANCE = 0.03
const VIRAL_DAYS = 30
const LOG_LIMIT = 20

static func sales(p):
	if not p.has("sales"):
		p["sales"] = {"free_tier": false, "ads": false, "ultra": false, "api": "off", "open": false,
				"white_label": false, "viral_until": 0}
	return p.sales

static func state(c):
	if not c.business.has("ventures"):
		c.business = {"ventures": {}, "rent": false, "last_income": 0, "log": []}
	return c.business

static func definition(sim, id):
	for v in sim.business.ventures:
		if v.id == id:
			return v
	return null

static func _note(c, text):
	var s = state(c)
	s.log.append({"day": c.day, "text": text})
	while s.log.size() > LOG_LIMIT:
		s.log.pop_front()

static func _rng(c, salt):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|%s" % [c.name, c.founder, c.day, salt])
	return rng

# --- effects on products --------------------------------------------------------

static func growth_factor(c, p):
	var s = sales(p)
	var factor = (1.25 if s.free_tier else 1.0) * (0.85 if s.white_label else 1.0)
	if p.category == "language" and state(c).ventures.has("chatbot"):
		factor *= 1.1
	return factor

static func satisfaction_change(p):
	return -5.0 if sales(p).ads else 0.0

# Open weights let others host the model, so fewer pay you a subscription.
static func subscription_factor(p):
	return 0.6 if sales(p).open else 1.0

# How many times the normal serving compute this product needs.
static func load_factor(c, p):
	var s = sales(p)
	var factor = 1.0
	if s.free_tier:
		factor += 1.0
	if s.api != "off":
		factor += API_VOLUME.get(s.api, 1.0)
	if s.viral_until > c.day:
		factor += 1.0
	return factor

static func _api_revenue(c, demand, p, level, ratio):
	var volume = API_VOLUME[level]
	if Rivals.at_war(c, p.category):
		volume *= API_WAR_VOLUME[level]
	# A busy cluster can only answer what it has room for.
	var served = min(1.0, ratio / max(0.1, API_VOLUME[level]) * 1.6) if ratio < 1.0 else 1.0
	return int(demand * pow(p.quality / 50.0, 2) * API_PRICE[level] * volume * served)

# The level automatic pricing would pick today.
static func best_api_level(c, demand, p, ratio):
	var best = "standard"
	for level in ["low", "high"]:
		if _api_revenue(c, demand, p, level, ratio) > _api_revenue(c, demand, p, best, ratio):
			best = level
	return best

# Income beyond subscriptions for one month, by source.
static func extras(c, sim, p, ratio):
	var s = sales(p)
	var cat = sim.products.categories[p.category]
	var result = {"ultra": 0, "ads": 0, "api": 0, "white_label": 0}
	if s.ultra and p.quality >= ULTRA_QUALITY:
		result.ultra = int(p.customers * 0.03) * p.price * 9
	if s.free_tier and s.ads:
		result.ads = int(p.customers * 3 * p.price * 0.03)
	if s.api != "off":
		var level = s.api if s.api != "auto" else best_api_level(c, cat.demand, p, ratio)
		result.api = _api_revenue(c, cat.demand, p, level, ratio)
	if s.white_label:
		result.white_label = int(p.quality * cat.demand * 0.15)
	return result

static func extra_revenue(c, sim, p, ratio):
	var total = 0
	for amount in extras(c, sim, p, ratio).values():
		total += amount
	return total

# What one option is earning, or would earn this month if switched on.
static func estimate(c, sim, p, key, ratio):
	var now = sales(p).duplicate()
	var trial = now.duplicate()
	trial[key] = true
	if key == "ads":
		trial.free_tier = true
	p.sales = trial
	var amount = extras(c, sim, p, ratio)[key]
	p.sales = now
	return amount

# A monthly chance of going viral: many new users and a month of heavy load.
static func product_month(c, p):
	var s = sales(p)
	if p.quality < 50.0 or _rng(c, "viral%d" % p.id).randf() >= VIRAL_CHANCE:
		return
	s.viral_until = c.day + VIRAL_DAYS
	p.customers = int(p.customers * 1.3)
	_note(c, "%s went viral: more users and a month of heavy server load." % p.name)

# --- ventures and idle servers ----------------------------------------------------

static func best_quality(c, categories):
	var best = 0.0
	for p in c.products:
		if p.status == "released" and p.category in categories:
			best = max(best, p.quality)
	return best

static func blocked_reason(c, sim, id):
	var v = definition(sim, id)
	if v == null:
		return "Unknown venture."
	if Calendar.date_of(c.day).year < int(v.year):
		return "Possible from %d." % int(v.year)
	if v.has("needs") and not state(c).ventures.has(v.needs):
		return "Launch the %s first." % definition(sim, v.needs).name.to_lower()
	if best_quality(c, v.categories) < v.quality:
		return "Needs a released %s model of quality %d." % [PoolStringArray(v.categories).join(" or "), int(v.quality)]
	return ""

# What a venture would earn this month.
static func venture_income(c, sim, id, ratio = 1.0):
	var v = definition(sim, id)
	var trust = clamp(c.marketing.reputation.public_perception / 50.0, 0.5, 1.3)
	var income = v.income * best_quality(c, v.categories) / 70.0 * trust * ratio
	if state(c).ventures.get(id, {}).get("flop", false):
		income *= 0.2
	return int(income)

static func compute_demand(c, sim):
	var total = 0
	for id in state(c).ventures:
		total += int(definition(sim, id).compute)
	return total

static func monthly(c, sim, ratio):
	var s = state(c)
	s.last_income = 0
	for id in s.ventures.keys():
		var v = definition(sim, id)
		if not c.finance.spend("operations", int(v.upkeep)):
			s.ventures.erase(id)
			_note(c, "%s closed: you could not pay its running costs." % v.name)
			continue
		var income = venture_income(c, sim, id, ratio)
		if income > 0:
			c.finance.earn(income)
			s.last_income += income

static func daily(c, sim):
	if not state(c).rent or c.servers.empty():
		return
	var income = rent_income(c, sim)
	if income > 0:
		c.finance.earn(income)

static func rent_income(c, sim):
	var summary = Infrastructure.summary(c, sim.hardware, 0.0)
	var needed = max(0.0, sim.compute_demand(c) - summary.baseline)
	return int(max(0.0, summary.server_capacity - needed) * RENT_PER_UNIT)

# --- commands: "" on success or a message for the player ---------------------

static func _released(c, id):
	for p in c.products:
		if p.id == id and p.status == "released":
			return p
	return null

static func set_sale(c, _sim, id, key, value):
	var p = _released(c, id)
	if p == null:
		return "Only a released product can be sold this way."
	var s = sales(p)
	if key == "api":
		if not value in API_LEVELS:
			return "Unknown API price."
		if value != "off" and s.open:
			return "Others already host your open model; an API would not sell."
		s.api = value
		return ""
	if not key in ["free_tier", "ads", "ultra", "white_label"]:
		return "Unknown option."
	if key == "ads" and value and not s.free_tier:
		return "Ads need a free tier to show to."
	if key == "ultra" and value and p.quality < ULTRA_QUALITY:
		return "An Ultra plan needs quality %d." % int(ULTRA_QUALITY)
	s[key] = bool(value)
	if key == "free_tier" and not value:
		s.ads = false
	return ""

static func open_weights(c, _sim, id):
	var p = _released(c, id)
	if p == null:
		return "Only a released model can be opened."
	var s = sales(p)
	if s.open:
		return "These weights are already public."
	s.open = true
	s.api = "off"
	var reputation = c.marketing.reputation
	reputation.public_perception = min(100.0, reputation.public_perception + 8.0)
	reputation.technical_credibility = min(100.0, reputation.technical_credibility + 5.0)
	for rival in Rivals.active(c):
		var company = Rivals.state(c).companies[rival]
		if company.scores.has(p.category):
			company.health = max(0.0, company.health - 8.0)
	_note(c, "You released the weights of %s to everyone." % p.name)
	return ""

static func launch_venture(c, sim, id):
	var s = state(c)
	if s.ventures.has(id):
		return "That venture is already running."
	var reason = blocked_reason(c, sim, id)
	if reason != "":
		return reason
	var v = definition(sim, id)
	if not c.finance.spend("development", int(v.cost)):
		return "Launching costs $%d." % int(v.cost)
	var entry = {"since": c.day, "flop": false}
	if v.get("gamble", false):
		entry.flop = _rng(c, "gamble" + id).randf() < 0.5
		_note(c, "%s flopped with buyers." % v.name if entry.flop else "%s is a hit." % v.name)
	s.ventures[id] = entry
	var reputation = c.marketing.reputation
	reputation.public_perception = clamp(reputation.public_perception + v.get("perception", 0), 0.0, 100.0)
	for e in Staff.staff(c):
		e.morale = clamp(e.morale + v.get("morale", 0), 0.0, 100.0)
	_note(c, "Launched: %s." % v.name)
	return ""

static func close_venture(c, sim, id):
	if not state(c).ventures.has(id):
		return "That venture is not running."
	state(c).ventures.erase(id)
	_note(c, "Closed: %s." % definition(sim, id).name)
	return ""

static func set_rent(c, _sim, on):
	state(c).rent = bool(on)
	return ""
