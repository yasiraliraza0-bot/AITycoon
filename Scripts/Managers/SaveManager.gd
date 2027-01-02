extends Reference
# Versioned JSON saves with validation and one backup.

const Company = preload("res://Scripts/Companies/Company.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Training = preload("res://Scripts/Products/Training.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const TechData = preload("res://Scripts/Research/TechData.gd")
const VERSION = 5 # Version 5 adds the model architecture graph and asset-resale ledger.
const MAX_NUMBER = 1000000000000.0
const INFRASTRUCTURE_KEYS = ["components", "servers", "racks", "data_centers",
	"cloud_payg_units", "cloud_contracts", "next_infra_id"]

var path = "user://savegame.json"
var last_error = ""

func save(c):
	var data = {"version": VERSION, "name": c.name, "founder": c.founder,
		"difficulty": c.difficulty, "day": c.day, "reputation": c.reputation,
		"employees": c.employees, "cash": c.finance.cash,
		"month": c.finance.month, "total": c.finance.total,
		"research_points": c.research_points, "research_active": c.research_active,
		"consulting": c.consulting, "insolvent": c.insolvent,
		"cash_history": c.cash_history, "rooms": c.rooms, "upgrades": c.upgrades,
		"condition": c.condition, "candidates": c.candidates, "former": c.former,
		"next_id": c.next_id, "tier": c.tier, "batch": c.batch,
		"products": c.products, "marketing": c.marketing,
		"completed": c.completed, "projects": c.projects, "breakthroughs": c.breakthroughs,
		"research_log": c.research_log, "discounts": c.discounts, "cloud": c.cloud,
		"pipeline": c.pipeline, "rivals": c.rivals, "board": c.board, "law": c.law, "business": c.business, "facility": c.facility}
	data.merge(Infrastructure.save_data(c), true)
	var file = File.new()
	var error = file.open(path + ".tmp", File.WRITE)
	if error != OK:
		return _fail("Could not write the save file (error %d)." % error)
	file.store_string(to_json(data))
	file.close()
	var dir = Directory.new()
	# Keep the old backup if the current file is damaged.
	var previous = _read(path)
	if previous != null:
		dir.copy(path, path + ".bak")
		# Keep each older format once, so upgrading can be undone.
		var keep = "%s.v%d" % [path, previous.loaded_version]
		if previous.loaded_version < VERSION and not File.new().file_exists(keep):
			dir.copy(path, keep)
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

var _cfg = null
var _hw = null

# Definitions are parsed once, not on every read.
func _config():
	if _cfg != null:
		return _cfg
	var file = File.new()
	file.open("res://Data/office.json", File.READ)
	var cfg = parse_json(file.get_as_text())
	file.close()
	file.open("res://Data/office_tiers.json", File.READ)
	cfg.tiers = parse_json(file.get_as_text()).tiers
	file.close()
	file.open("res://Data/Products/categories.json", File.READ)
	cfg.products = parse_json(file.get_as_text())
	file.close()
	cfg.tech = TechData.load_data()
	_cfg = cfg
	return cfg

func _hardware_config():
	if _hw != null:
		return _hw
	var file = File.new()
	if file.open("res://Data/hardware.json", File.READ) != OK:
		push_error("Cannot open Data/hardware.json for save validation.")
		return {}
	var hw = parse_json(file.get_as_text())
	file.close()
	if typeof(hw) != TYPE_DICTIONARY:
		return {}
	_hw = hw
	return hw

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
			if item != "" and not room.type in cfg.items[item].rooms:
				return null
		result.append({"type": room.type, "level": int(room.level), "items": room.items})
	return result

func _products(list, pcfg, employees):
	if typeof(list) != TYPE_ARRAY or list.size() > int(pcfg.products.max_products):
		return null
	var ids = {}
	for e in employees:
		ids[int(e.id)] = true
	var result = []
	for p in list:
		if typeof(p) != TYPE_DICTIONARY:
			return null
		if typeof(p.get("name")) != TYPE_STRING or p.name.empty() or p.name.length() > 40:
			return null
		if not pcfg.products.categories.has(p.get("category")):
			return null
		if not (p.get("status") in Products.STATUS):
			return null
		if not (p.get("update") in ["", "quality", "fix"]):
			return null
		var v = p.get("version")
		if typeof(v) != TYPE_ARRAY or v.size() != 3:
			return null
		var version = []
		for n in v:
			if not _is_count(n):
				return null
			version.append(int(n))
		if typeof(p.get("assigned")) != TYPE_ARRAY:
			return null
		var assigned = []
		for id in p.assigned:
			if not _is_count(id):
				return null
			if not ids.has(int(id)):
				push_warning("Save load: product %s lost an assigned employee." % p.name)
			else:
				assigned.append(int(id))
		for key in ["id", "budget_per_day", "spent", "total_spent", "days_left", "price",
				"customers", "enterprise", "op_unpaid", "revenue_last", "opex_last", "opex_month"]:
			if not _is_count(p.get(key)):
				return null
		for key in ["dev_needed", "progress", "craft", "quality", "reliability", "satisfaction"]:
			if not _is_number(p.get(key)):
				return null
		var launched = p.get("launched_day")
		if not (typeof(launched) in [TYPE_INT, TYPE_REAL]) or launched < -1 or launched > 100000:
			return null
		if typeof(p.get("history")) != TYPE_ARRAY:
			return null
		var history = []
		var model_config = _read_model(p.get("model"), p.category)
		if model_config == null:
			return null
		var run = _read_run(p.get("run"))
		var bench = _read_bench(p.get("bench"))
		var sales = _read_sales(p.get("sales"))
		if run == null or bench == null or sales == null:
			return null
		for h in p.history:
			if typeof(h) != TYPE_DICTIONARY or not _is_count(h.get("day")) \
						or typeof(h.get("version")) != TYPE_STRING or not _is_count(h.get("quality")) \
						or not _is_count(h.get("reliability")) or typeof(h.get("note")) != TYPE_STRING:
				return null
			history.append({"day": int(h.day), "version": h.version,
					"quality": int(h.quality), "reliability": int(h.reliability), "note": h.note})
		result.append({"id": int(p.id), "name": p.name, "category": p.category,
				"status": p.status, "version": version, "assigned": assigned,
				"budget_per_day": int(p.budget_per_day), "dev_needed": int(p.dev_needed),
				"progress": min(float(p.progress), float(p.dev_needed)),
				"craft": float(p.craft), "spent": int(p.spent), "total_spent": int(p.total_spent),
				"days_left": int(p.days_left), "update": p.update,
				"quality": clamp(float(p.quality), 0.0, 100.0),
				"reliability": clamp(float(p.reliability), 0.0, 100.0),
				"price": int(p.price), "launched_day": int(p.launched_day),
				"customers": int(p.customers), "enterprise": int(p.enterprise),
				"satisfaction": clamp(float(p.satisfaction), 0.0, 100.0),
				"op_unpaid": int(p.op_unpaid), "revenue_last": int(p.revenue_last),
				"opex_last": int(p.opex_last), "opex_month": int(p.opex_month),
				"history": history, "model": model_config, "run": run, "bench": bench, "sales": sales})
	return result

# Benchmark flags on a product; absent in older saves.
func _read_bench(value):
	var mark = {"gamed": false, "caught": false, "shadow": false, "hit": false, "limited": false}
	if value == null:
		return mark
	if typeof(value) != TYPE_DICTIONARY:
		return null
	for key in mark:
		if typeof(value.get(key)) != TYPE_BOOL:
			return null
		mark[key] = value[key]
	return mark

# Data center upgrades; an older save has none.
func _read_facility(value):
	if value == null or (typeof(value) == TYPE_DICTIONARY and value.empty()):
		return {}
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("plants")) != TYPE_ARRAY or typeof(value.get("sites")) != TYPE_DICTIONARY \
			or typeof(value.get("log")) != TYPE_ARRAY or not value.get("region") in Facility.REGIONS:
		return null
	var result = Facility.empty_state()
	for key in ["chips_due", "edge", "supply_until", "contract_until", "shortage_until", "brownout_until"]:
		if not _is_count(value.get(key)):
			return null
		result[key] = int(value[key])
	for key in Facility.UPGRADES:
		if not _is_count(value.get(key)) or value[key] > Facility.UPGRADES[key].costs.size():
			return null
		result[key] = int(value[key])
	if result.edge > Facility.MAX_EDGE:
		return null
	for plant in value.plants:
		if not Facility.PLANTS.has(plant) or plant in result.plants:
			return null
		result.plants.append(plant)
	for id in value.sites:
		if not value.sites[id] in Facility.REGIONS:
			return null
		result.sites[str(id)] = value.sites[id]
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		result.log.append({"day": int(entry.day), "text": entry.text})
	result.region = value.region
	return result

