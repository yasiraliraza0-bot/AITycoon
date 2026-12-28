extends SceneTree
# Training data choices and run risk. Run: godot --no-window -s Tests/run_training.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Training = preload("res://Scripts/Products/Training.gd")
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
	c.completed = ["nn_foundations"]
	c.finance.cash = 5000000
	var e = Staff.founder("Dev", 100)
	e.id = 500
	e.role = "developer"
	e.department = "engineering"
	e.salary_per_day = int(sim.office.roles.developer.salary) * 2 # well paid, so nobody resigns mid-test
	c.employees.append(e)
	c.candidates = []
	c.next_id = 501
	Products.create(c, sim, "Model", "language")
	return c

func _ready_to_start(c):
	var p = c.products[0]
	Products.assign_dev(c, sim, p.id, 500)
	Products.set_budget(c, sim, p.id, 150)
	return p

func _until(c, status, limit = 900):
	for i in limit:
		if c.products[0].status == status:
			return true
		sim.advance_day(c)
	return c.products[0].status == status

func _init():
	sim = Simulation.new()
	var c = _company()
	var p = c.products[0]
	var run = p.run
	check(Training.upfront_cost(p) == 0 and Training.quality_modifier(run) == 0.0 and Training.hallucination(run) == 12.0
		and Training.daily_risk(c, sim, p) == 0.0, "a small model on public data is unchanged")
	check(Training.satisfaction_penalty(p) == 0.0 and Training.public_share(run) == 100, "neutral defaults")

	# Data mix.
	check(Training.set_training_mix(c, sim, p.id, "scraped", 60) == "" and run.mix.scraped == 60, "add scraped")
	check(Training.set_training_mix(c, sim, p.id, "licensed", 50) != "", "mix cannot pass 100%")
	check(Training.set_training_mix(c, sim, p.id, "licensed", -10) != "", "no negative share")
	check(Training.set_training_mix(c, sim, p.id, "synthetic", 10) != "" and run.mix.synthetic == 0, "synthetic needs your own model")
	var other = Products.create(c, sim, "Older", "language")
	c.products[1].status = "released"
	check(other == "" and Training.set_training_mix(c, sim, p.id, "synthetic", 30) == "", "synthetic unlocked by a release")
	var low = Training.quality_modifier(run)
	run.mix.scraped = 0
	run.mix.synthetic = 40
	var at_limit = Training.quality_modifier(run)
	run.mix.synthetic = 100
	check(Training.quality_modifier(run) < at_limit, "model collapse above 40% synthetic")
	run.generations = 2
	var third = Training.quality_modifier(run)
	run.generations = 0
	check(third < Training.quality_modifier(run), "collapse worsens each generation")
	run.mix.synthetic = 0
	run.mix.scraped = 60
	check(low > 0 and Training.hallucination(run) > 12.0, "scraped data helps quality but makes up more")
	run.mix.scraped = 0
	run.mix.human = 40
	check(Training.hallucination(run) < 12.0, "human feedback makes up less")
	check(Training.set_training_option(c, sim, p.id, "safety", 2) == "" and Training.hallucination(run) < 8.0
		and Training.quality_modifier(run) < 40 * 0.06, "safety training costs some quality")
	check(Training.set_training_option(c, sim, p.id, "cleaning", 5) != "" and Training.set_training_option(c, sim, p.id, "checkpoints", "daily") != "", "invalid options refused")

	# Up-front bill.
	c = _company()
	p = _ready_to_start(c)
	p.model.model_size = "medium"
	p.run.mix.licensed = 20
	p.run.cleaning = 1
	check(Training.upfront_cost(p) == 10000 + 2 * 1500 * 3 + 1000 * 3, "up-front price")
	c.cloud_payg_units = 100
	c.finance.cash = 500
	check(Products.start_development(c, sim, p.id) != "" and p.status == "draft" and c.finance.cash == 500, "cannot afford the run")
	c.finance.cash = 100000
	check(Products.start_development(c, sim, p.id) == "" and c.finance.cash == 100000 - 22000 and p.total_spent == 22000, "bill paid once")

	# A loss spike stops work and spending until the player decides.
	p.run.incident = "loss_spike"
	p.progress = 40.0
	var spent = c.finance.total.development
	sim.advance_day(c)
	check(p.progress == 40.0 and c.finance.total.development == spent, "paused run neither progresses nor costs")
	check(Products.compute_demand(c, sim) == 0, "paused run frees compute")
	check(Training.resolve_incident(c, sim, p.id, "maybe") != "", "unknown choice refused")
	check(Training.resolve_incident(c, sim, p.id, "lower") == "" and p.run.incident == "" and p.progress < 40.0, "lower the learning rate")
	sim.advance_day(c)
	check(c.finance.total.development > spent, "work resumes")
	p.run.incident = "loss_spike"
	p.progress = 40.0
	Training.resolve_incident(c, sim, p.id, "push")
	check(p.run.incident == "" and (p.progress == 40.0 or p.progress == max(0.0, 40.0 - 0.25 * p.dev_needed)), "push through")

	# Risk grows with size, is seeded, and checkpoints limit the damage.
	var histories = []
	for attempt in 2:
		var t = _company("Same")
		var q = t.products[0]
		q.model.model_size = "massive"
		q.status = "development"
		q.dev_needed = 1000
		var seen = []
		for day in 600:
			q.progress = 500.0
			Training.training_day(t, sim, q)
			if q.run.incident != "":
				seen.append("spike %d" % day)
				q.run.incident = ""
			elif q.progress < 500.0:
				seen.append("hardware %d" % day)
				check(500.0 - q.progress <= 400.0, "loss bounded without checkpoints")
		histories.append(seen)
	check(histories[0] == histories[1] and histories[0].size() > 2, "seeded incidents (%d)" % histories[0].size())
	var safe = _company("Same")
	var q = safe.products[0]
	q.model.model_size = "massive"
	q.status = "development"
	q.dev_needed = 1000
	q.run.checkpoints = "frequent"
	var worst = 0.0
	for day in 600:
		q.progress = 500.0
		Training.training_day(safe, sim, q)
		if q.run.incident == "":
			worst = max(worst, 500.0 - q.progress)
		q.run.incident = ""
	check(worst > 0.0 and worst <= 30.0, "frequent checkpoints lose at most 3%")
	q.run.mix.scraped = 100
	var dirty = Training.daily_risk(safe, sim, q)
	q.run.cleaning = 2
	check(dirty > Training.daily_risk(safe, sim, q), "cleaning stops poisoning")

	# Red team, launch and life after launch.
	c = _company()
	p = _ready_to_start(c)
	p.run.mix.scraped = 100
	check(Products.start_development(c, sim, p.id) == "", "scraped small model starts")
	var reached = _until(c, "ready")
	check(reached, "reaches ready")
	var rate = Training.hallucination(p.run)
	var cash = c.finance.cash
	check(Training.red_team(c, sim, p.id) == "" and p.status == "testing" and c.finance.cash == cash - 3000, "red team")
	check(Training.hallucination(p.run) == rate - 5.0, "red team cuts made-up answers")
	check(_until(c, "ready") and Training.red_team(c, sim, p.id) != "", "only once")
	var perception = c.marketing.reputation.public_perception
	check(Products.launch(c, sim, p.id, 20) == "" and c.marketing.reputation.public_perception == perception - 5.0, "scraping hurts public opinion")
	check(Training.satisfaction_penalty(p) > 0.0, "made-up answers annoy users")
	p.run.red_team = false
	p.run.setback = 20
	p.customers = 1000
	var scandals = 0
	for month in 60:
		c.day += 30
		var before = p.customers
		Training.monthly(c, p)
		scandals += 1 if p.customers < before else 0
		p.customers = 1000
	check(scandals > 0 and p.run.log.size() <= 6, "unreliable models cause scandals (%d)" % scandals)
	p.run.setback = 0
	p.run.mix.scraped = 0
	perception = c.marketing.reputation.public_perception
	check(Training.set_telemetry(c, sim, p.id, true) == "", "telemetry on")
	Training.monthly(c, p)
	check(c.marketing.reputation.public_perception < perception or perception == 0.0, "telemetry costs privacy reputation")

	# Saves.
	var saves = SaveManager.new()
	saves.path = "user://training.json"
	p.run.checkpoints = "regular"
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.products[0].run.telemetry and loaded.products[0].run.checkpoints == "regular"
		and loaded.products[0].run.log.size() == p.run.log.size(), "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	for bad in ["cleaning", "mix"]:
		var broken = data.duplicate(true)
		if bad == "mix":
			broken.products[0].run.mix.scraped = 200
		else:
			broken.products[0].run.cleaning = 9
		f.open(saves.path, File.WRITE)
		f.store_string(to_json(broken))
		f.close()
		Directory.new().remove(saves.path + ".bak")
		check(saves.load_company() == null, "rejects bad " + bad)
	data.products[0].erase("run")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and to_json(loaded.products[0].run) == to_json(Training.defaults()), "older save gets neutral defaults")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
