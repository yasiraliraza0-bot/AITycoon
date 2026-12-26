extends SceneTree
# Run after importing assets: godot --no-window -s Tests/run_tiers.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	check(cfg.tiers.size() == 10, "ten tiers")
	var seen = []
	for i in cfg.tiers.size():
		var t = cfg.tiers[i]
		var path = Tiers.image_path(t)
		var texture = load(path) if ResourceLoader.exists(path) else null
		check(texture != null and texture.get_size() == Vector2(1344, 756) and not path in seen, "image " + path)
		check(path.find("tier_%d_" % (i + 1)) >= 0, "image order " + path)
		seen.append(path)
		if i > 0:
			for key in ["cost", "rent", "upkeep", "staff", "bonus"]:
				check(t[key] > cfg.tiers[i - 1][key], "%s grows at tier %d" % [key, i + 1])
			check(t.need_staff <= cfg.tiers[i - 1].staff, "tier %d is reachable by staff" % (i + 1))

	for t in cfg.tiers:
		check(ResourceLoader.exists("res://Assets/Offices/main/%s.webp" % t.image), "cut-out " + t.image)
	for model in sim.hardware.data_centers.values():
		check(model.images.size() == model.levels.size(), "a picture per level: " + model.label)
		for image in model.images:
			check(ResourceLoader.exists("res://Assets/DataCenters/%s.webp" % image), "data center picture " + image)

	var c = sim.new_company("T", "F", "normal")
	check(c.tier == 1, "starts in garage")
	check(Office.build(c, cfg, 2, "lab") != "" and Office.expand(c, cfg, 1) != "", "garage limits")
	check(Tiers.upgrade(c, cfg) != "" and c.tier == 1 and c.finance.cash == 100000, "requirements enforced")
	Staff.hire(c, cfg, c.candidates[0].id)
	Staff.hire(c, cfg, c.candidates[0].id)
	c.completed = ["nn_foundations"]
	var cash = c.finance.cash
	c.finance.cash = 29999
	check(Tiers.upgrade(c, cfg) != "" and c.finance.cash == 29999, "cannot afford")
	c.finance.cash = cash
	var rent = sim.daily_costs(c).rent
	var p = Staff.productivity(c, cfg, Staff.staff(c)[0], Staff.seating(c, cfg))
	check(Tiers.upgrade(c, cfg) == "" and c.tier == 2, "upgrade")
	check(c.finance.cash == cash - 30000, "cost deducted")
	check(sim.daily_costs(c).rent == rent + 130 and sim.daily_costs(c).maintenance == 18, "running costs rise")
	check(Staff.productivity(c, cfg, Staff.staff(c)[0], Staff.seating(c, cfg)) > p, "productivity bonus")
	check(Tiers.hired(c) == 2 and c.completed == ["nn_foundations"] and Office.seats(c, cfg).size() == 2, "nothing lost")
	check(Office.build(c, cfg, 2, "meeting") == "" and Office.build(c, cfg, 3, "meeting") != "", "room limit")

	Office.place(c, cfg, 2, 0, "table")
	for i in 2:
		Office.place(c, cfg, 1, 2 + i, "desk")
		Staff.hire(c, cfg, c.candidates[0].id)
	Staff.refresh_candidates(c, cfg)
	c.tier = 1
	check(Staff.hire(c, cfg, c.candidates[0].id) == "This office is full. Move to a bigger one.", "staff cap")
	c.tier = 2

	var saves = SaveManager.new()
	saves.path = "user://test_tiers.json"
	var dir = Directory.new()
	for suffix in ["", ".bak"]:
		dir.remove(saves.path + suffix)
	check(saves.save(c) and saves.load_company().tier == 2, "tier saved")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	for bad in [0, 11]:
		data.tier = bad
		f.open(saves.path, File.WRITE)
		f.store_string(to_json(data))
		f.close()
		dir.remove(saves.path + ".bak")
		check(saves.load_company() == null, "rejects tier %d" % bad)
	# Phase 2 save: no tier field. It gets a tier that holds everything.
	data.erase("tier")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	var old = saves.load_company()
	check(old != null and old.tier == 2 and Tiers.hired(old) == 4, "Phase 2 save migrates")
	dir.remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
