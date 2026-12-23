extends Reference
# Versioned JSON saves with validation and one backup.

const Company = preload("res://Scripts/Companies/Company.gd")
const VERSION = 1
const MAX_NUMBER = 1000000000000.0

var path = "user://savegame.json"
var last_error = ""

func save(c):
	var data = {"version": VERSION, "name": c.name, "founder": c.founder,
		"difficulty": c.difficulty, "day": c.day, "reputation": c.reputation,
		"employees": c.employees, "cash": c.finance.cash,
		"month": c.finance.month, "total": c.finance.total,
		"research_points": c.research_points, "research_active": c.research_active,
		"consulting": c.consulting, "insolvent": c.insolvent,
		"cash_history": c.cash_history}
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
	for key in ["version", "day", "reputation", "cash", "research_points"]:
		if not _is_count(d.get(key)):
			return null
	if int(d.version) != VERSION or d.day > 100000:
		return null
	for key in ["name", "founder", "difficulty"]:
		if typeof(d.get(key)) != TYPE_STRING or d[key].empty():
			return null
	if not d.difficulty in ["easy", "normal", "hard"]:
		return null
	for key in ["research_active", "consulting", "insolvent"]:
		if typeof(d.get(key)) != TYPE_BOOL:
			return null
	if typeof(d.get("employees")) != TYPE_ARRAY or typeof(d.get("cash_history")) != TYPE_ARRAY:
		return null
	var c = Company.new()
	for e in d.employees:
		if typeof(e) != TYPE_DICTIONARY or typeof(e.get("name")) != TYPE_STRING \
				or typeof(e.get("role")) != TYPE_STRING or not _is_count(e.get("salary_per_day")):
			return null
		c.employees.append({"name": e.name, "role": e.role, "salary_per_day": int(e.salary_per_day)})
	for value in d.cash_history:
		if not _is_count(value):
			return null
		c.cash_history.append(int(value))
	for ledger in ["month", "total"]:
		if typeof(d.get(ledger)) != TYPE_DICTIONARY:
			return null
		for category in c.finance.CATEGORIES:
			if not _is_count(d[ledger].get(category)):
				return null
			c.finance.get(ledger)[category] = int(d[ledger][category])
	c.finance.cash = int(d.cash)
	for key in ["name", "founder", "difficulty", "research_active", "consulting", "insolvent"]:
		c.set(key, d[key])
	for key in ["day", "reputation", "research_points"]:
		c.set(key, int(d[key]))
	return c
