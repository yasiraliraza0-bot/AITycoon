extends SceneTree
# Run: godot --no-window -s Tests/run_tests.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const TimeManager = preload("res://Scripts/Managers/TimeManager.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

var failures = 0
var checks = 0
var ticks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _tick():
	ticks += 1

func _write(path, text):
	var f = File.new()
	f.open(path, File.WRITE)
	f.store_string(text)
	f.close()

func _init():
	var sim = Simulation.new()
	var c = sim.new_company(" Acme ", "Ada", "normal")
	check(c.name == "Acme" and c.finance.cash == 100000, "new company")
	check(Calendar.text(0) == "1 January 2014" and Calendar.text(31) == "1 February 2014", "calendar")

	sim.advance_day(c)
	check(c.finance.cash == 99815, "one day of costs")
	c.consulting = true
	sim.advance_day(c)
	check(c.finance.cash == 99850, "consulting revenue")
	Research.start(c, sim.office, "nn_foundations")
	sim.advance_day(c)
	check(c.projects.nn_foundations.progress > 0 and c.finance.total.research > 0, "research progresses and costs")
	c.consulting = false
	for i in 100:
		sim.advance_day(c)
	print("Research debug: completed=", c.completed, " projects=", c.projects, " rep=", c.reputation, " speed=", Research.speed(c, sim.office, "nn_foundations") if c.projects.has("nn_foundations") else -1, " cash=", c.finance.cash)
	check("nn_foundations" in c.completed and c.projects.empty() and c.reputation >= 55, "research completes once")
	var spent = c.finance.total.research
	sim.advance_day(c)
	check(c.finance.total.research == spent, "research spend stops when done")
	check(c.cash_history.size() == 90, "history capped")
	var t = c.finance.total
	check(c.finance.cash == 100000 + t.revenue - c.finance.expenses_of(t), "ledger reconciles")
	check(not c.finance.spend("research", c.finance.cash + 1), "no overspending")

	var poor = sim.new_company("P", "Q", "hard")
	poor.finance.cash = 250
	Research.start(poor, sim.office, "nn_foundations")
	sim.advance_day(poor)
	check(poor.finance.cash == 19 and not poor.insolvent and poor.projects.nn_foundations.progress == 0, "research waits without cash")
	sim.advance_day(poor)
	check(poor.finance.cash == 0 and poor.insolvent, "insolvency")
	sim.advance_day(poor)
	check(poor.day == 2, "insolvent company stops")

	var saves = SaveManager.new()
	saves.path = "user://test_save.json"
	var dir = Directory.new()
	for suffix in ["", ".bak", ".tmp"]:
		dir.remove(saves.path + suffix)
	check(not saves.has_save() and saves.load_company() == null, "missing save")
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.name == "Acme" and loaded.day == c.day
		and loaded.finance.cash == c.finance.cash and loaded.finance.total.research == t.research
		and loaded.completed == c.completed and loaded.employees[0].name == "Ada"
		and loaded.cash_history == c.cash_history, "round trip")
	sim.advance_day(c)
	sim.advance_day(loaded)
	check(loaded.finance.cash == c.finance.cash, "same result after load")
	check(saves.save(loaded), "second save")
	_write(saves.path, "{broken")
	check(saves.load_company() != null, "falls back to backup")
	for bad in ["", "[1]", "{}", "{\"version\": 1, \"day\": -5}"]:
		_write(saves.path, bad)
		_write(saves.path + ".bak", bad)
		check(saves.load_company() == null, "rejects " + bad)
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)

	var clock = TimeManager.new()
	clock.connect("day_elapsed", self, "_tick")
	clock.speed = 1
	clock.advance(2.9)
	check(ticks == 0, "no early tick")
	clock.advance(0.1)
	check(ticks == 1, "3 seconds is one day")
	clock.speed = 5
	clock.advance(3.0)
	check(ticks == 6, "5x speed")
	clock.speed = 0
	clock.advance(30.0)
	check(ticks == 6, "paused")
	clock.free()

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
