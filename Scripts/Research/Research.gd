extends Reference
# Research rules. Commands return "" on success or a message for the player.
# Progress is measured in days of work by a settled minimum team.

const Staff = preload("res://Scripts/Employees/Staff.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

const ROLE_WEIGHT = {"ai_researcher": 1.0, "research_scientist": 1.0, "nlp_researcher": 0.9, "cv_engineer": 0.9,
	"ml_engineer": 0.8, "data_scientist": 0.8, "infrastructure": 0.6}
# Branches each specialist is strong in. Others are generalists.
const SPECIALTY = {"research_scientist": ["adv", "nn", "safe"], "nlp_researcher": ["nlp", "tf", "gen"],
	"cv_engineer": ["cv", "rob"], "ml_engineer": ["ml", "nn"], "data_scientist": ["ml", "safe"], "infrastructure": ["infra"]}
const FUNDING = {50: 0.6, 100: 1.0, 150: 1.2} # percent of normal spend -> speed
const EVENTS_PATH = "res://Data/research_events.json"
const EVENT_EVERY = 45 # worked days
const TEAM_WEIGHTS = [1.0, 0.8, 0.65, 0.5, 0.4, 0.3, 0.2]
const EXTRA_MEMBERS = 2
const MAX_SPEED = 2.0
const CLOUD_STEP = 10
const CLOUD_PRICE = 6 # per unit per day
const BASE_CLOUD_LIMIT = 20

# completed, available, active, paused, waiting (date) or locked.
static func status(c, cfg, id):
	if id in c.completed:
		return "completed"
	if c.projects.has(id):
		return "active" if c.projects[id].active else "paused"
	for need in cfg.tech.techs[id].prerequisites:
		if not need in c.completed:
			return "locked"
	if Calendar.date_of(c.day).year < cfg.tech.techs[id].release_year:
		return "waiting"
	return "available"

static func specialty(role, category):
	if not SPECIALTY.has(role):
		return 1.0
	return 1.25 if category in SPECIALTY[role] else 0.85

static func events():
	var file = File.new()
	if file.open(EVENTS_PATH, File.READ) != OK:
		return []
	var data = parse_json(file.get_as_text())
	file.close()
	return data.events if typeof(data) == TYPE_DICTIONARY else []

static func researchers(c):
	var list = []
	for e in c.employees:
		if ROLE_WEIGHT.has(e.role):
			list.append(e)
	return list

static func project_of(c, employee_id):
	for id in c.projects:
		if employee_id in c.projects[id].team:
			return id
	return ""

# Research output of one person. The founder counts as an average researcher.
static func power(c, cfg, e, seats):
	for product in c.products:
		if e.id in product.assigned and (product.status == "development" or product.update != ""):
			return 0.0 # already working on a product; one person cannot do both
	if e.id == 0:
		return 0.5 if c.consulting else 1.0
	return Staff.productivity(c, cfg, e, seats) * ROLE_WEIGHT[e.role]

static func lab_bonus(c):
	return 1.0 + 0.12 * Office.level_of(c, "lab") + 0.03 * Office.count(c, "whiteboard", 3)

static func capacity(c, cfg, include_cloud = true, sim = null):
	var tech_capacity = TechEffects.totals(c, cfg).compute_capacity
	if sim != null:
		var total = Infrastructure.total_capacity(c, sim.hardware) + tech_capacity
		if not include_cloud:
			var cloud = Infrastructure.summary(c, sim.hardware, 0.0)
			total -= float(cloud.contract_capacity) + float(cloud.payg_limit)
		return max(0.0, total)
	# Compatibility fallback for isolated legacy tests/tools without a Simulation.
	var total = 4.0 + Office.count(c, "workstation", 30)
	total += Office.count(c, "rack", 4) * 10.0 * (1.0 + Staff.effects(c, cfg).infrastructure)
	return total + tech_capacity + (c.cloud if include_cloud else 0)

static func need(c, cfg, id):
	return cfg.tech.techs[id].compute_requirement * (1.0 - TechEffects.totals(c, cfg).compute_efficiency)

# Team members who can actually work today.
static func working_members(c, cfg, id, seats):
	var count = 0
	for member in c.projects[id].team:
		var e = Staff.find(c.employees, member)
		if e != null and power(c, cfg, e, seats) > 0.0:
			count += 1
	return count

static func usage(c, cfg):
	var total = 0.0
	var seats = Staff.seating(c, cfg)
	for id in c.projects:
		var project = c.projects[id]
		if not project.active or project.delay > 0:
			continue
		var required = int(cfg.tech.techs[id].required_researchers)
		if working_members(c, cfg, id, seats) < required:
			continue
		total += need(c, cfg, id)
	return total

# Data, experiment and equipment spending for this much work.
static func day_cost(c, cfg, id, work, sim = null):
	var t = cfg.tech.techs[id]
	var events_factor = sim.news.research_multiplier(c.day) if sim != null else 1.0
	return int(ceil(float(t.research_cost) * work / float(t.research_duration) * c.projects[id].funding / 100.0 * (1.0 - c.discounts.get(id, 0.0)) * events_factor - 0.0001))

# Predict today's research spending using the same speed calculation as the daily tick.
static func estimated_daily_cost(c, cfg, sim):
	var total = 0
	# Existing v1-v4 companies may still have the founder-only starter project.
	if c.research_active and c.projects.empty() and not ("nn_foundations" in c.completed):
		total += int(ceil(150.0 * sim.news.research_multiplier(c.day)))
	for id in c.projects:
		if not c.projects[id].active:
			continue
		var t = cfg.tech.techs[id]
		var work = min(speed(c, cfg, id, true, sim), float(t.research_duration) - float(c.projects[id].progress))
		if work > 0.0:
			total += day_cost(c, cfg, id, work, sim)
	return total

static func cloud_limit(c, cfg, sim = null):
	var limit = BASE_CLOUD_LIMIT + int(TechEffects.totals(c, cfg).cloud_limit)
	if sim != null:
		limit = min(limit, int(sim.hardware.cloud.payg.max_units))
	return limit

static func cloud_cost(c, cfg, sim = null):
	if sim != null:
		var demand = sim.compute_demand(c)
		var costs = Infrastructure.operating_costs(c, sim.hardware, demand)
		return int(round(float(costs.cloud_payg) * (1.0 - TechEffects.totals(c, cfg).cloud_discount)))
	return int(round(c.cloud * CLOUD_PRICE * (1.0 - TechEffects.totals(c, cfg).cloud_discount)))

static func average_skill(c, team):
	var total = 0.0
	for id in team:
		var e = Staff.find(c.employees, id)
		total += e.skill
	return total / max(1, team.size())

# Days of progress per day. Zero when the team is too small.
static func speed(c, cfg, id, cloud_on = true, sim = null):
	var t = cfg.tech.techs[id]
	var p = c.projects[id]
	var seats = Staff.seating(c, cfg)
	if working_members(c, cfg, id, seats) < t.required_researchers or p.delay > 0:
		return 0.0
	var powers = []
	for member in p.team:
		var person = Staff.find(c.employees, member)
		powers.append(power(c, cfg, person, seats) * specialty(person.role, t.category))
	powers.sort()
	powers.invert()
	var team = 0.0
	var reference = 0.0
	for i in powers.size():
		team += powers[i] * TEAM_WEIGHTS[min(i, TEAM_WEIGHTS.size() - 1)]
	for i in int(t.required_researchers):
		reference += TEAM_WEIGHTS[i]
	var value = team / reference * lab_bonus(c) * (1.0 + TechEffects.totals(c, cfg).research_speed) * Facility.research_factor(c)
	var used = sim.compute_demand(c) if sim != null else usage(c, cfg)
	if not p.active:
		used += need(c, cfg, id)
	if used > 0:
		var available = capacity(c, cfg, cloud_on, sim)
		value *= min(1.0, available / used)
	if average_skill(c, p.team) < 30 + t.difficulty * 7:
		value *= 0.7 # hard problem, inexperienced team
	value *= FUNDING[int(p.funding)]
	return min(value, MAX_SPEED)

static func start(c, cfg, id):
	if status(c, cfg, id) != "available":
		return "That research cannot start yet."
	var team = []
	var seats = Staff.seating(c, cfg)
	var people = researchers(c)
	# Specialists first.
	var ordered = []
	for wanted in [1.25, 1.0, 0.85]:
		for e in people:
			if specialty(e.role, cfg.tech.techs[id].category) == wanted:
				ordered.append(e)
	for e in ordered:
		if team.size() < cfg.tech.techs[id].required_researchers and project_of(c, e.id) == "" and power(c, cfg, e, seats) > 0:
			team.append(e.id)
	c.projects[id] = {"progress": 0.0, "paid": 0, "active": true, "funding": 100, "days": 0, "delay": 0, "name": "", "rolled": false, "team": team}
	_log(c, "Started " + cfg.tech.techs[id].name)
	return ""

static func project_name(c, cfg, id):
	var custom = str(c.projects[id].get("name", "")) if c.projects.has(id) else ""
	return custom if custom != "" else cfg.tech.techs[id].name

static func rename(c, _cfg, id, text):
	if not c.projects.has(id):
		return "No such project."
	var clean = str(text).strip_edges()
	if clean.length() > 40:
		return "Use at most 40 characters."
	c.projects[id]["name"] = clean # empty restores the technology's name
	return ""

static func pause(c, _cfg, id):
	if not c.projects.has(id):
		return "No such project."
	c.projects[id].active = false
	c.projects[id].team = [] # frees the people for other work
	return ""

static func resume(c, _cfg, id):
	if not c.projects.has(id) or c.projects[id].active:
		return "That project is not paused."
	c.projects[id].active = true
	return ""

static func cancel(c, cfg, id):
	if not c.projects.has(id):
		return "No such project."
	c.projects.erase(id)
	_log(c, "Cancelled " + cfg.tech.techs[id].name)
	return ""

static func assign(c, cfg, id, member):
	var e = Staff.find(c.employees, member)
	if not c.projects.has(id) or e == null or not ROLE_WEIGHT.has(e.role):
		return "Only researchers, data scientists and ML engineers can join."
	var team = c.projects[id].team
	for product in c.products:
		if member in product.assigned and (product.status == "development" or product.update != ""):
			return "That employee is already assigned to active product work."
	if member in team:
		return ""
	if team.size() >= cfg.tech.techs[id].required_researchers + EXTRA_MEMBERS:
		return "The team is full."
	var other = project_of(c, member)
	if other != "":
		c.projects[other].team.erase(member)
	team.append(member)
	return ""

static func unassign(c, _cfg, id, member):
	if c.projects.has(id):
		c.projects[id].team.erase(member)
	return ""

static func fund(c, _cfg, id, level):
	if not c.projects.has(id) or not FUNDING.has(int(level)):
		return "Choose a valid funding level."
	c.projects[id].funding = int(level)
	return ""

static func rent_cloud(c, cfg, change, sim = null):
	var next = c.cloud_payg_units + change
	var limit = cloud_limit(c, cfg, sim)
	# The same units can be rented on the Infrastructure page, so releasing must always work.
	if next < 0 or (change > 0 and next > limit):
		return "Cloud capacity must be between 0 and %d." % limit
	if sim != null:
		return Infrastructure.set_cloud_payg(c, sim.hardware, int(next))
	c.cloud = int(next)
	c.cloud_payg_units = int(next)
	return ""

static func chance(c, cfg, id):
	var p = c.projects[id]
	var value = 0.05 + (average_skill(c, p.team) - 50) / 400.0 + 0.01 * cfg.tech.techs[id].difficulty
	return clamp(value + {50: -0.03, 100: 0.0, 150: 0.08}[int(p.funding)], 0.0, 0.3)

# One roll per project at half way. Seeded, so reloading cannot change it.
static func _breakthrough(c, cfg, id):
	var p = c.projects[id]
	p.rolled = true
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%s" % [c.name, c.founder, id])
	if rng.randf() >= chance(c, cfg, id):
		return
	var kinds = ["speed", "efficiency", "accuracy"]
	var kind = kinds[rng.randi() % kinds.size()]
	var t = cfg.tech.techs[id]
	if kind == "speed":
		p.progress = min(t.research_duration, p.progress + 0.25 * t.research_duration)
	elif kind == "accuracy":
		c.reputation += 3
	c.breakthroughs.append({"tech": id, "kind": kind, "day": c.day})
	_log(c, "Breakthrough during %s: %s" % [t.name, {"speed": "faster training technique", "efficiency": "leaner models, 5% less compute", "accuracy": "better accuracy, +3 reputation and +5% consulting"}[kind]])

static func _log(c, text):
	c.research_log.append({"day": c.day, "text": text})
	if c.research_log.size() > 100:
		c.research_log.pop_front()

# One seeded roll per 45 worked days. Skilled teams meet more good luck.
static func _event(c, cfg, id):
	var p = c.projects[id]
	var t = cfg.tech.techs[id]
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%s|%d" % [c.name, c.founder, id, p.days])
	if rng.randf() > 0.55:
		return
	var skill = clamp(average_skill(c, p.team), 25.0, 95.0)
	var good = rng.randf() < skill / (skill + 50.0)
	var pool = []
	for event in events():
		if event.good == good:
			pool.append(event)
	if not pool.empty():
		apply_event(c, cfg, id, pool[rng.randi() % pool.size()], rng.randi())

static func apply_event(c, cfg, id, event, pick = 0):
	var p = c.projects[id]
	var t = cfg.tech.techs[id]
	var detail = ""
	if event.has("progress"):
		p.progress = clamp(p.progress + event.progress * t.research_duration, 0.0, t.research_duration - 0.5)
	if event.has("delay"):
		p.delay = int(event.delay)
	if event.has("repair"):
		var bill = int(t.research_cost * event.repair)
		if c.finance.spend("research", bill):
			detail = ", repaired for $%d" % bill
		else:
			p.delay = 15
			detail = ", no cash to repair: 15 days lost"
	if event.has("skill") and not p.team.empty():
		var e = Staff.find(c.employees, p.team[pick % p.team.size()])
		e.skill = int(min(95, e.skill + event.skill))
	if event.has("reputation"):
		c.reputation = int(max(0, c.reputation + event.reputation))
	if event.has("discount"):
		for other in cfg.tech.order:
			if id in cfg.tech.techs[other].prerequisites and not other in c.completed and not c.projects.has(other):
				c.discounts[other] = event.discount
				detail = ": " + cfg.tech.techs[other].name
				break
	_log(c, "%s (%s)%s" % [event.text, t.name, detail])

static func advance_day(c, cfg, sim = null):
	for id in c.projects:
		if c.projects[id].active and c.projects[id].delay > 0:
			c.projects[id].delay -= 1
	# Backward compatibility for old saves and systems that still toggle the
	# original founder-only starter research fields.
	if c.research_active and c.projects.empty() and not ("nn_foundations" in c.completed):
		var legacy_multiplier = sim.news.research_multiplier(c.day) if sim != null else 1.0
		var legacy_cost = int(ceil(150.0 * legacy_multiplier))
		var legacy_paid = c.finance.spend("research", legacy_cost)
		if legacy_paid:
			var legacy_speed = sim.research_speed(c) if sim != null else 1.0
			c.research_points += max(0.0, legacy_speed) * 2.0
			if sim != null and c.research_points >= sim.research_required():
				c.completed.append("nn_foundations")
				c.reputation += int(cfg.tech.techs.nn_foundations.effects.get("reputation", 0))
				c.research_active = false
		return 10.0 if legacy_paid else 0.0
	var cloud_on = true
	var used_compute = 0.0
	var speeds = {}
	for id in c.projects:
		# People who left the company drop out of teams.
		var team = []
		for member in c.projects[id].team:
			if Staff.find(c.employees, member) != null:
				team.append(member)
		c.projects[id].team = team
	for id in c.projects:
		if c.projects[id].active:
			speeds[id] = speed(c, cfg, id, cloud_on, sim)
	for id in speeds:
		var t = cfg.tech.techs[id]
		var p = c.projects[id]
		var work = min(speeds[id], t.research_duration - p.progress)
		if work <= 0:
			continue
		var cost = day_cost(c, cfg, id, work, sim)
		if not c.finance.spend("research", cost):
			continue # waits without creating debt
		used_compute += need(c, cfg, id)
		p.paid += cost
		p.days += 1
		if p.days % EVENT_EVERY == 0:
			_event(c, cfg, id)
		p.progress += work
		for member in p.team:
			var e = Staff.find(c.employees, member)
			if member != 0:
				e.experience += 1
				if c.day % 45 == 0 and e.skill < 95:
					e.skill += 1
		if not p.rolled and p.progress >= t.research_duration * 0.5:
			_breakthrough(c, cfg, id)
		if p.progress >= t.research_duration - 0.001:
			c.projects.erase(id)
			c.completed.append(id)
			c.reputation += int(t.effects.get("reputation", 0))
			_log(c, "Completed " + t.name)
	return used_compute
