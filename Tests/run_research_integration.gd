extends SceneTree
# Research joined to infrastructure, finance, saves, products and marketing.
# Run: godot --no-window -s Tests/run_research_integration.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")

var failures = 0
var checks = 0
var saves = SaveManager.new()

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _write(data):
	var f = File.new()
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()

func _read():
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	return data

func _clean():
	var dir = Directory.new()
	for suffix in ["", ".bak", ".v3", ".pre-research"]:
		dir.remove(saves.path + suffix)

func _worker(c, id, role = "ai_researcher"):
	var e = Staff.founder("W%d" % id, 100)
	e.id = id
	e.role = role
	c.employees.append(e)
	c.candidates = []
	c.next_id = int(max(c.next_id, id + 1))
	c.rooms[5] = {"type": "workspace", "level": 1, "items": ["desk", "desk", "desk", "desk"]}
	return e

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	saves.path = "user://research_integration.json"
	_clean()

	# Real infrastructure only.
	var c = sim.new_company("A", "F", "normal")
	var capacity = Research.capacity(c, cfg, true, sim)
	Office.place(c, cfg, 1, 2, "workstation")
	check(capacity == 10 and Research.capacity(c, cfg, true, sim) == 10, "office furniture is not compute")
	c.completed = ["infra_gpu"]
	check(Research.capacity(c, cfg, true, sim) == 14 and Products.compute_capacity(c, sim) == 14, "technology capacity reaches products once")
	c.completed = []
	check(sim.compute_demand(c) == 0, "no projects, no demand")
	Research.start(c, cfg, "nn_foundations")
	check(sim.compute_demand(c) == 3, "demand is the technology's own")
	Research.pause(c, cfg, "nn_foundations")
	check(sim.compute_demand(c) == 0, "paused projects use nothing")

	# Shortage slows, and cost follows the work done.
	Research.resume(c, cfg, "nn_foundations")
	Research.assign(c, cfg, "nn_foundations", 0)
	var fast = Research.speed(c, cfg, "nn_foundations", true, sim)
	c.extra_compute_demand = 57.0
	var slow = Research.speed(c, cfg, "nn_foundations", true, sim)
	check(slow < fast and slow > 0, "shortage slows research")
	sim.advance_day(c)
	var p = c.projects.nn_foundations
	check(p.paid > 0 and p.paid <= int(ceil(150 * p.progress)) + 1, "paid only for work done")
	c.extra_compute_demand = 0.0

	# Cloud is billed once, on use, and not for work that cannot be paid.
	c.extra_compute_demand = 20.0
	Research.rent_cloud(c, cfg, 20, sim)
	sim.advance_day(c)
	check(c.finance.total.cloud > 0 and c.finance.total.compute == 0, "one cloud bill")
	c = sim.new_company("B", "F", "normal")
	Research.start(c, cfg, "nn_foundations")
	c.extra_compute_demand = 8.0
	Research.rent_cloud(c, cfg, 10, sim)
	c.finance.cash = 200
	var progress = c.projects.nn_foundations.progress
	sim.advance_day(c)
	check(c.projects.nn_foundations.progress == progress and c.finance.total.research == 0, "no cash, no research")
	check(c.finance.total.cloud == 0 and c.finance.cash >= 0, "unfunded work rents no cloud")

	# Technology price and limit effects on on-demand cloud.
	c = sim.new_company("C", "F", "normal")
	c.extra_compute_demand = 50.0
	c.cloud_payg_units = 40
	var price = Research.cloud_cost(c, cfg, sim)
	c.completed = ["infra_cloud"]
	check(Research.cloud_cost(c, cfg, sim) < price and Research.cloud_limit(c, cfg, sim) >= 60, "cloud research effects")

	# One person, one job; leavers drop off teams.
	c = sim.new_company("D", "F", "normal")
	_worker(c, 40)
	Research.start(c, cfg, "ml_stats")
	Research.assign(c, cfg, "ml_stats", 40)
	c.products = [{"id": 41, "assigned": [40], "status": "development", "update": "", "category": "language", "budget_per_day": 10}]
	check(Research.power(c, cfg, c.employees[1], Staff.seating(c, cfg)) == 0, "no double work")
	check(Research.speed(c, cfg, "ml_stats", true, sim) > 0, "free founder keeps working")
	Research.unassign(c, cfg, "ml_stats", 0)
	check(Research.speed(c, cfg, "ml_stats", true, sim) == 0 and Research.usage(c, cfg) == 0, "a busy team does no work and holds no compute")
	c.products = []
	check(Staff.fire(c, cfg, 40) == "" and not 40 in c.projects.ml_stats.team, "leaver removed from team")
	check(saves.save(c) and saves.load_company() != null, "save right after a dismissal loads")

	# Products, marketing and research together.
	_clean()
	c = sim.new_company("E", "F", "normal")
	c.completed = ["nn_foundations"]
	check(Products.create(c, sim, "Helper", "language") == "", "research unlocks products")
	Marketing.create_campaign(c, "Ads", "online_ads", 1000, 10)
	Research.start(c, cfg, "ml_stats")
	for i in 40:
		sim.advance_day(c)
	check("ml_stats" in c.completed and c.marketing.campaigns[0].customers > 0 and c.products.size() == 1, "systems coexist")

	# Save, load, save, load.
	check(saves.save(c), "save")
	var once = saves.load_company()
	check(once != null and saves.save(once), "save again")
	var twice = saves.load_company()
	check(twice != null and twice.completed == c.completed and twice.research_log.size() == c.research_log.size()
		and twice.products.size() == 1 and twice.marketing.campaigns.size() == 1, "load again")
	var good = _read()

	# Backup recovery and bad research data.
	var broken = good.duplicate(true)
	broken.completed = ["not_a_technology"]
	_write(broken)
	check(saves.load_company() != null, "recovers from backup")
	for case in ["unknown", "duplicate", "partial"]:
		Directory.new().remove(saves.path + ".bak")
		broken = good.duplicate(true)
		if case == "unknown":
			broken.projects = {"nope": {}}
		elif case == "duplicate":
			broken.completed = ["ml_stats", "ml_stats"]
		else:
			broken.erase("projects")
		_write(broken)
		check(saves.load_company() == null, "rejects " + case + " research")

	# Version 3 written by the research branch.
	_clean()
	var v3 = good.duplicate(true)
	v3.version = 3
	for key in ["marketing", "products", "components", "servers", "racks", "data_centers", "cloud_payg_units", "cloud_contracts", "next_infra_id"]:
		v3.erase(key)
	for ledger in ["month", "total"]:
		for key in ["development", "infrastructure", "cloud", "utilities", "product_ops"]:
			v3[ledger].erase(key)
		v3[ledger].compute = 120
	v3.cloud = 30
	_write(v3)
	var old = saves.load_company()
	check(old != null and old.completed == c.completed and old.cloud_payg_units == 30 and old.finance.total.compute == 120, "research version 3 migrates")

	# Version 4 written before research existed.
	_clean()
	var before = good.duplicate(true)
	before.version = 4
	before.erase("asset_sales")
	for key in ["completed", "projects", "breakthroughs", "research_log", "cloud"]:
		before.erase(key)
	for ledger in ["month", "total"]:
		before[ledger].erase("compute")
	before.research_points = 180
	before.research_active = false
	_write(before)
	old = saves.load_company()
	check(old != null and old.completed == ["nn_foundations"] and old.products.size() == 1, "earlier version 4 migrates")
	check(saves.save(old) , "migrated save rewrites")
	check(saves.load_company() != null and "nn_foundations" in saves.load_company().completed, "stays migrated")
	_clean()

	c = sim.new_company("Z", "F", "normal")
	Infrastructure.set_cloud_payg(c, sim.hardware, 50)
	check(Research.rent_cloud(c, cfg, -10, sim) == "" and c.cloud_payg_units == 40, "release after renting 50 elsewhere")
	Infrastructure.set_cloud_payg(c, sim.hardware, 5)
	check(Research.rent_cloud(c, cfg, 10, sim) == "" and c.cloud_payg_units == 15, "rent 10 more from 5")
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