# How a product is sold; absent in older saves.
func _read_sales(value):
	var result = Business.sales({})
	if value == null:
		return result
	if typeof(value) != TYPE_DICTIONARY or not value.get("api") in Business.API_LEVELS or not _is_count(value.get("viral_until")):
		return null
	for key in ["free_tier", "ads", "ultra", "open", "white_label"]:
		if typeof(value.get(key)) != TYPE_BOOL:
			return null
		result[key] = value[key]
	result.api = value.api
	result.viral_until = int(value.viral_until)
	return result

# Ventures; an older save has none.
func _read_business(value):
	if value == null or (typeof(value) == TYPE_DICTIONARY and value.empty()):
		return {}
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("ventures")) != TYPE_DICTIONARY \
			or typeof(value.get("rent")) != TYPE_BOOL or not _is_count(value.get("last_income")) \
			or typeof(value.get("log")) != TYPE_ARRAY:
		return null
	var file = File.new()
	file.open("res://Data/business.json", File.READ)
	var known = []
	for v in parse_json(file.get_as_text()).ventures:
		known.append(v.id)
	file.close()
	var result = {"ventures": {}, "rent": value.rent, "last_income": int(value.last_income), "log": []}
	for id in value.ventures:
		var entry = value.ventures[id]
		if not id in known or typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("since")) \
				or typeof(entry.get("flop")) != TYPE_BOOL:
			return null
		result.ventures[id] = {"since": int(entry.since), "flop": entry.flop}
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		result.log.append({"day": int(entry.day), "text": entry.text})
	return result

