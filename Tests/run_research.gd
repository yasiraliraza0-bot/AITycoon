extends SceneTree
# Run: godot --no-window -s Tests/run_research.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const TechData = preload("res://Scripts/Research/TechData.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _tech(id, needs, extra = {}):
	var t = {"id": id, "name": id, "category": "a", "description": "", "release_year": 2014, "research_cost": 10,
		"research_duration": 10, "prerequisites": needs, "required_researchers": 1, "compute_requirement": 1,
		"difficulty": 1, "effects": {}}
	for key in extra:
		t[key] = extra[key]
	return t

func _bad(list):
	return not TechData.build({"branches": {"a": "A"}, "technologies": list}).errors.empty()

func _researcher(c, id):
	var e = Staff.founder("R%d" % id, 100)
	e.id = id
	c.employees.append(e)
	c.rooms[5] = {"type": "workspace", "level": 1, "items": ["desk", "desk", "desk", "desk"]}
	c.candidates = [] # injected IDs must not clash with candidate IDs
	return e

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	check(cfg.tech.errors.empty() and cfg.tech.branches.size() == 10 and cfg.tech.order.size() >= 40, "data loads")
	var per = {}
	for id in cfg.tech.order:
		var t = cfg.tech.techs[id]
		per[t.category] = per.get(t.category, 0) + 1
		var live = false
		for key in t.effects:
			live = live or not key in ["unlock", "language_quality"]
		check(live, id + " has an effect today")
	for key in cfg.tech.branches:
		check(per.get(key, 0) >= 3, "branch " + key)
	check(not _bad([_tech("x", [])]), "valid data accepted")
	check(_bad([_tech("x", []), _tech("x", [])]), "duplicate")
	check(_bad([_tech("x", ["none"])]), "missing prerequisite")
	check(_bad([_tech("x", ["y"]), _tech("y", ["x"])]), "cycle")
	check(_bad([_tech("x", [], {"research_cost": 0})]), "bad cost")
	check(_bad([_tech("x", [], {"required_researchers": 9})]), "impossible")

	var c = sim.new_company("Acme", "Ada", "normal")
	check(Research.status(c, cfg, "nn_foundations") == "available" and Research.status(c, cfg, "nn_dropout") == "locked", "states")
	for id in cfg.tech.order:
		if cfg.tech.techs[id].release_year > 2014:
			check(Research.status(c, cfg, id) != "available", id + " not available in 2014")
	c.completed = ["nn_foundations"]
	check(Research.status(c, cfg, "nn_dropout") == "waiting", "date gate")
	c.day = 365
	check(Research.status(c, cfg, "nn_dropout") == "available", "date reached")
	c.day = 0
	c.completed = []
	check(Research.start(c, cfg, "tf_transformer") != "", "cannot start locked")

	check(Research.start(c, cfg, "nn_foundations") == "" and c.projects.nn_foundations.team == [0], "start assigns founder")
	var cash = c.finance.cash
	sim.advance_day(c)
	var p = c.projects.nn_foundations
	check(p.progress > 0.9 and p.paid == c.finance.total.research and p.paid >= 150 and c.finance.cash == cash - 225 - p.paid, "expenses")
	Research.pause(c, cfg, "nn_foundations")
	var before = p.progress
	sim.advance_day(c)
	check(p.progress == before and p.team.empty(), "pause")
	Research.resume(c, cfg, "nn_foundations")
	sim.advance_day(c)
	check(p.progress == before, "needs a team")
	check(Research.assign(c, cfg, "nn_foundations", 0) == "", "assign")
	sim.advance_day(c)
	check(p.progress > before, "resume")

	var one = Research.speed(c, cfg, "nn_foundations")
	var a = _researcher(c, 1)
	a.skill = 40
	Research.assign(c, cfg, "nn_foundations", 1)
	var two = Research.speed(c, cfg, "nn_foundations")
	check(two > one, "more researchers, faster")
	a.skill = 90
	check(Research.speed(c, cfg, "nn_foundations") > two, "skill matters")
	a.experience = 3650
	check(Research.speed(c, cfg, "nn_foundations") <= Research.MAX_SPEED, "speed capped")
	_researcher(c, 2)
	_researcher(c, 3)
	Research.assign(c, cfg, "nn_foundations", 2)
	check(Research.assign(c, cfg, "nn_foundations", 3) != "", "team limit")
	Research.unassign(c, cfg, "nn_foundations", 2)
	check(p.team.size() == 2, "unassign")
	var years = a.experience
	sim.advance_day(c)
	check(a.experience == years + 2, "researchers gain experience")
	var lab = Research.speed(c, cfg, "nn_foundations")
	c.rooms[2] = {"type": "lab", "level": 1, "items": ["", "", "", ""]}
	check(Research.speed(c, cfg, "nn_foundations") >= lab, "lab quality")

	var s = sim.new_company("C", "F", "normal")
	s.completed = ["tf_decoder", "infra_distributed"]
	s.day = 365 * 7
	Research.start(s, cfg, "tf_llm")
	for i in range(1, 4):
		_researcher(s, i)
		Research.assign(s, cfg, "tf_llm", i)
	var starved = Research.speed(s, cfg, "tf_llm")
	check(Research.usage(s, cfg) > Research.capacity(s, cfg), "shortage detected")
	check(Research.rent_cloud(s, cfg, 30) == "" and Research.speed(s, cfg, "tf_llm") > starved, "cloud helps")
	check(Research.rent_cloud(s, cfg, 100) != "", "cloud limit")
	sim.advance_day(s)
	check(s.finance.total.cloud == Research.cloud_cost(s, cfg, sim) and s.finance.total.cloud > 0, "cloud billed")

	# A staffed project that cannot afford today's work must not create a metered-cloud charge.
	var idle = sim.new_company("Idle", "F", "normal")
	idle.day = 365 * 7
	idle.completed = ["tf_decoder", "infra_distributed"]
	Research.start(idle, cfg, "tf_llm")
	for i in range(1, 4):
		_researcher(idle, i)
		Research.assign(idle, cfg, "tf_llm", i)
	Research.rent_cloud(idle, cfg, 30)
	idle.finance.cash = 300
	sim.advance_day(idle)
	check(idle.projects.tf_llm.progress == 0.0 and idle.finance.total.cloud == 0,
		"unused PAYG compute is not billed when research cannot afford work")

	var found = 0
	for i in 60:
		var b = sim.new_company("Co%d" % i, "F", "normal")
		Research.start(b, cfg, "ml_stats")
		b.projects.ml_stats.progress = 15.0
		sim.advance_day(b)
		if not b.breakthroughs.empty():
			found += 1
			var again = sim.new_company("Co%d" % i, "F", "normal")
			Research.start(again, cfg, "ml_stats")
			again.projects.ml_stats.progress = 15.0
			sim.advance_day(again)
			check(again.breakthroughs[0].kind == b.breakthroughs[0].kind, "seeded breakthrough")
	check(found > 0 and found < 15, "breakthroughs uncommon (%d of 60)" % found)

	var e = sim.new_company("E", "F", "normal")
	e.consulting = true
	var income = sim.daily_revenue(e)
	e.completed = ["ml_stats"]
	check(sim.daily_revenue(e) > income, "consulting effect")
	e.completed = ["tf_scaling"]
	check(Research.need(e, cfg, "tf_llm") < 40, "efficiency effect")
	e.completed = ["safe_testing"]
	var rep = e.reputation
	for i in 30:
		sim.advance_day(e)
	check(e.reputation == rep + 1, "trust effect")
	e.completed = ["nlp_text"]
	check("text_classifier" in TechEffects.totals(e, cfg).unlock, "unlock list")
	e.completed = []
	e.consulting = false
	Research.start(e, cfg, "ml_stats")
	for i in 40:
		sim.advance_day(e)
	check("ml_stats" in e.completed and e.projects.empty(), "completion")
	Research.start(e, cfg, "safe_testing")
	Research.cancel(e, cfg, "safe_testing")
	check(e.projects.empty(), "cancel")

	var saves = SaveManager.new()
	saves.path = "user://test3.json"
	var dir = Directory.new()
	for suffix in ["", ".bak", ".v2"]:
		dir.remove(saves.path + suffix)
	s.breakthroughs = [{"tech": "ml_stats", "kind": "efficiency", "day": 3}]
	check(saves.save(s), "save")
	var l = saves.load_company()
	check(l != null and l.completed == s.completed and to_json(l.projects) == to_json(s.projects) and l.cloud == 30
		and l.breakthroughs.size() == 1 and l.research_log.size() == s.research_log.size()
		and l.finance.total.research == s.finance.total.research, "round trip")
	sim.advance_day(s)
	sim.advance_day(l)
	check(abs(l.finance.cash - s.finance.cash) <= 1 and abs(l.projects.tf_llm.progress - s.projects.tf_llm.progress) < 0.001, "same after load")
	# Turn it into a version 2 save.
	var f = File.new()
	f.open(saves.path, File.READ)
	var d = parse_json(f.get_as_text())
	f.close()
	for key in ["completed", "projects", "breakthroughs", "research_log", "cloud"]:
		d.erase(key)
	d.month.erase("compute")
	d.total.erase("compute")
	d.version = 2
	d.research_points = 60
	d.research_active = true
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(d))
	f.close()
	var old = saves.load_company()
	check(old != null and old.projects.nn_foundations.progress == 30.0 and old.employees.size() == s.employees.size()
		and old.tier == s.tier and old.finance.cash == int(d.cash), "version 2 migrates")
	check(saves.save(old) and f.file_exists(saves.path + ".v2"), "version 2 copy kept")
	for suffix in ["", ".bak", ".v2"]:
		dir.remove(saves.path + suffix)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
