extends SceneTree
# Run: godot --no-window -s Tests/run_products.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Research = preload("res://Scripts/Research/Research.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _unlimit(cfg):
	var t = cfg.tiers[0]
	t.staff = 64
	t.rooms = 8
	t.level = 3
	t.allows = cfg.rooms.keys()

# The long test loops wear people out; put a resigned employee back to work.
func _ensure(c, cfg, id, role, skill):
	var e = Staff.find(c.employees, id)
	if e == null:
		e = _employee(cfg, id, role, skill)
		c.employees.append(e)
	e.morale = 90.0
	e.salary_per_day = 200
	return e

# A made-up employee with a fixed profile, so days-to-complete is predictable.
func _employee(cfg, id, role, skill):
	var e = Staff.founder("Dev %d" % id, 100)
	e.id = id
	e.role = role
	e.department = cfg.roles[role].department
	e.skill = skill
	return e

func _product(id, name, category, status, budget, assigned):
	return {"id": id, "name": name, "category": category, "status": status,
			"version": [1, 0, 0], "assigned": assigned, "budget_per_day": budget,
			"dev_needed": 0, "progress": 0.0, "craft": 0.0, "spent": 0,
			"total_spent": 0, "days_left": 0, "update": "", "quality": 0.0,
			"reliability": 0.0, "price": 0, "launched_day": -1, "customers": 0,
			"enterprise": 0, "satisfaction": 60.0, "op_unpaid": 0,
			"revenue_last": 0, "opex_last": 0, "opex_month": 0, "history": []}

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	_unlimit(cfg)
	var c = sim.new_company("Acme", "Ada", "normal")

	# --- research prerequisites -------------------------------------------------
	check(Products.create(c, sim, "Chatly", "language") != "", "research gate blocks products")
	Research.start(c, sim.office, "nn_foundations")
	for i in 130: # research events can add delays
		sim.advance_day(c)
	check(sim.research_done(c), "starter research completes")
	check(Products.create(c, sim, "Chatly", "language") == "", "create after research")
	check(Products.create(c, sim, "   ", "language") != "", "blank name rejected")
	check(Products.create(c, sim, "chatly", "voice") != "", "duplicate name rejected")
	check(Products.create(c, sim, "Pixel Pro", "image") != "", "image gated by timeline")
	c.day = 400
	check(Products.create(c, sim, "Pixel Pro", "image") == "", "image available later")
	check(Products.create(c, sim, "Reel Bot", "video") != "", "video gated by timeline")
	check(Products.create(c, sim, "Deployco", "enterprise") != "", "enterprise gated by reputation")
	c.reputation = 30
	check(Products.create(c, sim, "Deployco", "enterprise") == "", "enterprise with reputation")
	var p = c.products[0]
	var image_p = c.products[1]
	var enterprise_p = c.products[2]
	check(p.status == "draft" and p.version == [1, 0, 0] and c.products.size() == 3, "drafts created")

	# --- employee assignment -----------------------------------------------------
	var dev = _employee(cfg, 51, "developer", 70)
	var researcher = _employee(cfg, 52, "ai_researcher", 60)
	var ops = _employee(cfg, 53, "ml_engineer", 65)
	var fourth = _employee(cfg, 54, "developer", 75)
	c.employees.append_array([dev, researcher, ops, fourth])
	check(Products.assign_dev(c, sim, p.id, 0) != "", "founder cannot be assigned")
	check(Products.assign_dev(c, sim, p.id, dev.id) == "", "developer assigned")
	check(Products.assign_dev(c, sim, image_p.id, dev.id) != "", "no double assignment")
	check(Products.assign_dev(c, sim, enterprise_p.id, researcher.id) == "", "researcher assigned")
	check(Products.unassign_dev(c, sim, enterprise_p.id, researcher.id) == "", "unassigned")
	check(Products.assign_dev(c, sim, p.id, researcher.id) == "", "researcher joins first product")

	# --- compute requirements ----------------------------------------------------
	check(Products.compute_capacity(c, sim) == 10, "baseline compute only")
	c.extra_compute_demand = 5.0
	check(Products.set_budget(c, sim, p.id, 150) == "", "budget set")
	check(Products.start_development(c, sim, p.id) != "", "no compute, no development")
	c.extra_compute_demand = 0.0
	check(Infrastructure.set_cloud_payg(c, sim.hardware, 23) == "", "cloud capacity bought")
	check(Office.place(c, cfg, 1, 2, "desk") == "" and Office.place(c, cfg, 1, 3, "desk") == "", "desks for the team")
	check(Products.compute_capacity(c, sim) == 32, "cloud adds capacity")
	check(Products.start_development(c, sim, p.id) == "", "development starts")
	check(p.status == "development" and p.dev_needed == 120, "language project size")
	check(Products.assign_dev(c, sim, enterprise_p.id, ops.id) == "", "engineer on second product")
	check(Products.set_budget(c, sim, enterprise_p.id, 300) == "", "second budget set")
	check(Products.start_development(c, sim, enterprise_p.id) == "", "second development starts")
	check(Products.assign_dev(c, sim, image_p.id, fourth.id) == "", "developer on third product")
	check(Products.set_budget(c, sim, image_p.id, 150) == "", "third budget set")
	check(Products.start_development(c, sim, image_p.id) != "", "compute is fully booked")

	# --- development progress ------------------------------------------------------
	c.finance.cash = 500000
	var spent_before = c.finance.total.development
	var points = Products.daily_points(c, sim, p)
	check(points > 0.0, "daily points positive")
	sim.advance_day(c)
	check(c.finance.total.development == spent_before + p.budget_per_day + enterprise_p.budget_per_day, "budgets spent daily")
	check(p.progress > 0.0, "progress accrues")
	var guard = 0
	while p.status == "development" and guard < 600:
		sim.advance_day(c)
		guard += 1
	check(p.status == "testing", "development completes")
	check(p.quality >= 35.0 and p.quality <= 98.0, "quality in range")
	for i in 7:
		sim.advance_day(c)
	check(p.status == "ready", "testing finishes")
	check(abs(p.reliability - p.quality) < 10.0, "testing converges reliability")

	# --- launch ------------------------------------------------------------------------
	check(Products.launch(c, sim, p.id, 0) != "", "zero price rejected")
	check(Products.launch(c, sim, p.id, 30) == "", "launch works")
	check(p.status == "released" and p.price == 30, "released and priced")
	check(p.history.size() == 1 and p.history[0].version == "1.0.0", "launch in version history")

	# --- the second product finishes and launches too -------------------------------
	guard = 0
	while enterprise_p.status != "ready" and guard < 600:
		sim.advance_day(c)
		guard += 1
	check(enterprise_p.status == "ready", "second product ready")
	check(Products.launch(c, sim, enterprise_p.id, 150) == "", "enterprise launches")

	# --- revenue and operating costs --------------------------------------------------
	var dev_spend = c.finance.total.product_ops
	sim.advance_day(c)
	check(c.finance.total.product_ops == dev_spend + 40 + 60, "operating costs charged daily")
	var revenue_at_launch = c.finance.total.revenue
	for i in 366:
		sim.advance_day(c)
	check(p.customers > 0, "customers grow")
	check(p.revenue_last == p.customers * 30 or (p.enterprise > 0
			and p.revenue_last == p.customers * 30 + p.enterprise * 90), "subscription revenue last month")
	check(c.finance.total.revenue > revenue_at_launch + p.customers * 30, "revenue recorded")
	check(p.satisfaction >= 0.0 and p.satisfaction <= 100.0, "satisfaction bounded")
	check(enterprise_p.customers > 0 and enterprise_p.enterprise >= 1, "enterprise contracts arrive")

	# --- churn: expensive prices drive customers away ---------------------------------
	var customers = p.customers
	p.price = 2000
	for i in 90:
		sim.advance_day(c)
	check(p.customers < customers, "overpriced product loses customers")
	p.price = 30

	# --- version updates -----------------------------------------------------------------
	_ensure(c, cfg, 51, "developer", 70)
	_ensure(c, cfg, 52, "ai_researcher", 60)
	# People who resigned during the long run left their product team.
	Products.assign_dev(c, sim, p.id, 51)
	Products.assign_dev(c, sim, p.id, 52)
	var quality = p.quality
	check(Products.set_budget(c, sim, p.id, 400) == "", "update budget")
	check(Products.start_update(c, sim, p.id) == "", "update starts")
	check(p.update == "quality" and p.dev_needed == int(round(120 * 0.6)), "update cycle size")
	guard = 0
	while p.update == "quality" and guard < 400:
		sim.advance_day(c)
		guard += 1
	check(p.update == "" and p.version == [1, 1, 0], "version 1.1.0 after update")
	check(p.quality > quality, "update improves quality")
	check(p.history.size() == 2, "update in version history")

	# --- reliability fixes ------------------------------------------------------------------
	p.reliability = 40.0
	check(Products.fix_reliability(c, sim, p.id) == "", "fix starts")
	guard = 0
	while p.update == "fix" and guard < 400:
		sim.advance_day(c)
		guard += 1
	check(p.version == [1, 1, 1], "patch version 1.1.1")
	check(abs(p.reliability - min(p.quality, 60.0)) < 0.01, "fix restores reliability")

	# --- discontinue ---------------------------------------------------------------------------
	check(Products.discontinue(c, sim, enterprise_p.id) == "", "discontinue released product")
	check(Products.discontinue(c, sim, enterprise_p.id) != "", "cannot discontinue twice")
	check(enterprise_p.status == "discontinued" and enterprise_p.customers == 0, "discontinued state")

	# --- overloaded computing degrades live products (white-box setup) -----------
	var t = sim.new_company("T3", "F", "normal")
	t.cloud_payg_units = 7
	t.employees.append(_employee(cfg, 51, "developer", 70))
	var heavy = _product(100, "Load Test", "video", "development", 200, [51])
	heavy.dev_needed = 260
	var served = _product(101, "Served", "image", "released", 0, [])
	served.quality = 70.0
	served.reliability = 80.0
	served.price = 20
	served.customers = 50
	t.products.append_array([heavy, served])
	check(Products.compute_demand(t, sim) == 28 + 6, "demand is development plus serving")
	check(Products.compute_capacity(t, sim) == 16, "baseline plus seven cloud units")
	check(abs(Products.compute_ratio(t, sim) - 16.0 / 34.0) < 0.0001, "ratio below one")
	var full = Products.daily_points(t, sim, heavy) / Products.compute_ratio(t, sim)
	sim.advance_day(t)
	check(heavy.progress > 0.0, "overloaded development still advances")
	check(heavy.progress < full, "overloaded development is slower")
	check(served.reliability < 80.0, "overloaded serving loses reliability")

	# --- development waits for cash ------------------------------------------------
	var poor = sim.new_company("Poor", "F", "normal")
	poor.employees.append(_employee(cfg, 51, "developer", 70))
	var waiting = _product(200, "Wait", "voice", "development", 150, [51])
	waiting.dev_needed = 120
	poor.products.append(waiting)
	poor.finance.cash = 340
	sim.advance_day(poor)
	check(waiting.progress == 0.0, "unaffordable budget waits")
	check(not poor.insolvent, "waiting never creates debt")

	# --- save/load persistence ------------------------------------------------------
	var saves = SaveManager.new()
	saves.path = "user://test_products.json"
	var dir = Directory.new()
	for suffix in ["", ".bak", ".v1", ".v2"]:
		dir.remove(saves.path + suffix)
	# Start from a Phase 2 file, so the upgrade path is also covered.
	var ledger2 = {"revenue": 0, "salaries": 100, "rent": 60, "operations": 25, "research": 0,
			"maintenance": 0, "hiring": 0, "equipment": 0}
	var f = File.new()
	f.open(saves.path, File.WRITE)
	f.store_string(to_json({"version": 2, "name": "Old2", "founder": "O2", "difficulty": "normal",
			"day": 5, "reputation": 12, "cash": 99000, "month": ledger2, "total": ledger2,
			"research_points": 20, "research_active": true, "consulting": false,
			"insolvent": false, "cash_history": [100000, 99000], "employees": [Staff.founder("O2", 100)],
			"candidates": [], "former": [], "rooms": Office.starting_rooms(cfg), "upgrades": [],
			"condition": 100, "next_id": 1, "batch": 1, "tier": 1}))
	f.close()
	check(saves.save(c), "save with products")
	check(File.new().file_exists(saves.path + ".v2"), "pre-Phase-4 copy kept")
	var loaded = saves.load_company()
	check(loaded != null, "load with products")
	check(loaded.products.size() == c.products.size(), "products survive the round trip")
	for i in c.products.size():
		var a = c.products[i]
		var b = loaded.products[i]
		check(b.name == a.name and b.category == a.category and b.status == a.status
				and b.version == a.version, "product fields round trip")
		check(abs(b.quality - a.quality) < 0.01 and abs(b.progress - a.progress) < 0.01
				and abs(b.satisfaction - a.satisfaction) < 0.01, "product floats round trip")
		check(to_json(b.history) == to_json(a.history), "version history round trip")
	sim.advance_day(c)
	sim.advance_day(loaded)
	check(loaded.finance.cash == c.finance.cash, "same result after load")

	# --- a version 2 save migrates with no products ----------------------------------
	f.open(saves.path, File.WRITE)
	f.store_string(to_json({"version": 2, "name": "Old2", "founder": "O2", "difficulty": "normal",
			"day": 5, "reputation": 12, "cash": 99000, "month": ledger2, "total": ledger2,
			"research_points": 20, "research_active": true, "consulting": false,
			"insolvent": false, "cash_history": [100000, 99000], "employees": [Staff.founder("O2", 100)],
			"candidates": [], "former": [], "rooms": Office.starting_rooms(cfg), "upgrades": [],
			"condition": 100, "next_id": 1, "batch": 1, "tier": 1}))
	f.close()
	var old2 = saves.load_company()
	check(old2 != null, "version 2 save loads")
	check(old2.products.empty() and old2.finance.total.development == 0, "version 2 migrates without products")
	check(old2.finance.cash == 99000, "version 2 cash intact")
	sim.advance_day(old2)
	check(old2.day == 6, "migrated company still advances")

	# --- a version 3 save written by the marketing build has no products ---------------
	f.open(saves.path, File.WRITE)
	f.store_string(to_json({"version": 3, "name": "Mkt", "founder": "M", "difficulty": "normal",
			"day": 5, "reputation": 12, "cash": 99000, "month": ledger2, "total": ledger2,
			"research_points": 20, "research_active": false, "consulting": false,
			"insolvent": false, "cash_history": [100000], "employees": [Staff.founder("M", 100)],
			"candidates": [], "former": [], "rooms": Office.starting_rooms(cfg), "upgrades": [],
			"condition": 100, "next_id": 1, "batch": 1, "tier": 1,
			"marketing": {"next_campaign_id": 1, "campaigns": [], "next_pr_id": 1, "pr_events": [],
			"reputation": {"customer_trust": 55.0, "technical_credibility": 52.0,
			"public_perception": 50.0, "enterprise_reputation": 48.0, "innovation": 51.0}}}))
	f.close()
	var mkt = saves.load_company()
	check(mkt != null and mkt.products.empty() and mkt.finance.total.development == 0,
			"marketing-only version 3 save loads without products")
	check(mkt != null and mkt.marketing.reputation.customer_trust == 55.0, "marketing state loads alongside products")

	# --- invalid product data is rejected ----------------------------------------------
	f.open(saves.path, File.WRITE)
	var bad = _product(1, "X", "language", "development", 0, [])
	bad.status = "floating"
	var bad_text = to_json({"version": 3, "name": "Bad", "founder": "B", "difficulty": "normal",
			"day": 5, "reputation": 12, "cash": 99000, "month": ledger2, "total": ledger2,
			"research_points": 20, "research_active": false, "consulting": false,
			"insolvent": false, "cash_history": [100000], "employees": [Staff.founder("B", 100)],
			"candidates": [], "former": [], "rooms": Office.starting_rooms(cfg), "upgrades": [],
			"condition": 100, "next_id": 1, "batch": 1, "tier": 1, "products": [bad]})
	f.store_string(bad_text)
	f.close()
	var bak = File.new()
	bak.open(saves.path + ".bak", File.WRITE)
	bak.store_string(bad_text)
	bak.close()
	check(saves.load_company() == null, "invalid product status rejected")
	for suffix in ["", ".bak", ".v1", ".v2"]:
		dir.remove(saves.path + suffix)

	# --- the default start is unchanged --------------------------------------------------
	var fresh = sim.new_company("New", "F", "normal")
	check(fresh.products.empty() and sim.daily_costs(fresh).rent == 60
			and sim.daily_costs(fresh).salaries == 140, "new company starts as before")

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
