extends SceneTree
# Rival companies. Run: godot --no-window -s Tests/run_rivals.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

var failures = 0
var checks = 0
var sim

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _company(title = "T"):
	var c = sim.new_company(title, "F", "normal")
	c.finance.cash = 5000000
	c.candidates = []
	return c

func _person(c, id, skill):
	var e = Staff.founder("E%d" % id, 300)
	e.id = id
	e.role = "developer"
	e.department = "engineering"
	e.skill = skill
	c.employees.append(e)
	c.next_id = int(max(c.next_id, id + 1))
	return e

func _product(c, status = "released", quality = 50.0):
	c.completed = ["nn_foundations"]
	Products.create(c, sim, "Model %d" % c.products.size(), "language")
	var p = c.products[c.products.size() - 1]
	p.status = status
	p.quality = quality
	p.price = 20
	p.launched_day = c.day if status == "released" else -1
	return p

func _months(c, n):
	for i in n:
		c.day += 30
		Rivals.monthly(c, sim)

func _init():
	sim = Simulation.new()
	var c = _company()
	var s = Rivals.state(c)
	check(s.companies.size() == 2 and s.companies.has("northlight") and s.companies.has("meridian"), "two rivals in 2014")
	var before = s.companies.northlight.scores.language
	_months(c, 30)
	check(s.companies.has("vantage") and s.companies.has("opencircuit"), "new rivals arrive in later years")
	check(s.companies.northlight.scores.language > before, "rivals improve")
	_months(c, 400)
	var capped = true
	for id in s.companies:
		for value in s.companies[id].scores.values():
			capped = capped and value <= Rivals.MAX_SCORE
	check(capped and s.log.size() <= Rivals.LOG_LIMIT, "scores and log stay bounded")

	var a = _company("Same")
	var b = _company("Same")
	_months(a, 60)
	_months(b, 60)
	check(to_json(a.rivals) == to_json(b.rivals), "same company and days, same rivals")

	# Market effect.
	c = _company()
	var p = _product(c, "released", 45.0)
	check(Rivals.market_factor(c, sim, p) == 1.0, "weak early rivals change nothing")
	c.rivals.companies.northlight.scores.language = 70.0
	check(Rivals.market_factor(c, sim, p) < 1.0, "trailing slows growth")
	p.quality = 90.0
	check(Rivals.market_factor(c, sim, p) == 1.1, "leading a strong field helps")
	c.rivals.companies.northlight.war_until = c.day + 30
	c.rivals.companies.northlight.war_in = "language"
	check(not Rivals.at_war(c, "coding"), "a price war stays in its own market")
	check(abs(Rivals.market_factor(c, sim, p) - 1.1 * 0.75) < 0.001, "rival price war")
	check(Products.set_price(c, sim, p.id, 10) == "" and Rivals.market_factor(c, sim, p) == 1.1, "cutting price answers a price war")
	check(Products.set_price(c, sim, p.id, 0) != "", "price must be positive")
	var board = Rivals.leaderboard(c, sim, "language")
	check(board[0].mine and board.size() == 2, "leaderboard ranks your product")

	# Your own price war drains rivals.
	var health = c.rivals.companies.northlight.health
	_months(c, 3)
	check(c.rivals.companies.northlight.health < health, "undercutting squeezes a rival")
	_months(c, 40)
	check(c.rivals.companies.northlight.status == "closed", "a squeezed rival closes")

	# Poaching of your staff.
	c = _company()
	var e = _person(c, 50, 80)
	check(Rivals.make_offer(c, sim, "northlight") and c.rivals.offers.size() == 1, "offer for the best person")
	check(not Rivals.make_offer(c, sim, "northlight"), "one offer per rival")
	var offer = c.rivals.offers[0]
	var cash = c.finance.cash
	check(Rivals.counter_offer(c, sim, offer.id) == "" and e.salary_per_day == 375 and c.finance.cash == cash - 300 * 60
		and c.rivals.offers.empty(), "counter-offer keeps them")
	Rivals.make_offer(c, sim, "northlight")
	c.day += Rivals.OFFER_DAYS - 1
	Rivals.daily(c, sim)
	check(Staff.find(c.employees, 50) != null, "still here before the deadline")
	c.day += 1
	Rivals.daily(c, sim)
	check(Staff.find(c.employees, 50) == null and c.former[0].status == "poached", "unanswered offer is accepted")
	_person(c, 51, 80)
	Rivals.make_offer(c, sim, "meridian")
	check(Rivals.let_go(c, sim, c.rivals.offers[0].id) == "" and Staff.find(c.employees, 51) == null, "let them go")

	# Poaching and buying rivals.
	c = _company()
	var score = c.rivals.companies.northlight.scores.language
	cash = c.finance.cash
	var bonus = Rivals.signing_bonus(sim, c.rivals.companies.northlight)
	check(Rivals.poach_researcher(c, sim, "northlight") == "" and c.finance.cash == cash - bonus
		and Staff.staff(c).size() == 1 and Staff.staff(c)[0].skill >= 80, "poach a star")
	check(c.rivals.companies.northlight.scores.language == score - 3.0, "rival weakened")
	check(Rivals.acquire(c, sim, "meridian") != "", "healthy rivals do not sell")
	c.rivals.companies.meridian.health = 30.0
	check(Rivals.acquire(c, sim, "meridian") == "" and c.rivals.companies.meridian.status == "acquired"
		and Staff.staff(c).size() == 2, "buy a struggling rival with the free desk")
	check(Rivals.poach_researcher(c, sim, "northlight") != "", "no free desk")
	check(Rivals.acquire(c, sim, "meridian") != "", "cannot buy twice")

	# Chip deal.
	c = _company()
	check(Rivals.chip_deal(c, sim) != "", "no deals before 2016")
	var slow = _company("Chips")
	var fast = _company("Chips")
	slow.day = 365 * 2 + 10
	fast.day = slow.day
	Rivals.ensure(slow, sim)
	Rivals.ensure(fast, sim)
	check(Rivals.chip_deal(slow, sim) == "" and Rivals.chip_deal(slow, sim) != "", "one deal at a time")
	var start = fast.rivals.companies.northlight.scores.language
	_months(slow, 5)
	_months(fast, 5)
	check(slow.rivals.companies.northlight.scores.language - start < fast.rivals.companies.northlight.scores.language - start, "deal slows rivals")

	# Benchmarks, shadow drop, copying.
	c = _company()
	p = _product(c, "released", 50.0)
	check(Rivals.cheat_benchmarks(c, sim, p.id) == "" and Rivals.score(p) == 58.0, "cheating inflates the score")
	var credibility = c.marketing.reputation.technical_credibility
	for month in 80:
		c.day += 30
		Rivals.product_month(c, p)
	check(p.bench.caught and not p.bench.gamed and c.marketing.reputation.technical_credibility == credibility - 25.0, "cheating is found out")
	var ready = _product(c, "ready", 80.0)
	check(Rivals.shadow_drop(c, sim, ready.id) == "" and ready.bench.hit, "a strong shadow drop tops the board")
	check(Rivals.shadow_drop(c, sim, ready.id) != "", "one shadow drop")
	check(Products.launch(c, sim, ready.id, 20) == "" and ready.customers > 0, "launch hype")
	var weak = _product(c, "ready", 5.0)
	Rivals.shadow_drop(c, sim, weak.id)
	check(weak.bench.shadow and not weak.bench.hit, "a weak shadow drop falls flat")
	var factor = Rivals.market_factor(c, sim, p)
	check(Rivals.set_rate_limit(c, sim, p.id, true) == "" and Rivals.market_factor(c, sim, p) < factor, "rate limits cost a little growth")

	# A decade of play raises offers and news without breaking anything.
	c = _company()
	_person(c, 60, 90)
	p = _product(c, "released", 75.0)
	var offers = 0
	var copied = false
	for month in 120:
		c.day += 30
		Rivals.monthly(c, sim)
		offers += c.rivals.offers.size()
		for offer_now in c.rivals.offers.duplicate():
			Rivals.counter_offer(c, sim, offer_now.id)
		for entry in c.rivals.log:
			copied = copied or "trained on answers" in entry.text
	check(offers > 0 and copied and Staff.find(c.employees, 60) != null, "rivals recruit and copy over time (%d offers)" % offers)

	# Saves.
	var saves = SaveManager.new()
	saves.path = "user://rivals.json"
	Rivals.make_offer(c, sim, "northlight")
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.rivals.offers.size() == c.rivals.offers.size()
		and loaded.rivals.companies.size() == c.rivals.companies.size()
		and abs(loaded.rivals.companies.vantage.scores.language - c.rivals.companies.vantage.scores.language) < 0.01
		and loaded.products[0].bench.caught == p.bench.caught, "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	var broken = data.duplicate(true)
	broken.rivals.companies.northlight.scores.language = 500
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(broken))
	f.close()
	Directory.new().remove(saves.path + ".bak")
	check(saves.load_company() == null, "rejects an impossible rival score")
	data.erase("rivals")
	for product in data.products:
		product.erase("bench")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and loaded.rivals.empty(), "older save loads")
	Rivals.ensure(loaded, sim)
	check(loaded.rivals.companies.has("northlight"), "rivals appear in an older save")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