# Cases and protections; an older save has none.
func _read_law(value):
	if value == null or (typeof(value) == TYPE_DICTIONARY and value.empty()):
		return {}
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("protections")) != TYPE_DICTIONARY \
			or typeof(value.get("cases")) != TYPE_ARRAY or typeof(value.get("licensed")) != TYPE_ARRAY \
			or typeof(value.get("log")) != TYPE_ARRAY or not value.get("moderation") in Law.MODERATION \
			or typeof(value.get("permit")) != TYPE_BOOL:
		return null
	var file = File.new()
	file.open("res://Data/law.json", File.READ)
	var known = parse_json(file.get_as_text())
	file.close()
	var result = Law.empty_state()
	for key in ["next", "lobbied", "rules_until"]:
		if not _is_count(value.get(key)):
			return null
		result[key] = int(value[key])
	for key in value.protections:
		if not known.protections.has(key) or not _is_count(value.protections[key]) \
				or value.protections[key] > known.protections[key].costs.size():
			return null
		result.protections[key] = int(value.protections[key])
	for case in value.cases:
		if typeof(case) != TYPE_DICTIONARY or not case.get("kind") in known.cases or typeof(case.get("name")) != TYPE_STRING:
			return null
		for key in ["id", "product", "until", "revenue"]:
			if not _is_count(case.get(key)):
				return null
		result.cases.append({"id": int(case.id), "kind": case.kind, "product": int(case.product), "name": case.name,
				"until": int(case.until), "revenue": int(case.revenue)})
	for id in value.licensed:
		if not _is_count(id):
			return null
		result.licensed.append(int(id))
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		result.log.append({"day": int(entry.day), "text": entry.text})
	result.moderation = value.moderation
	result.permit = value.permit
	return result

