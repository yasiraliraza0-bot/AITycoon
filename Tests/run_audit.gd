extends SceneTree
# Regressions for the full audit. Run: godot --no-window -s Tests/run_audit.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Finance = preload("res://Scripts/Finance/Finance.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _product(id, status):
	return {"id": id, "name": "P%d" % id, "category": "language", "status": status, "version": [1, 0, 0],
		"assigned": [], "budget_per_day": 0, "dev_needed": 0, "progress": 0.0, "craft": 0.0, "spent": 0,
		"total_spent": 0, "days_left": 0, "update": "", "quality": 70.0, "reliability": 70.0, "price": 30,
		"launched_day": 0, "customers": 100, "enterprise": 0, "satisfaction": 75.0, "op_unpaid": 0,
		"revenue_last": 0, "opex_last": 0, "opex_month": 0, "history": []}

func _worker(sim, id):
	var e = Staff.founder("W%d" % id, 100)
	e.id = id
	e.role = "developer"
	e.department = "engineering"
	return e

# Every screen script must parse; a parse error once blocked the whole game.
func _scripts(path, out):
	var dir = Directory.new()
	dir.open(path)
	dir.list_dir_begin(true)
	var name = dir.get_next()
	while name != "":
		if dir.current_is_dir():
			_scripts(path + "/" + name, out)
		elif name.ends_with(".gd"):
			out.append(path + "/" + name)
		name = dir.get_next()

