extends SceneTree
# A scripted player runs the company for years; checks money, saves and progress along the way.
# Run: godot --no-window -s Tests/run_longplay.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _play(sim, c, saves, days):
	var cfg = sim.office
	for i in days:
		if c.insolvent:
			return
		# Keep one affordable research project running.
		if c.projects.empty():
			for id in cfg.tech.order:
				var t = cfg.tech.techs[id]
				if Research.status(c, cfg, id) == "available" and t.required_researchers == 1 and c.finance.cash > t.research_cost + 20000:
					Research.start(c, cfg, id)
					break
		# Ship a first product once research allows it.
		if c.products.empty() and Products.create(c, sim, "Robot Writer", "language") == "":
			var p = c.products[0]
			for e in Staff.staff(c):
				Products.assign_dev(c, sim, p.id, e.id)
			if Staff.staff(c).empty():
				var message = Staff.hire(c, cfg, c.candidates[0].id)
				if message == "":
					Products.assign_dev(c, sim, p.id, Staff.staff(c)[0].id)
			Products.set_budget(c, sim, p.id, 150)
			Products.start_development(c, sim, p.id)
		for p in c.products:
			if p.status == "ready":
				Products.launch(c, sim, p.id, int(sim.products.categories[p.category].price_reference))
		sim.advance_day(c)
		if c.finance.cash < 0:
			check(false, "negative cash on day %d" % c.day)
			return
		if c.day % 180 == 0:
			check(saves.save(c), "save on day %d" % c.day)
			var loaded = saves.load_company()
			check(loaded != null and loaded.day == c.day and loaded.finance.cash == c.finance.cash
				and loaded.completed.size() == c.completed.size() and loaded.products.size() == c.products.size(), "load on day %d: %s" % [c.day, saves.last_error])

func _init():
	for difficulty in ["easy", "normal", "hard"]:
		var sim = Simulation.new()
		var saves = SaveManager.new()
		saves.path = "user://longplay_%s.json" % difficulty
		var c = sim.new_company("Long " + difficulty, "F", difficulty)
		c.consulting = true
		_play(sim, c, saves, 365 * 6)
		var released = 0
		var revenue = 0
		for p in c.products:
			if p.status == "released":
				released += 1
				revenue += p.revenue_last
		print("%s: day %d, cash %d, researched %d, released %d, last billing %d, broke %s" % [difficulty, c.day, c.finance.cash, c.completed.size(), released, revenue, str(c.insolvent)])
		check(c.completed.size() >= 3, difficulty + " research progresses")
		Directory.new().remove(saves.path)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