# Shares and board; an older save has none and starts with the founder owning everything.
func _read_board(value):
	if value == null or (typeof(value) == TYPE_DICTIONARY and value.empty()):
		return {}
	if typeof(value) != TYPE_DICTIONARY or not value.get("charter") in ["profit", "nonprofit"] \
			or typeof(value.get("ousted")) != TYPE_BOOL or typeof(value.get("goal")) != TYPE_DICTIONARY \
			or typeof(value.get("granted")) != TYPE_DICTIONARY or typeof(value.get("log")) != TYPE_ARRAY:
		return null
	var result = Board.empty_state()
	for key in ["ownership", "confidence", "mood"]:
		if not _is_number(value.get(key)) or value[key] > 100:
			return null
		result[key] = float(value[key])
	for key in ["round", "post_money", "partner_units", "partner_until", "warning_until"]:
		if not _is_count(value.get(key)):
			return null
		result[key] = int(value[key])
	if result.round > 8 or result.partner_units > Board.PARTNER_UNITS:
		return null
	result.charter = value.charter
	result.ousted = value.ousted
	var goal = value.goal
	if not goal.empty():
		if not goal.get("kind") in ["release", "revenue"] or not _is_count(goal.get("target")) \
				or not _is_count(goal.get("deadline")) or typeof(goal.get("hype")) != TYPE_BOOL:
			return null
		result.goal = {"kind": goal.kind, "target": int(goal.target), "deadline": int(goal.deadline), "hype": goal.hype}
	for key in value.granted:
		if not _is_count(value.granted[key]):
			return null
		result.granted[str(key)] = int(value.granted[key])
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		result.log.append({"day": int(entry.day), "text": entry.text})
	return result

# Rival companies; an older save has none and they are created on the next day.
func _read_rivals(value):
	if value == null or (typeof(value) == TYPE_DICTIONARY and value.empty()):
		return {}
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("companies")) != TYPE_DICTIONARY \
			or typeof(value.get("offers")) != TYPE_ARRAY or typeof(value.get("log")) != TYPE_ARRAY \
			or not _is_count(value.get("chips_until")) or not _is_count(value.get("next_offer")):
		return null
	var file = File.new()
	file.open("res://Data/rivals.json", File.READ)
	var known = {}
	for r in parse_json(file.get_as_text()).rivals:
		known[r.id] = r.categories
	file.close()
	var result = Rivals.empty_state()
	result.chips_until = int(value.chips_until)
	result.next_offer = int(value.next_offer)
	for id in value.companies:
		var company = value.companies[id]
		if not known.has(id) or typeof(company) != TYPE_DICTIONARY or typeof(company.get("scores")) != TYPE_DICTIONARY \
				or not _is_number(company.get("health")) or company.health > 100 or not _is_count(company.get("war_until")) \
				or not company.get("status") in ["active", "closed", "acquired"] \
				or typeof(company.get("war_in")) != TYPE_STRING or (company.war_in != "" and not known[id].has(company.war_in)):
			return null
		var scores = {}
		for category in company.scores:
			if not known[id].has(category) or not _is_number(company.scores[category]) or company.scores[category] > 100:
				return null
			scores[category] = float(company.scores[category])
		result.companies[id] = {"scores": scores, "health": float(company.health),
				"status": company.status, "war_until": int(company.war_until), "war_in": company.war_in}
	for offer in value.offers:
		if typeof(offer) != TYPE_DICTIONARY or not offer.get("rival") in known:
			return null
		for key in ["id", "employee", "bonus", "until"]:
			if not _is_count(offer.get(key)):
				return null
		result.offers.append({"id": int(offer.id), "rival": offer.rival, "employee": int(offer.employee),
				"bonus": int(offer.bonus), "until": int(offer.until)})
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		result.log.append({"day": int(entry.day), "text": entry.text})
	return result

# Training-run state. Saves from before it existed get the neutral defaults.
func _read_run(value):
	var run = Training.defaults()
	if value == null:
		return run
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("mix")) != TYPE_DICTIONARY:
		return null
	var used = 0
	for source in Training.SOURCES:
		if not _is_count(value.mix.get(source)):
			return null
		run.mix[source] = int(value.mix[source])
		used += run.mix[source]
	if used > 100:
		return null
	for key in ["cleaning", "safety", "setback", "generations", "days"]:
		if not _is_count(value.get(key)):
			return null
		run[key] = int(value[key])
	if run.cleaning > 2 or run.safety > 2 or run.setback > 40:
		return null
	if not value.get("checkpoints") in Training.CHECKPOINTS or not value.get("incident") in ["", "loss_spike"]:
		return null
	for key in ["red_team", "telemetry"]:
		if typeof(value.get(key)) != TYPE_BOOL:
			return null
		run[key] = value[key]
	run.checkpoints = value.checkpoints
	run.incident = value.incident
	if typeof(value.get("log")) != TYPE_ARRAY:
		return null
	for entry in value.log:
		if typeof(entry) != TYPE_DICTIONARY or not _is_count(entry.get("day")) or typeof(entry.get("text")) != TYPE_STRING:
			return null
		run.log.append({"day": int(entry.day), "text": entry.text})
	return run

