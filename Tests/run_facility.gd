extends SceneTree
# Data center engineering. Run: godot --no-window -s Tests/run_facility.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

var failures = 0
var checks = 0
var sim
var hw

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _near(a, b):
	return abs(a - b) < 0.01

func _company(title = "F"):
	var c = sim.new_company(title, "F", "normal")
	c.completed = ["nn_foundations"]
	c.finance.cash = 50000000
	return c

# One real hosted server in the office.
func _server(c):
	var ok = Infrastructure.buy_server(c, hw, "server_1u_2014") == ""
	for part in ["cpu_xeon_e3_1230v3", "gpu_gtx_750ti", "ram_ddr3_8gb", "storage_hdd_2tb", "net_1gbe"]:
		ok = ok and Infrastructure.buy_component(c, hw, part) == ""
	ok = ok and Infrastructure.buy_rack(c, hw, "rack_24u_2014") == ""
	ok = ok and Infrastructure.move_rack(c, hw, 2, Infrastructure.LOCATION_LOCAL) == ""
	ok = ok and Infrastructure.place_server(c, hw, 1, 2) == ""
	for part in ["cpu_xeon_e3_1230v3", "gpu_gtx_750ti", "ram_ddr3_8gb", "storage_hdd_2tb", "net_1gbe"]:
		ok = ok and Infrastructure.install_component(c, hw, 1, part) == ""
	return ok

func _summary(c):
	return Infrastructure.summary(c, hw, 0.0)

