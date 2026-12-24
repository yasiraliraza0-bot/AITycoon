extends SceneTree
# Run: godot --no-window -s Tests/run_news.gd
# Covers the news schedule: validation, windows, multipliers, simulation
# integration and save/load determinism across an active effect.

const Research = preload("res://Scripts/Research/Research.gd")
const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const News = preload("res://Scripts/Simulation/News.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _write(path, text):
	var f = File.new()
	f.open(path, File.WRITE)
	f.store_string(text)
	f.close()

const FIXTURE = """{"events": [
	{"day": 10, "category": "market", "headline": "Pilot budgets open", "text": "Clients spend.",
		"effect": {"kind": "consulting_demand", "multiplier": 1.25, "days": 5}},
	{"day": 12, "category": "hardware", "headline": "Cheap accelerators", "text": "Hardware costs less.",
		"effect": {"kind": "research_cost", "multiplier": 0.8, "days": 3}},
	{"day": 20, "category": "funding", "headline": "Funding wave", "text": "Money everywhere.",
		"effect": {"kind": "consulting_demand", "multiplier": 1.5, "days": 10}},
	{"day": 25, "category": "funding", "headline": "Second wave", "text": "More money.",
		"effect": {"kind": "consulting_demand", "multiplier": 1.2, "days": 10}},
	{"day": 40, "category": "market", "headline": "Boom one", "text": "Everything rises.",
		"effect": {"kind": "consulting_demand", "multiplier": 2.5, "days": 5}},
	{"day": 42, "category": "market", "headline": "Boom two", "text": "Still rising.",
		"effect": {"kind": "consulting_demand", "multiplier": 2.5, "days": 5}},
	{"day": -5, "category": "market", "headline": "Before time", "text": "Invalid day."},
	{"day": 50, "category": "weather", "headline": "Bad category", "text": "Invalid category."},
	{"day": 50, "category": "market", "headline": "Wild multiplier", "text": "Out of bounds.",
		"effect": {"kind": "consulting_demand", "multiplier": 9, "days": 5}},
	{"day": 50, "text": "No headline", "category": "market"},
	{"day": 50, "category": "market", "headline": "Half effect", "text": "Effect lacks days.",
		"effect": {"kind": "research_cost", "multiplier": 1.1}},
	42
]}"""

func _init():
	# The shipped schedule.
	var news = News.new()
	check(news.events.size() >= 20, "shipped events load")
	var last = -1
	var kinds = []
	for e in news.events:
		check(e.day >= last, "events sorted by day")
		last = e.day
		check(typeof(e.headline) == TYPE_STRING and not e.headline.empty() and not e.text.empty(), "event text")
		if e.effect != null and not e.effect.kind in kinds:
			kinds.append(e.effect.kind)
	check(kinds.has("consulting_demand") and kinds.has("research_cost"), "both effect kinds shipped")
	# The opening stays quiet so the existing deterministic tests hold.
	check(news.consulting_multiplier(99) == 1.0 and news.research_multiplier(99) == 1.0, "quiet opening")
	check(News.new("user://news_missing_file.json").events.empty(), "missing file tolerated")

	# A controlled schedule.
	var path = "user://test_news.json"
	_write(path, FIXTURE)
	var n2 = News.new(path)
	check(n2.events.size() == 6, "invalid entries skipped")
	check(n2.consulting_multiplier(9) == 1.0, "before the window")
	check(n2.consulting_multiplier(10) == 1.25, "first day of the window")
	check(n2.consulting_multiplier(14) == 1.25, "last day of the window")
	check(n2.consulting_multiplier(15) == 1.0, "after the window")
	check(n2.research_multiplier(11) == 1.0 and n2.research_multiplier(12) == 0.8 and n2.research_multiplier(15) == 1.0, "research window")
	check(abs(n2.consulting_multiplier(25) - 1.8) < 0.0001, "overlaps multiply")
	check(n2.consulting_multiplier(43) == 4.0, "multipliers stay clamped")
	check(n2.published(9).empty() and n2.published(12).size() == 2, "published events")
	check(n2.published(12)[0].day == 12 and n2.published(12)[1].day == 10, "newest first")
	check(n2.latest(12, 1).size() == 1 and n2.latest(12, 1)[0].day == 12, "latest count")
	check(n2.latest(12, 1, 1).size() == 1 and n2.latest(12, 1, 1)[0].day == 10, "latest offset")
	var overlap = n2.active_effect_groups(25)
	check(overlap.size() == 1 and abs(overlap[0].multiplier - 1.8) < 0.0001, "combined effect group")
	check(overlap[0].sources.size() == 2, "combined effect sources")
	var capped = n2.active_effect_groups(43)
	check(capped.size() == 1 and capped[0].multiplier == 4.0, "combined group respects clamp")
	check(n2.active_effects(9).empty(), "no effects early")
	var at13 = n2.active_effects(13)
	check(at13.size() == 2 and at13[0].until >= 13, "active effects listed")

	# Integration with the daily rules.
	var sim = Simulation.new()
	sim.news = n2
	var c = sim.new_company("N", "F", "normal")
	c.consulting = true
	for i in 10:
		sim.advance_day(c)
	check(c.finance.cash == 100405, "consulting demand raises revenue")
	var r = sim.new_company("R", "F", "normal")
	Research.start(r, sim.office, "nn_foundations")
	for i in 12:
		sim.advance_day(r)
	check(r.finance.total.research == 11 * 150 + 120, "research cost follows events")

	# Save and load inside an active effect window.
	var saves = SaveManager.new()
	saves.path = "user://test_news_save.json"
	var dir = Directory.new()
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)
	check(saves.save(c), "save during effect")
	var loaded = saves.load_company()
	for i in 5:
		sim.advance_day(c)
		sim.advance_day(loaded)
	check(loaded.finance.cash == c.finance.cash, "same result after load")
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)

	var default = Simulation.new()
	check(default.news.events.size() == news.events.size(), "simulation ships the news")
	var q = default.new_company("Q", "F", "normal")
	q.consulting = true
	default.advance_day(q)
	check(q.finance.cash == 100035, "default opening unchanged")

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