func _whole(value):
	if typeof(value) == TYPE_REAL and value == floor(value):
		return int(value)
	return value

func _read_model(value, category):
	if value == null:
		return ModelStudio.defaults(category) # Existing v4 products receive safe defaults.
	var normalized = ModelStudio.normalize(value, category)
	# JSON has no integers, so restore whole numbers before validating.
	if typeof(normalized.get("capabilities")) == TYPE_DICTIONARY:
		for key in normalized.capabilities:
			normalized.capabilities[key] = _whole(normalized.capabilities[key])
	for key in ["dataset_quality", "context_k"]:
		normalized[key] = _whole(normalized.get(key))
	if not ModelStudio.validate(normalized):
		return null
	return normalized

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
	if not version in [1, 2, 3, 4, VERSION] or d.day > 100000:
		return null
	if d.has("research_points") and not _is_number(d.research_points):
		return null
	if d.has("research_active") and typeof(d.research_active) != TYPE_BOOL:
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
	if version > 1 and not _ids_consistent(c):
		push_warning("Rejected save: employee IDs contradict each other")
		return null
	var rivals = _read_rivals(d.get("rivals"))
	if rivals == null:
		push_warning("Rejected save: invalid rival state")
		return null
	c.rivals = rivals
	var board = _read_board(d.get("board"))
	if board == null:
		push_warning("Rejected save: invalid board state")
		return null
	c.board = board
	var law = _read_law(d.get("law"))
	if law == null:
		push_warning("Rejected save: invalid legal state")
		return null
	c.law = law
	var business = _read_business(d.get("business"))
	if business == null:
		push_warning("Rejected save: invalid business state")
		return null
	c.business = business
	var facility = _read_facility(d.get("facility"))
	if facility == null:
		push_warning("Rejected save: invalid facility state")
		return null
	c.facility = facility
	for value in d.cash_history:
		if not _is_count(value):
			return null
		c.cash_history.append(int(value))
	for ledger in ["month", "total"]:
		if typeof(d.get(ledger)) != TYPE_DICTIONARY:
			return null
		for category in c.finance.CATEGORIES:
			# Phase 1 ledgers have no maintenance, hiring or equipment. Versions
			# before 4 may predate infrastructure/cloud/utilities (v3 marketing
			# saves omit them; v3 infrastructure saves include them). Development
			# was added with products, so pre-products saves of any version default it.
			var fallback = null
			if version == 1 or category in ["compute", "development", "product_ops", "asset_sales", "investment", "buyback"]:
				fallback = 0
			elif version < 4 and category in c.finance.INFRASTRUCTURE_CATEGORIES:
				fallback = 0
			var value = d[ledger].get(category, fallback)
			if not _is_count(value):
				return null
			c.finance.get(ledger)[category] = int(value)
	c.finance.cash = int(d.cash)
	for key in ["name", "founder", "difficulty", "consulting", "insolvent"]:
		c.set(key, d[key])
	for key in ["day", "reputation"]:
		c.set(key, int(d[key]))
	c.research_points = float(d.get("research_points", 0.0))
	c.research_active = bool(d.get("research_active", false))
	# Version 3 was introduced independently by Phase 5 marketing and Phase 6
	# infrastructure, so v3 saves can hold either block or both. Version 4 holds both.
	var has_marketing = d.has("marketing")
	var has_infrastructure = _has_infrastructure_data(d)
	var has_research = _has_research_data(d)
	if version >= 3:
		if has_marketing:
			var marketing_error = Marketing.validate_state(d.marketing)
			if marketing_error != "":
				push_warning("Rejected save: %s" % marketing_error)
				return null
		var has_products = d.has("products") and typeof(d.products) == TYPE_ARRAY and not d.products.empty()
		if version == 3 and not has_marketing and not has_infrastructure and not has_research and not has_products:
			push_warning("Rejected save: version 3 save has neither marketing nor infrastructure data")
			return null
		if version >= 4 and (not has_marketing or not has_infrastructure):
			push_warning("Rejected save: version 4 save needs marketing and infrastructure data")
			return null
	# Missing marketing state (v1/v2 or an infrastructure-only v3 save) normalizes to defaults.
	c.marketing = Marketing.normalize(d.get("marketing", {}))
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
	# Research state was introduced as an independent version-3 layout in PR #12.
	# Detect its complete block rather than assuming every v3 save has the same schema.
	if has_research:
		var research_error = _read_research(c, d, cfg)
		if research_error != "":
			push_warning("Rejected save: %s" % research_error)
			return null
	else:
		var migration_error = _migrate_research(c, d, cfg)
		if migration_error != "":
			push_warning("Rejected save: %s" % migration_error)
			return null
	# A v3 marketing-only save has no infrastructure block and keeps the defaults.
	if has_infrastructure:
		var error = Infrastructure.load_data(c, d, _hardware_config())
		if error != "":
			push_warning("Rejected save: %s" % error)
			return null
		# Infrastructure is authoritative in unified saves; keep the legacy research-cloud field synchronized.
		c.cloud = c.cloud_payg_units
	elif version == 3 and c.cloud > 0:
		var hw_for_cloud = _hardware_config()
		if typeof(hw_for_cloud) != TYPE_DICTIONARY or c.cloud > int(hw_for_cloud.cloud.payg.max_units):
			push_warning("Rejected save: legacy research cloud exceeds infrastructure limits")
			return null
		c.cloud_payg_units = c.cloud
	# Saves from before the production board have no "pipeline" field.
	if d.has("pipeline"):
		var pipeline = Pipeline.load_state(d.pipeline)
		if pipeline == null:
			push_warning("Rejected save: invalid pipeline state")
			return null
		c.pipeline = pipeline
	# Phase 4: the product portfolio. Saves written before products existed
	# (including version 3 marketing/infrastructure saves and pre-product
	# version 4 saves) have no "products" field and load as an empty portfolio.
	if not d.has("products"):
		c.products = []
	else:
		var loaded_products = _products(d.products, cfg, c.employees)
		if loaded_products == null:
			push_warning("Rejected save: invalid products state")
			return null
		c.products = loaded_products
		if not _products_consistent(c):
			push_warning("Rejected save: products contradict each other")
			return null
	return c