func _init():
	sim = Simulation.new()
	hw = sim.hardware
	var c = _company()
	check(_server(c), "server assembled")
	var base = _summary(c)
	var bill = Infrastructure.operating_costs(c, hw, 0.0)
	Facility.state(c)
	check(Facility.capacity_factor(c, 100.0) == 1.0 or Facility.month(c) in [6, 7, 8], "neutral until bought")
	check(Facility.electricity_factor(c) == 1.0 and Facility.cooling_factor(c) == 1.0 and Facility.wear_factor(c) == 1.0
		and Facility.price(c, 1000, true) == 1000 and Facility.upkeep(c) == 0, "no effects at the start")
	check(_near(_summary(c).total_capacity, base.total_capacity), "capacity unchanged")

	# Interconnect, edge and custom chips add real capacity.
	check(Facility.upgrade(c, sim, "interconnect") != "", "not before 2016")
	c.day = 365 * 5
	check(Facility.upgrade(c, sim, "interconnect") == "" and _near(_summary(c).server_capacity, base.server_capacity * 1.1), "interconnect")
	var owned = _summary(c).owned_capacity
	check(Facility.add_edge(c, sim) == "" and _near(_summary(c).owned_capacity, owned + 4), "edge node adds capacity")
	check(Facility.satisfaction_bonus(c) == 1.0 and Facility.upkeep(c) == 20 + 100, "edge makes users happier and costs upkeep")
	check(Facility.remove_edge(c, sim) == "" and Facility.remove_edge(c, sim) != "", "remove edge")
	check(Facility.upgrade(c, sim, "chips") == "" and Facility.chip_level(c) == 0 and Facility.upgrade(c, sim, "chips") != "", "chips take time")
	c.day += Facility.CHIP_DAYS
	check(Facility.chip_level(c) == 1 and _near(_summary(c).server_capacity, base.server_capacity * 1.1 * 1.2), "chips arrive")

	# Power and cooling cut real bills.
	var utilities = Infrastructure.operating_costs(c, hw, 0.0).utilities
	Facility.upgrade(c, sim, "cooling")
	Facility.upgrade(c, sim, "layout")
	check(Facility.cooling_factor(c) < 0.6 and Facility.wear_factor(c) < 0.8, "cooling and layout")
	check(Facility.sign_power(c, sim) == "" and Facility.sign_power(c, sim) != "", "one power contract")
	check(Facility.build_plant(c, sim, "solar") == "" and Facility.build_plant(c, sim, "solar") != ""
		and Facility.build_plant(c, sim, "reactor") != "", "plants")
	check(Facility.electricity_factor(c) < 0.65 and Infrastructure.operating_costs(c, hw, 0.0).utilities <= utilities, "cheaper power")

	# Shortages and supply deals.
	c = _company("Short")
	var s = Facility.state(c)
	s.shortage_until = 200
	check(Facility.price(c, 1000, true) == 3000 and Facility.price(c, 1000) == 1500, "shortage prices")
	var cash = c.finance.cash
	Infrastructure.buy_component(c, hw, "gpu_gtx_750ti")
	check(cash - c.finance.cash == 3 * int(hw.components.gpu_gtx_750ti.price), "shortage is really charged")
	check(Facility.sign_supply(c, sim) != "", "no deals during a shortage")
	s.shortage_until = 0
	check(Facility.sign_supply(c, sim) == "", "supply deal")
	s.shortage_until = 200
	check(Facility.price(c, 1000, true) == 850, "deal protects and discounts")

	# Events only trouble large setups.
	c = _company("Events")
	s = Facility.state(c)
	var quiet = {"server_power_w": 500.0, "servers_hosted": 1}
	for month in 200:
		c.day += 30
		Facility.monthly(c, quiet)
	var trouble = false
	for entry in s.log:
		trouble = trouble or "Power cut" in entry.text or "fine" in entry.text
	check(not trouble, "small setups have no power cuts or fines")
	var shortages = 0
	var cuts = 0
	var fines = c.finance.total.utilities
	for month in 200:
		c.day += 30
		var before = s.log.size()
		var was = s.brownout_until
		Facility.monthly(c, {"server_power_w": 80000.0, "servers_hosted": 20})
		cuts += 1 if s.brownout_until != was else 0
		for i in range(before, s.log.size()):
			shortages += 1 if "Chip shortage" in s.log[i].text else 0
	check(cuts > 0 and c.finance.total.utilities > fines, "large setups lose power and get water fines")
	c.facility = Facility.empty_state()
	s = c.facility
	s.brownout_until = c.day + 3
	check(Facility.capacity_factor(c, 1.0) <= 0.5, "power cut halves capacity")
	s.backup = 1
	check(Facility.capacity_factor(c, 1.0) > 0.9, "backup prevents it")

	# Summer heat and sites.
	c = _company("Heat")
	Facility.state(c)
	c.day = 190 # July
	check(Facility.capacity_factor(c, 40.0) < 1.0 and Facility.capacity_factor(c, 5.0) == 1.0, "only big halls overheat")
	c.facility.cooling = 1
	check(Facility.capacity_factor(c, 40.0) == 1.0, "liquid cooling fixes it")
	check(Facility.set_region(c, sim, "north") == "" and Facility.set_region(c, sim, "moon") != "", "pick a region")
	check(Infrastructure.construct_datacenter(c, hw, "colocation_cage") == "", "build a site")
	var site = c.data_centers[0].id
	check(Facility.region_of(c, site).cooling == 0.6, "site keeps its region")
	var north = Infrastructure.operating_costs(c, hw, 0.0).maintenance
	c.facility.sites[str(site)] = "haven"
	check(Infrastructure.operating_costs(c, hw, 0.0).maintenance < north, "tax haven is cheaper to run")
	check(Facility.research_factor(c) == 1.0, "no quantum yet")
	c.facility.quantum = 1
	check(Facility.research_factor(c) == 1.25, "quantum speeds research")

	# Saves.
	c = _company("Saved")
	c.day = 365 * 5
	Facility.upgrade(c, sim, "cooling")
	Facility.build_plant(c, sim, "wind")
	Facility.set_region(c, sim, "north")
	Infrastructure.construct_datacenter(c, hw, "colocation_cage")
	var saves = SaveManager.new()
	saves.path = "user://facility.json"
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.facility.cooling == 1 and loaded.facility.plants == ["wind"]
		and to_json(loaded.facility.sites) == to_json(c.facility.sites), "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	var broken = data.duplicate(true)
	broken.facility.edge = 999
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(broken))
	f.close()
	Directory.new().remove(saves.path + ".bak")
	check(saves.load_company() == null, "rejects impossible edge count")
	data.erase("facility")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and loaded.facility.empty(), "older save loads")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
