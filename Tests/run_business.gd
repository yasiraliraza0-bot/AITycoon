extends SceneTree
# Ways of selling, ventures and idle servers. Run: godot --no-window -s Tests/run_business.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

var failures = 0
var checks = 0
var sim

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _company(title = "Biz", category = "language", quality = 60.0):
	var c = sim.new_company(title, "F", "normal")
	c.completed = ["nn_foundations"]
	c.finance.cash = 5000000
	Products.create(c, sim, "Model", "language")
	var p = c.products[0]
	p.category = category
	p.status = "released"
	p.price = 20
	p.quality = quality
	p.launched_day = 0
	p.customers = 1000
	return c

func _init():
	sim = Simulation.new()
	var c = _company()
	var p = c.products[0]
	check(Business.extra_revenue(c, sim, p, 1.0) == 0 and Business.growth_factor(c, p) == 1.0
		and Business.load_factor(c, p) == 1.0 and Business.subscription_factor(p) == 1.0, "nothing switched on, nothing changes")
	var demand = Products.compute_demand(c, sim)

	# Tiers and ads.
	check(Business.estimate(c, sim, p, "ads", 1.0) > 0 and Business.estimate(c, sim, p, "white_label", 1.0) > 0
		and not p.sales.ads and not p.sales.free_tier and Business.extra_revenue(c, sim, p, 1.0) == 0, "estimates change nothing")
	check(Business.set_sale(c, sim, p.id, "ads", true) != "", "ads need a free tier")
	check(Business.set_sale(c, sim, p.id, "free_tier", true) == "" and Business.growth_factor(c, p) == 1.25
		and Products.compute_demand(c, sim) == demand * 2, "free tier grows and loads servers")
	check(Business.set_sale(c, sim, p.id, "ads", true) == "" and Business.extras(c, sim, p, 1.0).ads == 3000 * 20 * 0.03
		and Business.satisfaction_change(p) < 0, "ads earn and annoy")
	Business.set_sale(c, sim, p.id, "free_tier", false)
	check(not p.sales.ads and Products.compute_demand(c, sim) == demand, "stopping the tier stops ads")
	check(Business.set_sale(c, sim, p.id, "ultra", true) != "", "ultra needs quality")
	p.quality = 80.0
	check(Business.set_sale(c, sim, p.id, "ultra", true) == "" and Business.extras(c, sim, p, 1.0).ultra == 30 * 20 * 9, "ultra plan")
	p.quality = 60.0
	check(Business.extras(c, sim, p, 1.0).ultra == 0, "ultra pauses when the model is not good enough")
	check(Business.set_sale(c, sim, p.id, "white_label", true) == "" and Business.extras(c, sim, p, 1.0).white_label > 0
		and Business.growth_factor(c, p) < 1.0, "white label")
	check(Business.set_sale(c, sim, p.id, "nonsense", true) != "" and Business.set_sale(c, sim, 999, "ultra", true) != "", "bad requests")

	# API and dynamic pricing.
	c = _company("Api")
	p = c.products[0]
	check(Business.set_sale(c, sim, p.id, "api", "low") == "" and Products.compute_demand(c, sim) > demand, "API uses compute")
	var full = Business.extras(c, sim, p, 1.0).api
	check(full > 0 and Business.extras(c, sim, p, 0.4).api < full, "an overloaded cluster earns less")
	check(Business.best_api_level(c, 390, p, 0.4) == "high", "when busy, automatic pricing charges more")
	Business.set_sale(c, sim, p.id, "api", "standard")
	var standard = Business.extras(c, sim, p, 1.0).api
	c.rivals.companies.northlight.war_until = c.day + 30
	c.rivals.companies.northlight.war_in = "language"
	check(Business.extras(c, sim, p, 1.0).api < standard, "price war hurts the API")
	Business.set_sale(c, sim, p.id, "api", "low")
	check(Business.extras(c, sim, p, 1.0).api == full, "the cheapest price is unaffected")
	check(Business.set_sale(c, sim, p.id, "api", "auto") == "" and Business.extras(c, sim, p, 1.0).api > 0, "automatic pricing")

	# Open weights.
	var health = c.rivals.companies.northlight.health
	var perception = c.marketing.reputation.public_perception
	check(Business.open_weights(c, sim, p.id) == "" and p.sales.api == "off" and Business.subscription_factor(p) == 0.6, "open weights")
	check(c.rivals.companies.northlight.health == health - 8 and c.marketing.reputation.public_perception > perception, "goodwill and weaker rivals")
	check(Business.open_weights(c, sim, p.id) != "" and Business.set_sale(c, sim, p.id, "api", "low") != "", "cannot be undone")

	# Extra income reaches the books once a month.
	c = _company("Books")
	p = c.products[0]
	Business.set_sale(c, sim, p.id, "white_label", true)
	var cash = c.finance.cash
	c.day = 40
	Products.monthly(c, sim)
	check(p.revenue_last > p.customers * p.price and c.finance.cash == cash + p.revenue_last
		and Board.monthly_revenue(c) == p.revenue_last, "billed with subscriptions")

	# Viral moments.
	c = _company("Viral")
	p = c.products[0]
	var went = false
	for month in 200:
		c.day += 30
		var before = p.customers
		Business.product_month(c, p)
		if p.customers > before:
			went = true
			check(Business.load_factor(c, p) == 2.0, "viral traffic loads servers")
			break
	check(went, "products can go viral")

	# Ventures.
	c = _company("Ventures", "language", 45.0)
	p = c.products[0]
	check(Business.launch_venture(c, sim, "coding") != "" and Business.launch_venture(c, sim, "plugins") != "", "requirements hold")
	cash = c.finance.cash
	demand = sim.compute_demand(c)
	check(Business.launch_venture(c, sim, "chatbot") == "" and c.finance.cash == cash - 30000, "launch chatbot")
	check(sim.compute_demand(c) == demand + 6 and Business.growth_factor(c, p) > 1.0, "chatbot uses compute and brings users")
	check(Business.launch_venture(c, sim, "chatbot") != "", "once only")
	cash = c.finance.cash
	Business.monthly(c, sim, 1.0)
	var income = Business.venture_income(c, sim, "chatbot")
	check(income > 0 and c.finance.cash == cash - 2000 + income and c.business.last_income == income
		and Board.monthly_revenue(c) == income, "monthly income and upkeep")
	check(Business.venture_income(c, sim, "chatbot", 0.5) < income, "overload cuts venture income")
	c.finance.cash = 10
	Business.monthly(c, sim, 1.0)
	check(c.business.ventures.empty() and c.finance.cash == 10, "closes without creating debt")
	c = _company("Gov", "language", 70.0)
	c.day = 365 * 6
	var e = Staff.founder("Dev", 300)
	e.id = 80
	e.morale = 70.0
	c.employees.append(e)
	check(Business.launch_venture(c, sim, "government") == "" and e.morale == 55.0, "staff dislike defence work")
	check(Business.close_venture(c, sim, "government") == "" and Business.close_venture(c, sim, "government") != "", "close")

	# Renting out idle servers.
	c = _company("Rent")
	check(Business.rent_income(c, sim) == 0, "nothing to rent without servers")
	var summary = Infrastructure.summary(c, sim.hardware, 0.0)
	check(summary.has("server_capacity") and summary.has("baseline"), "capacity summary")
	check(Business.set_rent(c, sim, true) == "" and c.business.rent, "switch renting on")

	# Saves.
	c = _company("Saved")
	p = c.products[0]
	Business.set_sale(c, sim, p.id, "free_tier", true)
	Business.set_sale(c, sim, p.id, "api", "auto")
	Business.launch_venture(c, sim, "chatbot")
	var saves = SaveManager.new()
	saves.path = "user://business.json"
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.products[0].sales.api == "auto" and loaded.products[0].sales.free_tier
		and loaded.business.ventures.has("chatbot"), "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	var broken = data.duplicate(true)
	broken.products[0].sales.api = "free"
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(broken))
	f.close()
	Directory.new().remove(saves.path + ".bak")
	check(saves.load_company() == null, "rejects an unknown API price")
	data.erase("business")
	data.products[0].erase("sales")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and loaded.business.empty() and loaded.products[0].sales.api == "off", "older save loads")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