# One founder, no repeated IDs, and next_id above every ID in use.
func _ids_consistent(c):
	var seen = {}
	var founders = 0
	# Former staff are history only, so they just keep the counter above them.
	for e in c.former:
		c.next_id = int(max(c.next_id, e.id + 1))
	for e in c.employees + c.candidates:
		if seen.has(e.id):
			return false
		seen[e.id] = true
		# A low counter is repairable, so repair it instead of losing the save.
		c.next_id = int(max(c.next_id, e.id + 1))
	for e in c.employees:
		if e.id == 0:
			founders += 1
	return founders == 1

func _products_consistent(c):
	var ids = {}
	var names = {}
	var busy = {}
	for p in c.products:
		if ids.has(p.id) or names.has(p.name.to_lower()):
			return false
		c.next_id = int(max(c.next_id, p.id + 1))
		if p.status == "released" and (p.price < 1 or p.launched_day < 0):
			return false
		ids[p.id] = true
		names[p.name.to_lower()] = true
		for id in p.assigned:
			if id == 0 or busy.has(id):
				return false
			for project_id in c.projects:
				if id in c.projects[project_id].team:
					return false
			busy[id] = true
	return true


func _has_research_data(d):
	# "cloud" existed in the older company schema and may appear in marketing-only v3 saves.
	# The research block is identified by its technology/history fields, not that legacy scalar.
	for key in ["completed", "projects", "breakthroughs", "research_log"]:
		if d.has(key):
			return true
	return false

