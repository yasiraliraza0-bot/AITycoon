extends SceneTree
# godot --no-window -s Tests/run_production.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _init():
	var sim = Simulation.new()
	var c = sim.new_company("P", "F", "normal")
	check(Pipeline.bonus(c) == 0.0 and sim.compute_demand(c) == 0.0, "starts empty")
	for type in ["source", "cleaner", "gpu", "trainer", "evaluator"]:
		check(Pipeline.add(c, sim.office.tech, type, 0, 0) == "", "add " + type)
	check(c.finance.cash == 76000, "nodes paid")
	check(Pipeline.link(c, 1, 4) != "" and Pipeline.link(c, 1, 0) != "", "wrong types rejected")
	for l in [[1, 2], [2, 4], [3, 4], [4, 5], [5, 0]]:
		check(Pipeline.link(c, l[0], l[1]) == "", "link")
	var f = Pipeline.flow(c)
	check(f.compute == 6.0 and f.power == 7.5, "slowest step limits, evaluator boosts")
	sim.advance_day(c)
	check(c.pipeline.power == 7.5 and c.finance.total.research == 145, "trains and pays upkeep")
	c.extra_compute_demand = 14.0 # demand 20 against capacity 10
	sim.advance_day(c)
	check(abs(c.pipeline.power - 11.25) < 0.001, "short compute slows training")
	Pipeline.unlink(c, 3, 4)
	check(Pipeline.flow(c).power == 0.0, "no compute, no training")
	Pipeline.link(c, 3, 4)

	var d = sim.new_company("D", "F", "normal")
	d.finance.cash = 500000
	var tech = sim.office.tech
	check(Pipeline.add(d, tech, "trainer_coding", 0, 0) != "" and d.pipeline.nodes.empty(), "coding locked until researched")
	d.completed = ["nlp_text", "gen_code"]
	for type in ["source", "cleaner", "gpu", "trainer_coding", "evaluator"]:
		check(Pipeline.add(d, tech, type, 0, 0) == "", "add " + type)
	for l in [[1, 2], [2, 4], [3, 4], [4, 5], [5, 0]]:
		check(Pipeline.link(d, l[0], l[1]) == "", "domain link")
	Pipeline.advance_day(d, 1.0)
	check(d.pipeline.skills.get("coding", 0.0) == 7.5, "evaluated coding training counts as coding")
	check(Pipeline.bonus(d, "coding") > 0.0 and Pipeline.bonus(d, "language") == 0.0, "coding helps only coding")

	var saves = SaveManager.new()
	saves.path = "user://test_production.json"
	var dir = Directory.new()
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.pipeline.nodes.size() == 5 and loaded.pipeline.links.size() == 5
			and abs(loaded.pipeline.power - c.pipeline.power) < 0.001, "pipeline survives loading")
	check(Pipeline.load_state({"nodes": [], "links": [[1, 0]], "power": 0}) == null, "rejects a dangling link")
	check(Pipeline.sell(c, 4) == "" and c.pipeline.links.size() == 2, "selling removes its wires")
	dir.remove(saves.path)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
