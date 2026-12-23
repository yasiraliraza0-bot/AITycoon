extends Reference
# Versioned JSON saves with validation and one backup.

const Company = preload("res://Scripts/Companies/Company.gd")
const VERSION = 3 # 1 Phase 1, 2 Phase 2 and office tiers
const TechData = preload("res://Scripts/Research/TechData.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const MAX_NUMBER = 1000000000000.0

var path = "user://savegame.json"
var last_error = ""

func save(c):
	var data = {"version": VERSION, "name": c.name, "founder": c.founder,
		"difficulty": c.difficulty, "day": c.day, "reputation": c.reputation,
		"employees": c.employees, "cash": c.finance.cash,
		"month": c.finance.month, "total": c.finance.total,
		"completed": c.completed, "projects": c.projects, "breakthroughs": c.breakthroughs,
		"research_log": c.research_log, "cloud": c.cloud,
		"consulting": c.consulting, "insolvent": c.insolvent,
		"cash_history": c.cash_history, "rooms": c.rooms, "upgrades": c.upgrades,
		"condition": c.condition, "candidates": c.candidates, "former": c.former,
		"next_id": c.next_id, "tier": c.tier, "batch": c.batch}
	var file = File.new()
	var error = file.open(path + ".tmp", File.WRITE)
	if error != OK:
		return _fail("Could not write the save file (error %d)." % error)
	file.store_string(to_json(data))
	file.close()
	var dir = Directory.new()
	# Keep the old backup if the current file is damaged.
	if _read(path) != null:
		dir.copy(path, path + ".bak")
		# Keep each older file once, so an upgrade can be undone.
		var old = int(_read(path).loaded_version)
		if old < VERSION and not File.new().file_exists("%s.v%d" % [path, old]):
			dir.copy(path, "%s.v%d" % [path, old])
	error = dir.rename(path + ".tmp", path)
	if error != OK:
		return _fail("Could not replace the save file (error %d)." % error)
	last_error = ""
	return true

# Returns a Company, or null with last_error set.
func load_company():
	var c = _read(path)
	if c == null:
		c = _read(path + ".bak")
	if c == null:
		last_error = "No readable save file. It is missing or damaged."
	return c

func has_save():
	return _read(path) != null or _read(path + ".bak") != null

func _fail(message):
	last_error = message
	push_error(message)
	return false

func _is_count(value):
	return typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 0 and value <= MAX_NUMBER and value == floor(value)

func _is_number(value):
	return typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 0 and value <= MAX_NUMBER

func _config():
	var file = File.new()
	file.open("res://Data/office.json", File.READ)
	var cfg = parse_json(file.get_as_text())
	file.close()
	file.open("res://Data/office_tiers.json", File.READ)
	cfg.tiers = parse_json(file.get_as_text()).tiers
	file.close()
	cfg.tech = TechData.load_data()
	return cfg

func _people(list, cfg):
	if typeof(list) != TYPE_ARRAY:
		return null
	var result = []
	for e in list:
		if typeof(e) != TYPE_DICTIONARY:
			return null
		for key in ["id", "salary_per_day", "experience", "skill", "teamwork", "low_days"]:
			if not _is_count(e.get(key)):
				return null
		for key in ["name", "role", "department", "status"]:
			if typeof(e.get(key)) != TYPE_STRING:
				return null
		if not _is_number(e.get("morale")) or not cfg.roles.has(e.role) or not cfg.departments.has(e.department):
			return null
		var person = e.duplicate()
		for key in ["id", "salary_per_day", "experience", "skill", "teamwork", "low_days"]:
			person[key] = int(person[key])
		result.append(person)
	return result

func _rooms(list, cfg):
	if typeof(list) != TYPE_ARRAY or list.size() != int(cfg.slots):
		return null
	var result = []
	for room in list:
		if room == null:
			result.append(null)
			continue
		if typeof(room) != TYPE_DICTIONARY or not cfg.rooms.has(room.get("type")) \
				or not _is_count(room.get("level")) or room.level < 1 or room.level > cfg.max_level \
				or typeof(room.get("items")) != TYPE_ARRAY or room.items.size() != int(cfg.tiles_by_level[int(room.level) - 1]):
			return null
		for item in room.items:
			if typeof(item) != TYPE_STRING or (item != "" and not cfg.items.has(item)):
				return null
		result.append({"type": room.type, "level": int(room.level), "items": room.items})
	return result

func _read(file_path):
	var file = File.new()
	if not file.file_exists(file_path) or file.open(file_path, File.READ) != OK:
		return null
	var text = file.get_as_text()
	file.close()
	if text.empty() or validate_json(text) != "":
		return null
	var d = parse_json(text)
	if typeof(d) != TYPE_DICTIONARY:
		return null
	for key in ["version", "day", "reputation", "cash"]:
		if not _is_count(d.get(key)):
			return null
	var version = int(d.version)
	if not version in [1, 2, VERSION] or d.day > 100000:
		return null
	for key in ["name", "founder", "difficulty"]:
		if typeof(d.get(key)) != TYPE_STRING or d[key].empty():
			return null
	if not d.difficulty in ["easy", "normal", "hard"]:
		return null
	for key in ["consulting", "insolvent"]:
		if typeof(d.get(key)) != TYPE_BOOL:
			return null
	if typeof(d.get("employees")) != TYPE_ARRAY or typeof(d.get("cash_history")) != TYPE_ARRAY:
		return null
	var c = Company.new()
	c.loaded_version = version
	var cfg = _config()
	if version == 1:
		if d.employees.empty() or typeof(d.employees[0]) != TYPE_DICTIONARY or not _is_count(d.employees[0].get("salary_per_day")):
			return null
		c.employees = [Staff.founder(d.founder, int(d.employees[0].salary_per_day))]
	else:
		c.employees = _people(d.employees, cfg)
		var candidates = _people(d.get("candidates"), cfg)
		var former = _people(d.get("former"), cfg)
		var rooms = _rooms(d.get("rooms"), cfg)
		if c.employees == null or candidates == null or former == null or rooms == null \
				or typeof(d.get("upgrades")) != TYPE_ARRAY or not _is_number(d.get("condition")) \
				or not _is_count(d.get("next_id")) or not _is_count(d.get("batch")):
			return null
		for key in d.upgrades:
			if typeof(key) != TYPE_STRING or not cfg.upgrades.has(key):
				return null
		c.candidates = candidates
		c.former = former
		c.rooms = rooms
		c.upgrades = d.upgrades
		c.condition = clamp(float(d.condition), 0.0, 100.0)
		c.next_id = int(d.next_id)
		c.batch = int(d.batch)
	for value in d.cash_history:
		if not _is_count(value):
			return null
		c.cash_history.append(int(value))
	for ledger in ["month", "total"]:
		if typeof(d.get(ledger)) != TYPE_DICTIONARY:
			return null
		for category in c.finance.CATEGORIES:
			# Older ledgers lack the newer categories.
			var value = d[ledger].get(category, 0 if version < VERSION else null)
			if not _is_count(value):
				return null
			c.finance.get(ledger)[category] = int(value)
	c.finance.cash = int(d.cash)
	for key in ["name", "founder", "difficulty", "consulting", "insolvent"]:
		c.set(key, d[key])
	for key in ["day", "reputation"]:
		c.set(key, int(d[key]))
	if version == 1:
		c.rooms = Office.starting_rooms(cfg)
		Staff.refresh_candidates(c, cfg)
	# Saves from before office tiers have no "tier" field.
	if d.has("tier"):
		if not _is_count(d.tier) or d.tier < 1 or d.tier > cfg.tiers.size():
			return null
		c.tier = int(d.tier)
	else:
		c.tier = Tiers.fitting(c, cfg)
	if version < VERSION:
		if not _migrate_research(c, d, cfg):
			return null
	elif not _read_research(c, d, cfg):
		return null
	return c

# The old single project becomes the "nn_foundations" technology.
func _migrate_research(c, d, cfg):
	if not _is_number(d.get("research_points")) or typeof(d.get("research_active")) != TYPE_BOOL:
		return false
	var t = cfg.tech.techs.nn_foundations
	var days = float(d.research_points) / 2.0
	if days >= t.research_duration:
		c.completed = ["nn_foundations"]
	elif days > 0 or d.research_active:
		c.projects["nn_foundations"] = {"progress": days, "paid": int(days * 150), "active": d.research_active,
			"boost": false, "rolled": false, "team": [0] if d.research_active else []}
	return true

func _read_research(c, d, cfg):
	if typeof(d.get("completed")) != TYPE_ARRAY or typeof(d.get("projects")) != TYPE_DICTIONARY \
			or typeof(d.get("breakthroughs")) != TYPE_ARRAY or typeof(d.get("research_log")) != TYPE_ARRAY \
			or not _is_count(d.get("cloud")):
		return false
	for id in d.completed:
		if not cfg.tech.techs.has(id) or id in c.completed:
			return false
		c.completed.append(id)
	for id in d.projects:
		var p = d.projects[id]
		if not cfg.tech.techs.has(id) or id in c.completed or typeof(p) != TYPE_DICTIONARY \
				or not _is_number(p.get("progress")) or not _is_count(p.get("paid")) or typeof(p.get("team")) != TYPE_ARRAY:
			return false
		for key in ["active", "boost", "rolled"]:
			if typeof(p.get(key)) != TYPE_BOOL:
				return false
		var team = []
		for member in p.team:
			if not _is_count(member) or Staff.find(c.employees, int(member)) == null:
				return false
			team.append(int(member))
		c.projects[id] = {"progress": float(p.progress), "paid": int(p.paid), "active": p.active,
			"boost": p.boost, "rolled": p.rolled, "team": team}
	for b in d.breakthroughs:
		if typeof(b) != TYPE_DICTIONARY or not b.get("kind") in ["speed", "efficiency", "accuracy"] \
				or not cfg.tech.techs.has(b.get("tech")) or not _is_count(b.get("day")):
			return false
		c.breakthroughs.append({"tech": b.tech, "kind": b.kind, "day": int(b.day)})
	for entry in d.research_log:
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("text")) != TYPE_STRING or not _is_count(entry.get("day")):
			return false
		c.research_log.append({"day": int(entry.day), "text": entry.text})
	c.cloud = int(d.cloud)
	return true