# Validate the complete research block. Teams may contain the founder (id 0),
# but an employee cannot be assigned to two active projects.
func _read_research(c, d, cfg):
	for key in ["completed", "projects", "breakthroughs", "research_log", "cloud"]:
		if not d.has(key):
			return "research block is missing " + key
	if typeof(cfg.tech) != TYPE_DICTIONARY or not cfg.tech.errors.empty():
		return "technology definitions are invalid"
	if typeof(d.completed) != TYPE_ARRAY or typeof(d.projects) != TYPE_DICTIONARY \
			or typeof(d.breakthroughs) != TYPE_ARRAY or typeof(d.research_log) != TYPE_ARRAY \
			or not _is_count(d.cloud):
		return "research block has invalid field types"
	var seen_completed = {}
	for id in d.completed:
		if typeof(id) != TYPE_STRING or not cfg.tech.techs.has(id) or seen_completed.has(id):
			return "invalid or duplicate completed technology"
		seen_completed[id] = true
		c.completed.append(id)
	var assigned = {}
	for id in d.projects:
		if typeof(id) != TYPE_STRING or not cfg.tech.techs.has(id) or seen_completed.has(id):
			return "invalid research project technology"
		var p = d.projects[id]
		if typeof(p) != TYPE_DICTIONARY or not _is_number(p.get("progress")) \
				or p.progress > float(cfg.tech.techs[id].research_duration) \
				or not _is_count(p.get("paid")) or typeof(p.get("team")) != TYPE_ARRAY:
			return "invalid research project data"
		for key in ["active", "rolled"]:
			if typeof(p.get(key)) != TYPE_BOOL:
				return "invalid research project state"
		# Funding, worked days and delay are newer; "boost" is the older form of funding.
		var funding = p.get("funding", 150 if p.get("boost", false) == true else 100)
		if not _is_count(funding) or not Research.FUNDING.has(int(funding)) \
				or not _is_count(p.get("days", 0)) or not _is_count(p.get("delay", 0)):
			return "invalid research funding or timing"
		if typeof(p.get("name", "")) != TYPE_STRING or p.get("name", "").length() > 40:
			return "invalid research project name"
		var team = []
		for member in p.team:
			if not _is_count(member) or Staff.find(c.employees, int(member)) == null:
				return "research project references a missing employee"
			var employee = Staff.find(c.employees, int(member))
			if not Research.ROLE_WEIGHT.has(employee.role):
				return "research project contains an ineligible employee"
			if assigned.has(int(member)):
				return "employee is assigned to multiple research projects"
			assigned[int(member)] = true
			team.append(int(member))
		c.projects[id] = {"progress": float(p.progress), "paid": int(p.paid),
			"active": p.active, "funding": int(funding), "days": int(p.get("days", 0)), "delay": int(p.get("delay", 0)), "name": p.get("name", ""), "rolled": p.rolled, "team": team}
	if d.breakthroughs.size() > 1000 or d.research_log.size() > 100:
		return "research history exceeds safe limits"
	for b in d.breakthroughs:
		if typeof(b) != TYPE_DICTIONARY or not ["speed", "efficiency", "accuracy"].has(b.get("kind")) \
				or not cfg.tech.techs.has(b.get("tech")) or not _is_count(b.get("day")):
			return "invalid research breakthrough"
		c.breakthroughs.append({"tech": b.tech, "kind": b.kind, "day": int(b.day)})
	for entry in d.research_log:
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("text")) != TYPE_STRING \
				or not _is_count(entry.get("day")):
			return "invalid research history entry"
		c.research_log.append({"day": int(entry.day), "text": entry.text})
	var discounts = d.get("discounts", {})
	if typeof(discounts) != TYPE_DICTIONARY:
		return "invalid research discounts"
	for id in discounts:
		if not cfg.tech.techs.has(id) or not _is_number(discounts[id]) or discounts[id] > 0.5:
			return "invalid research discount"
		c.discounts[id] = float(discounts[id])
	c.cloud = int(d.cloud)
	return ""

# Convert the original single research bar into the first technology project.
# Company.loaded_version remains the version found in the file.
func _migrate_research(c, d, cfg):
	if not cfg.tech.techs.has("nn_foundations"):
		return "starter research technology is missing"
	var legacy_cloud = d.get("cloud", 0)
	if not _is_count(legacy_cloud):
		return "invalid legacy cloud amount"
	c.cloud = int(legacy_cloud)
	var points = float(d.get("research_points", 0.0))
	var active = bool(d.get("research_active", false))
	var technology = cfg.tech.techs.nn_foundations
	var progress = points / 2.0
	if progress >= float(technology.research_duration):
		c.completed.append("nn_foundations")
	elif progress > 0.0 or active:
		c.projects["nn_foundations"] = {"progress": min(progress, float(technology.research_duration)),
			"paid": int(progress * 150.0), "active": active, "funding": 100, "days": 0, "delay": 0, "name": "",
			"rolled": false, "team": [0] if active else []}
	return ""

func _has_infrastructure_data(d):
	for key in INFRASTRUCTURE_KEYS:
		if d.has(key):
			return true
	return false