func _init():
	var files = []
	_scripts("res://Scripts", files)
	for f in files:
		if not "Autoload" in f and not "/UI/" in f:
			check(load(f) != null, "parses " + f)
	var sim = Simulation.new()

	# Cloud expansion must respect the researched limit, not the provider ceiling.
	var cloud_company = sim.new_company("Cloud Limit", "F", "normal")
	check(Research.cloud_limit(cloud_company, sim.office, sim) == Research.BASE_CLOUD_LIMIT,
			"starting cloud limit is research-gated")
	check(Research.rent_cloud(cloud_company, sim.office, Research.BASE_CLOUD_LIMIT + 1, sim) != "",
			"cloud rental above research limit is rejected")
	check(Research.rent_cloud(cloud_company, sim.office, Research.BASE_CLOUD_LIMIT, sim) == "",
			"cloud rental at research limit succeeds")

	# Product and research assignments are mutually exclusive.
	var clash = sim.new_company("Team Conflict", "F", "normal")
	var researcher = _worker(sim, 90)
	researcher.role = "ai_researcher"
	clash.employees.append(researcher)
	clash.projects["nn_foundations"] = {"team": [90]}
	var clash_product = _product(91, "draft")
	clash_product.name = "Conflict Model"
	clash.products = [clash_product]
	check(Products.assign_dev(clash, sim, 91, 90) != "",
			"product assignment rejects researcher already on a research team")
	clash.projects["nn_foundations"].team = []
	clash_product.status = "development"
	clash_product.assigned = [90]
	check(Research.assign(clash, sim.office, "nn_foundations", 90) != "",
			"research assignment rejects employee working on active product")

	# Salvage proceeds are asset sales, never operating revenue.
	var resale = sim.new_company("Resale Ledger", "F", "normal")
	var component_id = sim.hardware.components.keys()[0]
	resale.components[component_id] = 1
	var revenue_before_sale = resale.finance.total.revenue
	check(Infrastructure.sell_component(resale, sim.hardware, component_id) == "",
			"spare hardware can be sold")
	check(resale.finance.total.revenue == revenue_before_sale and resale.finance.total.asset_sales > 0
			and Finance.expenses_of(resale.finance.total) == 0,
			"hardware resale uses its own income ledger")

	var c = sim.new_company("A", "F", "normal")
	check(Products.compute_capacity(c, sim) == int(c.extra_compute_demand) + 10, "baseline capacity")
	c.cloud_payg_units = 20
	check(Products.compute_capacity(c, sim) == 29, "cloud raises product capacity")
	var draft = _product(1, "development")
	c.products = [draft]
	check(Products.compute_demand(c, sim) == 0, "a project nobody works on uses no compute")

	# A campaign charged on the first of a month stays in that month.
	c = sim.new_company("B", "F", "normal")
	c.day = 30
	Marketing.create_campaign(c, "Ads", "online_ads", 1000, 5)
	c.products = [_product(2, "released")]
	for i in 3:
		sim.advance_day(c)
	check(c.products[0].customers > 100, "campaigns bring product customers")

	# Each calendar month bills exactly once, February included.
	c = sim.new_company("C", "F", "normal")
	c.products = [_product(3, "released")]
	for month in [2, 3, 4]:
		while Calendar.date_of(c.day).month != month:
			sim.advance_day(c)
		check(c.finance.month.revenue > 0, "billing in month %d" % month)
	check(c.finance.total.product_ops > 0 and c.finance.total.development == 0, "running costs are separate")

	c = sim.new_company("D", "F", "normal")
	c.employees.append(_worker(sim, 90))
	c.next_id = 91
	var p = _product(92, "released")
	p.assigned = [90]
	c.products = [p]
	Staff.fire(c, sim.office, 90)
	check(p.assigned.empty(), "dismissed people leave product teams")

	var saves = SaveManager.new()
	saves.path = "user://audit.json"
	var dir = Directory.new()
	c.next_id = 1
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.next_id == 93, "low next_id repaired")

	# Version-3 product-only saves and mixed marketing/research cloud saves are valid.
	var legacy_company = sim.new_company("Legacy Product", "F", "normal")
	var legacy_product = _product(1, "draft")
	legacy_product.name = "Legacy Model"
	legacy_company.products = [legacy_product]
	saves.path = "user://audit_legacy_v3.json"
	for suffix in ["", ".bak", ".tmp", ".v4"]:
		dir.remove(saves.path + suffix)
	check(saves.save(legacy_company), "write version-5 migration fixture")
	var legacy_file = File.new()
	legacy_file.open(saves.path, File.READ)
	var legacy_data = parse_json(legacy_file.get_as_text())
	legacy_file.close()
	legacy_data.version = 3
	for key in ["marketing", "completed", "projects", "breakthroughs", "research_log", "cloud",
			"components", "servers", "racks", "data_centers", "cloud_payg_units",
			"cloud_contracts", "next_infra_id"]:
		legacy_data.erase(key)
	legacy_file.open(saves.path, File.WRITE)
	legacy_file.store_string(to_json(legacy_data))
	legacy_file.close()
	var product_only = saves.load_company()
	check(product_only != null and product_only.products.size() == 1,
			"product-only version-3 save loads")

	legacy_company.cloud = 12
	legacy_company.cloud_payg_units = 12
	check(saves.save(legacy_company), "write mixed migration fixture")
	legacy_file.open(saves.path, File.READ)
	legacy_data = parse_json(legacy_file.get_as_text())
	legacy_file.close()
	legacy_data.version = 3
	for key in ["components", "servers", "racks", "data_centers", "cloud_payg_units",
			"cloud_contracts", "next_infra_id"]:
		legacy_data.erase(key)
	legacy_file.open(saves.path, File.WRITE)
	legacy_file.store_string(to_json(legacy_data))
	legacy_file.close()
	var mixed_v3 = saves.load_company()
	check(mixed_v3 != null and mixed_v3.cloud_payg_units == 12,
			"mixed marketing/research version-3 save migrates legacy cloud units")
	for suffix in ["", ".bak", ".tmp", ".v4"]:
		dir.remove(saves.path + suffix)
	for case in ["employee", "product", "founder", "campaign"]:
		for suffix in ["", ".bak"]:
			dir.remove(saves.path + suffix)
		var bad = sim.new_company("E", "F", "normal")
		if case == "employee":
			bad.employees.append(_worker(sim, 5))
			bad.employees.append(_worker(sim, 5))
		elif case == "product":
			bad.products = [_product(7, "released"), _product(7, "released")]
		elif case == "founder":
			bad.employees = []
		else:
			Marketing.create_campaign(bad, "Ads", "online_ads", 1000, 5)
			bad.marketing.next_campaign_id = 1
		saves.save(bad)
		check(saves.load_company() == null, "rejects contradictory " + case)
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
