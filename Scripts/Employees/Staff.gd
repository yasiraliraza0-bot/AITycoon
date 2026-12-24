extends Reference
# Employee rules: candidates, hiring, productivity, morale, growth and effects.
# The founder is employee 0 and provides the base research speed.

const Office = preload("res://Scripts/Office/Office.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const HIRING_DAYS = 20
const SEVERANCE_DAYS = 10
const SEARCH_COST = 500

static func founder(name, salary):
	return {"id": 0, "name": name, "role": "ai_researcher", "salary_per_day": salary,
		"experience": 0, "skill": 60, "teamwork": 60, "morale": 80.0,
		"department": "research", "status": "employed", "low_days": 0}

static func staff(c):
	var list = []
	for e in c.employees:
		if e.id != 0:
			list.append(e)
	return list

static func find(list, id):
	for e in list:
		if e.id == id:
			return e
	return null

static func refresh_candidates(c, cfg):
	var rng = RandomNumberGenerator.new()
	c.batch += 1
	rng.seed = hash("%s|%s|%d" % [c.name, c.founder, c.batch])
	var keys = cfg.roles.keys()
	c.candidates = []
	for i in 4 + int(max(0, Office.level_of(c, "reception") - 1)):
		# Rotate so every role appears within a few searches.
		var role = keys[(c.batch * 4 + i) % keys.size()]
		var skill = rng.randi_range(30, 75)
		var years = rng.randi_range(0, 8)
		c.candidates.append({"id": c.next_id,
			"name": "%s %s" % [cfg.first_names[rng.randi() % cfg.first_names.size()], cfg.last_names[rng.randi() % cfg.last_names.size()]],
			"role": role, "salary_per_day": int(cfg.roles[role].salary * (0.6 + skill / 125.0 + years * 0.02)),
			"experience": years * 365, "skill": skill, "teamwork": rng.randi_range(30, 90),
			"morale": 70.0, "department": cfg.roles[role].department, "status": "candidate", "low_days": 0})
		c.next_id += 1

static func search(c, cfg):
	if not c.finance.spend("hiring", SEARCH_COST):
		return "Not enough cash."
	refresh_candidates(c, cfg)
	return ""

static func hire(c, cfg, id):
	var e = find(c.candidates, id)
	if e == null:
		return "That candidate is no longer available."
	if staff(c).size() >= int(Tiers.current(c, cfg).staff):
		return "This office is full. Move to a bigger one."
	if staff(c).size() >= Office.seats(c, cfg).size():
		return "No free desk. Add one on the office floor."
	if not c.finance.spend("hiring", e.salary_per_day * HIRING_DAYS):
		return "Not enough cash for the hiring fee."
	c.candidates.erase(e)
	e.status = "employed"
	c.employees.append(e)
	return ""

static func fire(c, _cfg, id):
	var e = find(c.employees, id)
	if e == null or id == 0:
		return "This person cannot be dismissed."
	if not c.finance.spend("hiring", e.salary_per_day * SEVERANCE_DAYS):
		return "Not enough cash for severance pay."
	_leave(c, e, "dismissed")
	for other in staff(c):
		other.morale = max(0.0, other.morale - 5)
	return ""

static func _leave(c, e, status):
	c.employees.erase(e)
	e.status = status
	c.former.append(e)
	for p in c.products:
		p.assigned.erase(e.id)
	# A departing researcher must not remain on a project or block another hire.
	for id in c.projects:
		c.projects[id].team.erase(e.id)

static func give_raise(c, _cfg, id):
	var e = find(c.employees, id)
	if e == null or id == 0:
		return "No raise is possible."
	e.salary_per_day = int(ceil(e.salary_per_day * 1.1))
	e.morale = min(100.0, e.morale + 8)
	return ""

static func assign(c, cfg, id, department):
	var e = find(c.employees, id)
	if e == null or id == 0 or not department in cfg.departments:
		return "That assignment is not possible."
	e.department = department
	return ""

# id -> seat. People sit in their department's room when a seat is free there.
static func seating(c, cfg):
	var free = Office.seats(c, cfg)
	var result = {}
	var waiting = []
	for e in staff(c):
		var home = cfg.departments[e.department].room
		var chosen = null
		for seat in free:
			if seat.room == home:
				chosen = seat
				break
		if chosen == null:
			waiting.append(e)
		else:
			free.erase(chosen)
			result[e.id] = chosen
	for e in waiting:
		if not free.empty():
			result[e.id] = free.pop_front()
	return result

# 1.0 is an average, settled employee. Without a desk nobody produces anything.
static func productivity(c, cfg, e, seats_by_id):
	if not seats_by_id.has(e.id):
		return 0.0
	var seat = seats_by_id[e.id]
	var value = (0.5 + e.skill / 100.0) * (1.0 + min(e.experience / 365.0, 10.0) * 0.03)
	value *= 0.6 + e.morale / 175.0
	value *= 0.7 + c.condition * 0.003
	if seat.workstation:
		value *= 1.1
	if seat.room == cfg.departments[e.department].room:
		value *= 1.1
	if "internet" in c.upgrades:
		value *= 1.05
	value *= 1.0 + Tiers.current(c, cfg).bonus / 100.0
	if e.department != cfg.roles[e.role].department:
		value *= 0.5 # working outside their profession
	return value

# Totals used by the simulation now, and by research and products later.
static func effects(c, cfg):
	var total = {"research": 0.0, "development": 0.0, "infrastructure": 0.0,
		"awareness": 0.0, "sales": 0.0, "savings": 0.0, "support": 0.0}
	var seats_by_id = seating(c, cfg)
	for e in staff(c):
		var p = productivity(c, cfg, e, seats_by_id)
		var role = cfg.roles[e.role].effects
		for key in role:
			total[key] += role[key] * p
	var racks = Office.count(c, "rack", 4)
	total.research += racks * 0.08 * (1.0 + total.infrastructure) + Office.count(c, "whiteboard", 3) * 0.03
	total.savings = min(total.savings, 0.3)
	total.support = min(total.support, 12.0)
	return total

static func morale_target(c, cfg, e, support):
	var target = 55.0 + e.teamwork / 10.0 + support
	target += Office.count(c, "coffee", 2) * 4 + Office.count(c, "plant", 5)
	if Office.level_of(c, "executive") > 0:
		target += 4
	if "climate" in c.upgrades:
		target += 5
	var market = cfg.roles[e.role].salary * (0.6 + e.skill / 125.0 + min(e.experience / 365.0, 10.0) * 0.02)
	target += clamp((e.salary_per_day / market - 1.0) * 60.0, -30.0, 15.0)
	target -= (100.0 - c.condition) * 0.4
	return clamp(target, 0.0, 100.0)

static func advance_day(c, cfg):
	var people = staff(c)
	if not people.empty():
		var wear = 0.15 + 0.02 * people.size()
		if "climate" in c.upgrades:
			wear *= 0.5
		c.condition = max(0.0, c.condition - wear)
	var support = effects(c, cfg).support
	var every = 15 if Office.count(c, "table") > 0 else 30
	for e in people:
		var target = morale_target(c, cfg, e, support)
		e.morale += clamp(target - e.morale, -1.0, 1.0)
		e.experience += 1
		if c.day % every == 0 and e.skill < 95:
			e.skill += 1
		e.low_days = e.low_days + 1 if e.morale < 25 else 0
		if e.low_days >= 30:
			_leave(c, e, "resigned")
