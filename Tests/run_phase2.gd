extends SceneTree
# Run: godot --no-window -s Tests/run_phase2.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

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

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	# These checks cover room rules, so lift the starting tier's limits (tiers have their own test).
	_unlimit(cfg)
	var c = sim.new_company("Acme", "Ada", "normal")
	check(Office.seats(c, cfg).size() == 2 and c.candidates.size() == 4, "start state")
	check(sim.daily_costs(c).rent == 60 and sim.daily_costs(c).maintenance == 0, "Phase 1 costs unchanged")

	var first = c.candidates[0]
	var cash = c.finance.cash
	check(Staff.hire(c, cfg, first.id) == "", "hire")
	check(c.finance.cash == cash - first.salary_per_day * 20 and c.finance.total.hiring == cash - c.finance.cash, "hiring fee")
	check(sim.daily_costs(c).salaries == 100 + first.salary_per_day, "salary charged")
	check(Staff.hire(c, cfg, c.candidates[0].id) == "", "second hire")
	check(Staff.hire(c, cfg, c.candidates[0].id) != "", "capacity limit")
	check(Office.remove(c, cfg, 1, 0) != "", "cannot remove an occupied desk")
	cash = c.finance.cash
	sim.advance_day(c)
	check(cash - c.finance.cash == sim.daily_costs(c).salaries + sim.daily_costs(c).rent + sim.daily_costs(c).operations, "salaries paid daily")

	check(Office.build(c, cfg, 2, "lab") == "" and Office.build(c, cfg, 2, "lab") != "", "build once per space")
	check(sim.daily_costs(c).rent == 85, "rent rises")
	check(Office.place(c, cfg, 2, 0, "rack") != "", "rack needs server room")
	check(Office.place(c, cfg, 2, 0, "workstation") == "" and sim.daily_costs(c).maintenance == 3, "workstation and upkeep")
	check(Office.expand(c, cfg, 2) == "" and c.rooms[2].items.size() == 6 and sim.daily_costs(c).rent == 110, "expand")
	check(Office.upgrade_desk(c, cfg, 1, 0) == "" and c.rooms[1].items[0] == "workstation", "desk upgrade")
	check(Office.buy_upgrade(c, cfg, "internet") == "" and Office.buy_upgrade(c, cfg, "internet") != "", "facility upgrade")
	cash = c.finance.cash
	check(Office.build(c, cfg, 3, "server") == "" and Office.place(c, cfg, 3, 0, "rack") == "", "server room")
	check(cash - c.finance.cash == 17000, "purchase cost")
	check(Research.capacity(c, cfg) >= 14, "rack adds compute")

	# Every role changes its effect.
	for role in cfg.roles:
		var t = sim.new_company("R", "F", "normal")
		var e = Staff.founder("x", 100)
		e.id = 50
		e.role = role
		e.department = cfg.roles[role].department
		var before = Staff.effects(t, cfg)
		t.employees.append(e)
		var after = Staff.effects(t, cfg)
		for key in cfg.roles[role].effects:
			check(after[key] > before[key], role + " affects " + key)

	var t = sim.new_company("M", "F", "normal")
	Staff.hire(t, cfg, t.candidates[0].id)
	var e = Staff.staff(t)[0]
	var p = Staff.productivity(t, cfg, e, Staff.seating(t, cfg))
	e.morale = 20.0
	check(Staff.productivity(t, cfg, e, Staff.seating(t, cfg)) < p, "morale lowers productivity")
	var salary = e.salary_per_day
	check(Staff.give_raise(t, cfg, e.id) == "" and e.salary_per_day > salary and e.morale == 28.0, "raise")
	var skill = e.skill
	var years = e.experience
	for i in 30:
		sim.advance_day(t)
	check(e.skill == skill + 1 and e.experience == years + 30, "progression")
	e.morale = 0.0
	e.salary_per_day = 1
	t.condition = 0.0
	for i in 40:
		sim.advance_day(t)
	check(Staff.staff(t).empty() and t.former[0].status == "resigned", "low morale resignation")
	check(Office.repair(t, cfg) == "" and t.condition == 100, "repair")

	var id = Staff.staff(c)[0].id
	cash = c.finance.cash
	var pay = Staff.staff(c)[0].salary_per_day
	check(Staff.fire(c, cfg, id) == "" and cash - c.finance.cash == pay * 10, "fire with severance")
	check(Staff.find(c.employees, id) == null and c.former[0].status == "dismissed", "fired record")
	check(Staff.fire(c, cfg, 0) != "", "founder stays")

	var saves = SaveManager.new()
	saves.path = "user://test2.json"
	var dir = Directory.new()
	for suffix in ["", ".bak", ".v1"]:
		dir.remove(saves.path + suffix)
	check(saves.save(c), "save")
	var d = saves.load_company()
	check(d != null and to_json(d.rooms) == to_json(c.rooms) and d.employees.size() == c.employees.size()
		and d.upgrades == c.upgrades and d.finance.total.equipment == c.finance.total.equipment
		and d.candidates.size() == c.candidates.size() and d.next_id == c.next_id, "round trip")
	sim.advance_day(c)
	sim.advance_day(d)
	check(d.finance.cash == c.finance.cash, "same result after load")

	# A save written by the Phase 1 code.
	var ledger = {"revenue": 0, "salaries": 100, "rent": 60, "operations": 25, "research": 0}
	var f = File.new()
	f.open(saves.path, File.WRITE)
	f.store_string(to_json({"version": 1, "name": "Old", "founder": "Ol", "difficulty": "normal", "day": 1,
		"reputation": 10, "employees": [{"name": "Ol", "role": "Founder and AI researcher", "salary_per_day": 100}],
		"cash": 99815, "month": ledger, "total": ledger, "research_points": 7,
		"research_active": true, "consulting": false, "insolvent": false, "cash_history": [100000, 99815]}))
	f.close()
	var old = saves.load_company()
	check(old != null and old.finance.cash == 99815 and old.projects.nn_foundations.progress == 3.5
		and Office.seats(old, cfg).size() == 2 and old.employees[0].id == 0, "Phase 1 save migrates")
	check(saves.save(old) and File.new().file_exists(saves.path + ".v1"), "Phase 1 copy kept")
	for suffix in ["", ".bak", ".v1"]:
		dir.remove(saves.path + suffix)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
