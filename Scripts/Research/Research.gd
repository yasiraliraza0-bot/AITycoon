extends Reference
# Research rules. Commands return "" on success or a message for the player.
# Progress is measured in days of work by a settled minimum team.

const Staff = preload("res://Scripts/Employees/Staff.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const ROLE_WEIGHT = {"ai_researcher": 1.0, "data_scientist": 0.8, "ml_engineer": 0.7}
const TEAM_WEIGHTS = [1.0, 0.8, 0.65, 0.5, 0.4, 0.3, 0.2]
const EXTRA_MEMBERS = 2
const MAX_SPEED = 2.0
const CLOUD_STEP = 10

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
	if _on_product_work(c, e.id):
		return 0.0 # one person cannot do two jobs at once
	if e.id == 0:
		return 0.5 if c.consulting else 1.0
	return Staff.productivity(c, cfg, e, seats) * ROLE_WEIGHT[e.role]

static func lab_bonus(c):
	return 1.0 + 0.12 * Office.level_of(c, "lab") + 0.03 * Office.count(c, "whiteboard", 3)

static func _on_product_work(c, id):
	for p in c.products:
		if id in p.assigned and (p.status == "development" or p.update != ""):
			return true
	return false

static func capacity(c, cfg):
	return Infrastructure.total_capacity(c, cfg.hardware)

# Research compute for one technology, after efficiency research.
static func need(c, cfg, id):
	return cfg.tech.techs[id].compute_requirement * (1.0 - TechEffects.totals(c, cfg).compute_efficiency)

# Whether a project's team can actually work today.
static func _staffed(c, cfg, id, seats):
	var working = 0
	for member in c.projects[id].team:
		var e = Staff.find(c.employees, member)
		if e != null and power(c, cfg, e, seats) > 0:
			working += 1
	return working >= cfg.tech.techs[id].required_researchers

# Only staffed, funded, active projects occupy computers.
static func usage(c, cfg):
	var total = 0.0
	var seats = Staff.seating(c, cfg)
	for id in c.projects:
		if c.projects[id].active and not c.unfunded.has(id) and _staffed(c, cfg, id, seats):
			total += need(c, cfg, id)
	return total

static func total_demand(c, cfg):
	return usage(c, cfg) + float(Products.compute_demand(c, cfg)) + float(c.extra_compute_demand)

# Main's infrastructure rule. Idle baseline capacity alone gives no bonus.
static func compute_factor(c, cfg, demand):
	if demand <= 0:
		return 1.0
	if capacity(c, cfg) >= demand:
		demand = max(demand, float(cfg.hardware.baseline_compute))
	return Infrastructure.research_compute_factor(c, cfg.hardware, demand)

static func company_speed(c, cfg, extra_demand = 0.0):
	var racks = Office.count(c, "rack", 4) * 0.08 * (1.0 + Staff.effects(c, cfg).infrastructure)
	return (1.0 + TechEffects.totals(c, cfg).research_speed) * (1.0 + racks) \
			* compute_factor(c, cfg, total_demand(c, cfg) + extra_demand)

static func cloud_limit(c, cfg):
	return Infrastructure.payg_max(c, cfg.hardware)

static func cloud_cost(c, cfg):
	return int(Infrastructure.summary(c, cfg.hardware, total_demand(c, cfg)).payg_cost)

static func day_cost(c, cfg, id, work):
	var t = cfg.tech.techs[id]
	var cost = t.research_cost * work / t.research_duration * (1.5 if c.projects[id].boost else 1.0)
	return int(ceil(cost * cfg.news.research_multiplier(c.day) - 0.0001))

static func daily_cost(c, cfg):
	var total = 0
	for id in c.projects:
		if c.projects[id].active:
			var work = min(speed(c, cfg, id), cfg.tech.techs[id].research_duration - c.projects[id].progress)
			total += day_cost(c, cfg, id, work)
	return total

# Before bills go out: leave out projects today's cash cannot cover, so no cloud is billed for them.
static func prepare_day(c, cfg, cash, costs):
	c.unfunded = {}
	for amount in costs.values():
		cash -= amount
	for id in c.projects:
		if not c.projects[id].active:
			continue
		var work = min(speed(c, cfg, id), cfg.tech.techs[id].research_duration - c.projects[id].progress)
		var cost = day_cost(c, cfg, id, work)
		if cost > cash:
			c.unfunded[id] = true
		else:
			cash -= cost

static func average_skill(c, team):
	var total = 0.0
	for id in team:
		var e = Staff.find(c.employees, id)
		total += e.skill
	return total / max(1, team.size())

# Days of progress per day. Zero when the team is too small.
static func speed(c, cfg, id):
	var t = cfg.tech.techs[id]
	var p = c.projects[id]
	var seats = Staff.seating(c, cfg)
	if not _staffed(c, cfg, id, seats):
		return 0.0
	var powers = []
	for member in p.team:
		powers.append(power(c, cfg, Staff.find(c.employees, member), seats))
	powers.sort()
	powers.invert()
	var team = 0.0
	var reference = 0.0
	for i in powers.size():
		team += powers[i] * TEAM_WEIGHTS[min(i, TEAM_WEIGHTS.size() - 1)]
	for i in int(t.required_researchers):
		reference += TEAM_WEIGHTS[i]
	# A paused or unfunded project is not in today's demand yet.
	var extra = need(c, cfg, id) if not p.active or c.unfunded.has(id) else 0.0
	var value = team / reference * lab_bonus(c) * company_speed(c, cfg, extra)
	if average_skill(c, p.team) < 30 + t.difficulty * 7:
		value *= 0.7 # hard problem, inexperienced team
	if p.boost:
		value *= 1.2
	return min(value, MAX_SPEED)

static func start(c, cfg, id):
	if status(c, cfg, id) != "available":
		return "That research cannot start yet."
	var team = []
	var seats = Staff.seating(c, cfg)
	for e in researchers(c):
		if team.size() < cfg.tech.techs[id].required_researchers and project_of(c, e.id) == "" and power(c, cfg, e, seats) > 0:
			team.append(e.id)
	c.projects[id] = {"progress": 0.0, "paid": 0, "active": true, "boost": false, "rolled": false, "team": team}
	_log(c, "Started " + cfg.tech.techs[id].name)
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

static func boost(c, _cfg, id):
	if not c.projects.has(id):
		return "No such project."
	c.projects[id].boost = not c.projects[id].boost
	return ""

# The Research page rents the same pay-as-you-go units as the Infrastructure page.
static func rent_cloud(c, cfg, change):
	return Infrastructure.set_cloud_payg(c, cfg.hardware, c.cloud_payg_units + change)

static func chance(c, cfg, id):
	var p = c.projects[id]
	var value = 0.05 + (average_skill(c, p.team) - 50) / 400.0 + 0.01 * cfg.tech.techs[id].difficulty
	return clamp(value + (0.08 if p.boost else 0.0), 0.0, 0.3)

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

static func advance_day(c, cfg):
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
			if not c.unfunded.has(id):
				speeds[id] = speed(c, cfg, id)
	for id in speeds:
		var t = cfg.tech.techs[id]
		var p = c.projects[id]
		var work = min(speeds[id], t.research_duration - p.progress)
		if work <= 0:
			continue
		var cost = day_cost(c, cfg, id, work)
		if not c.finance.spend("research", cost):
			continue # waits without creating debt
		p.paid += cost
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
