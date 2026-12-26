extends SceneTree
# Infrastructure tests: catalogue, purchasing, servers, computing capacity, cloud, data centers,
# operating costs, save/load compatibility and validation.
# Run: godot --no-window -s Tests/run_infrastructure.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

var failures = 0
var checks = 0
var dir

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _near(a, b, eps = 0.001):
	return abs(float(a) - float(b)) <= eps

func _company(sim, label = "Infra"):
	return sim.new_company(label, "Ada", "normal")

func _write(path, text):
	var f = File.new()
	f.open(path, File.WRITE)
	f.store_string(text)
	f.close()

func _cleanup(saves):
	for suffix in ["", ".bak", ".v1", ".tmp"]:
		dir.remove(saves.path + suffix)

func _reject(saves, data, what):
	_write(saves.path, to_json(data))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	check(saves.load_company() == null, "rejects " + what)

func _init():
	dir = Directory.new()
	var sim = Simulation.new()
	var hw = sim.hardware

	# ------------------------------------------------------------ data definitions
	check(hw.has("components") and hw.has("servers") and hw.has("racks") and hw.has("data_centers") and hw.has("cloud"), "hardware definitions loaded")
	var catalogue_ok = true
	for comp_id in hw.components:
		var def = hw.components[comp_id]
		for key in ["category", "label", "price", "performance", "capacity", "power", "upkeep", "reliability", "release", "note"]:
			if not def.has(key):
				catalogue_ok = false
		if not def.category in Infrastructure.CATEGORIES or int(def.price) <= 0 or int(def.power) < 0:
			catalogue_ok = false
		if Infrastructure.release_day(def.release) < 0:
			catalogue_ok = false
	check(catalogue_ok, "component catalogue entries complete and dated 2014+")
	var slots_ok = true
	for model_id in hw.servers:
		var sdef = hw.servers[model_id]
		for category in Infrastructure.CATEGORIES:
			if not sdef.slots.has(category) or int(sdef.slots[category]) < 1:
				slots_ok = false
	check(slots_ok, "servers define slots for every category")
	check(Infrastructure.release_day("2014-01") == 0 and Infrastructure.release_day("2014-06") == 151 and Infrastructure.release_day("2016-04") == 821, "release day arithmetic")
	var fresh = _company(sim)
	check(sim.daily_costs(fresh).maintenance == 0 and sim.daily_costs(fresh).utilities == 0 and sim.daily_costs(fresh).cloud == 0, "fresh company has no infrastructure costs")
	check(_near(Infrastructure.total_capacity(fresh, hw), 10.0) and _near(Infrastructure.research_compute_factor(fresh, hw, 10.0), 1.0), "baseline capacity keeps research speed at 100%")

	# ------------------------------------------------------------ purchasing and release timeline
	var c = _company(sim, "Buyer")
	var g = sim.new_company("Empty", "Bo", "normal")
	# Unavailable 2016 GPU in 2014.
	var unavailable = Infrastructure.buy_component(g, hw, "gpu_tesla_p100")
	check(unavailable != "" and g.finance.cash == 100000 and not g.components.has("gpu_tesla_p100"), "future component cannot be bought in 2014")
	check(Infrastructure.available(hw.components.gpu_tesla_p100, 820) == false and Infrastructure.available(hw.components.gpu_tesla_p100, 821) == true, "2016-04 GPU unlocks on its date")
	check(Infrastructure.available(hw.servers.server_2u_2014, 150) == false and Infrastructure.available(hw.servers.server_2u_2014, 151) == true, "2014-06 server unlocks on its date")
	check(Infrastructure.buy_server(g, hw, "server_2u_2014") != "" and g.servers.empty(), "future server cannot be bought in 2014")
	check(Infrastructure.buy_component(g, hw, "unknown_part") != "", "unknown component rejected")
	check(Infrastructure.buy_server(g, hw, "unknown_server") != "", "unknown server rejected")

	check(Infrastructure.buy_server(c, hw, "server_1u_2014") == "", "buy 1U server")
	check(c.servers.size() == 1 and int(c.servers[0].id) == 1 and c.next_infra_id == 2 and c.finance.cash == 98500, "server purchase recorded")
	check(Infrastructure.buy_component(c, hw, "cpu_xeon_e3_1230v3") == "", "buy CPU")
	check(Infrastructure.buy_component(c, hw, "gpu_gtx_750ti") == "", "buy GPU")
	check(Infrastructure.buy_component(c, hw, "ram_ddr3_8gb") == "", "buy RAM")
	check(Infrastructure.buy_component(c, hw, "storage_hdd_2tb") == "", "buy storage")
	check(Infrastructure.buy_component(c, hw, "net_1gbe") == "", "buy network card")
	check(c.finance.cash == 97910 and c.finance.total.infrastructure == 2090, "hardware purchases hit infrastructure ledger")
	check(not c.finance.spend("infrastructure", c.finance.cash + 1), "cannot overspend on hardware")

	# ------------------------------------------------------------ installing components and computing capacity
	check(Infrastructure.install_component(c, hw, 1, "cpu_xeon_e3_1230v3") == "", "install CPU")
	check(Infrastructure.install_component(c, hw, 1, "gpu_gtx_750ti") == "", "install GPU")
	check(Infrastructure.install_component(c, hw, 1, "ram_ddr3_8gb") == "", "install RAM")
	check(Infrastructure.install_component(c, hw, 1, "storage_hdd_2tb") == "", "install storage")
	check(Infrastructure.install_component(c, hw, 1, "net_1gbe") == "", "install network card")
	check(c.components.empty(), "spares consumed by install")
	check(Infrastructure.install_component(c, hw, 1, "ram_ddr3_16gb") != "", "cannot install a part you do not own")

	var m = Infrastructure.server_metrics(c, hw, c.servers[0])
	check(_near(m.raw, 3.2) and _near(m.power, 213.0) and not m.hosted and _near(m.effective, 0.0), "unhosted server has parts but no capacity")
	check("Not in a rack" in m.problems, "unhosted server reports problem")

	check(Infrastructure.buy_rack(c, hw, "rack_24u_2014") == "", "buy rack")
	check(c.racks.size() == 1 and int(c.racks[0].id) == 2 and c.finance.cash == 97210, "rack purchase recorded")
	check(Infrastructure.place_server(c, hw, 1, 2) == "", "server assembled in unplaced rack")
	var assembled = Infrastructure.server_metrics(c, hw, c.servers[0])
	check(not assembled.hosted and "Rack is not installed anywhere" in assembled.problems, "unplaced rack adds no capacity")
	check(Infrastructure.move_rack(c, hw, 2, Infrastructure.LOCATION_LOCAL) == "", "rack moved to office server room")
	check(Infrastructure.move_rack(c, hw, 2, 99) != "", "rack cannot move to unknown site")

	# Moving an empty rack must include its own overhead power draw.
	var rack_move_company = _company(sim, "RackMove")
	var low_power_hw = hw.duplicate(true)
	low_power_hw.local_office.power_limit_w = 1
	check(Infrastructure.buy_rack(rack_move_company, hw, "rack_24u_2014") == "", "buy rack for overhead power test")
	check(Infrastructure.move_rack(rack_move_company, low_power_hw, 1, Infrastructure.LOCATION_LOCAL) != "", "rack overhead power is included when moving")
	check(int(rack_move_company.racks[0].location) == Infrastructure.LOCATION_UNPLACED, "rack stays unplaced when destination power is insufficient")
	check(Infrastructure.place_server(c, hw, 1, 2) == "", "server placed in rack")
	m = Infrastructure.server_metrics(c, hw, c.servers[0])
	var expected_rel = 0.96 * 0.955 * 0.99 * 0.97
	check(m.hosted and m.problems.empty(), "hosted server running cleanly")
	check(_near(m.effective, 3.2 * expected_rel, 0.0005) and _near(m.reliability, expected_rel, 0.0005), "effective compute scales by reliability")
	check(_near(m.ram_gb, 8.0) and _near(m.vram_gb, 2.0) and _near(m.storage_tb, 2.0) and _near(m.network_gbps, 1.0), "server parts recorded in metrics")

	var s = Infrastructure.summary(c, hw, 0.0)
	check(_near(s.total_capacity, 10.0 + m.effective, 0.001) and _near(s.server_capacity, m.effective, 0.001) and int(s.servers_hosted) == 1, "summary includes hosted capacity")
	check(_near(s.server_power_w, 213.0) and _near(s.rack_power_w, 70.0) and _near(s.power_w, 0.0) and _near(s.total_capacity, s.owned_capacity, 0.001), "summary tracks power")
	check(_near(s.rack_power_w + s.server_power_w, 283.0), "total draw combines rack and server")
	check(_near(s.memory_gb, 8.0) and _near(s.storage_tb, 2.0) and _near(s.network_gbps, 1.0) and int(s.racks_placed) == 1, "summary totals hardware")

	# Computing capacity affects research speed.
	c.research_active = true
	check(_near(sim.compute_demand(c), 10.0), "research demand is 10 CU")
	var factor = Infrastructure.research_compute_factor(c, hw, 10.0)
	var expected_factor = 1.0 + 0.35 * (10.0 + m.effective - 10.0) / 10.0
	check(_near(factor, expected_factor, 0.0005) and factor > 1.05, "surplus capacity speeds research")
	check(_near(sim.research_speed(c), expected_factor, 0.0005), "research speed uses hardware capacity")
	c.extra_compute_demand = 100.0
	check(_near(sim.compute_demand(c), 110.0), "extra demand adds to research demand")
	var short_factor = Infrastructure.research_compute_factor(c, hw, 110.0)
	check(_near(short_factor, 0.5 + 0.5 * (10.0 + m.effective) / 110.0, 0.0005) and sim.research_speed(c) < 0.6, "capacity shortfall slows research")
	c.extra_compute_demand = 0.0
	c.research_active = false
	check(_near(Infrastructure.research_compute_factor(c, hw, 0.0), 1.0), "no demand means no research penalty")

	# Running costs: upkeep, electricity, cooling.
	var oc = Infrastructure.operating_costs(c, hw, 0.0)
	var kwh = 283.0 * 24.0 / 1000.0
	var electricity = kwh * 0.107
	check(_near(oc.server_upkeep, 1.49, 0.0001) and _near(oc.rack_upkeep, 0.40, 0.0001), "upkeep from server, parts and rack")
	check(_near(oc.electricity, electricity, 0.0001) and _near(oc.cooling, electricity * 0.1, 0.0001), "electricity and cooling from PUE")
	check(_near(oc.maintenance, 1.89, 0.0001) and _near(oc.utilities, electricity * 1.1, 0.0001) and _near(oc.cloud, 0.0, 0.0001), "operating cost groups")
	var day_costs = sim.daily_costs(c)
	check(day_costs.maintenance == 2 and day_costs.utilities == 1 and day_costs.cloud == 0, "daily costs include hardware upkeep and utilities")

	# Server wear, daily payment and repair.
	var cash = c.finance.cash
	var maintenance_ledger = c.finance.total.maintenance
	sim.advance_day(c)
	check(cash - c.finance.cash == 140 + 60 + 25 + 2 + 1, "daily payment covers infrastructure costs")
	check(c.finance.total.maintenance == maintenance_ledger + 2 and c.finance.total.utilities == 1, "infrastructure costs recorded in ledger")
	check(_near(c.servers[0].condition, 99.97, 0.0001), "hosted server wears with use")
	check(Infrastructure.repair_cost(c, hw, 1) == 1, "repair cost scales with damage")
	cash = c.finance.cash
	check(Infrastructure.repair_server(c, hw, 1) == "" and _near(c.servers[0].condition, 100.0), "repair restores condition")
	check(c.finance.cash == cash - 1 and c.finance.total.maintenance == maintenance_ledger + 3, "repair charged to maintenance")
	check(Infrastructure.repair_server(c, hw, 1) != "" and c.finance.cash == cash - 1, "repair rejected at full condition")

	# ------------------------------------------------------------ server upgrades
	var old_effective = m.effective
	check(Infrastructure.buy_component(c, hw, "gpu_gtx_780ti") == "", "buy upgrade GPU")
	check(Infrastructure.install_component(c, hw, 1, "gpu_gtx_780ti") == "", "better GPU replaces weaker one")
	check(c.servers[0].components.gpu == ["gpu_gtx_780ti"] and int(c.components.get("gpu_gtx_750ti", 0)) == 1, "replaced part returned to spares")
	m = Infrastructure.server_metrics(c, hw, c.servers[0])
	check(_near(m.raw, 5.0) and _near(m.power, 403.0), "upgrade raises compute and power")
	check(_near(m.reliability, 0.96 * 0.953 * 0.99 * 0.97, 0.0005) and m.effective > old_effective, "upgrade strengthens server")
	check(Infrastructure.install_component(c, hw, 1, "gpu_gtx_750ti") != "" and int(c.components.get("gpu_gtx_750ti", 0)) == 1, "full slot rejects weaker part")

	check(Infrastructure.remove_component(c, hw, 1, "ram", 0) == "" and int(c.components.get("ram_ddr3_8gb", 0)) == 1, "remove RAM to spares")
	m = Infrastructure.server_metrics(c, hw, c.servers[0])
	check(_near(m.effective, 0.0) and "RAM limits GPU memory" in m.problems, "missing RAM limits compute")
	check(Infrastructure.install_component(c, hw, 1, "ram_ddr3_8gb") == "" and Infrastructure.server_metrics(c, hw, c.servers[0]).effective > 4.0, "reinstalled RAM restores compute")
	check(Infrastructure.remove_component(c, hw, 1, "cpu", 0) == "" and Infrastructure.server_metrics(c, hw, c.servers[0]).raw == 0.0, "removing CPU stops server")
	check("Needs a CPU to run" in Infrastructure.server_metrics(c, hw, c.servers[0]).problems, "missing CPU reported")
	check(Infrastructure.install_component(c, hw, 1, "cpu_xeon_e3_1230v3") == "" and Infrastructure.server_metrics(c, hw, c.servers[0]).effective > 4.0, "reinstalled CPU restores compute")
	check(Infrastructure.remove_component(c, hw, 1, "cpu", 9) != "", "invalid slot index rejected")

	cash = c.finance.cash
	var revenue = c.finance.total.revenue
	var asset_sales = c.finance.total.asset_sales
	check(Infrastructure.sell_component(c, hw, "gpu_gtx_750ti", 1) == "" and not c.components.has("gpu_gtx_750ti"), "sell spare component")
	check(c.finance.cash == cash + 45 and c.finance.total.revenue == revenue and c.finance.total.asset_sales == asset_sales + 45, "salvage pays 30% of price")
	check(Infrastructure.sell_component(c, hw, "gpu_gtx_750ti", 1) != "", "cannot sell missing spare")
	check(Infrastructure.sell_component(c, hw, "nope", 1) != "", "cannot sell unknown part")

	# Rack space and site power limits (using a copy with a small power budget).
	var low_hw = parse_json(to_json(hw))
	low_hw.local_office.power_limit_w = 100.0
	var low = _company(sim, "LowPower")
	check(Infrastructure.buy_rack(low, low_hw, "rack_24u_2014") == "", "low-power test buys rack")
	check(Infrastructure.buy_server(low, low_hw, "server_1u_2014") == "", "low-power test buys server")
	check(Infrastructure.buy_component(low, low_hw, "cpu_xeon_e3_1230v3") == "" and Infrastructure.buy_component(low, low_hw, "ram_ddr3_8gb") == "" and Infrastructure.buy_component(low, low_hw, "storage_hdd_2tb") == "" and Infrastructure.buy_component(low, low_hw, "net_1gbe") == "", "low-power test buys parts")
	Infrastructure.install_component(low, low_hw, 2, "cpu_xeon_e3_1230v3")
	Infrastructure.install_component(low, low_hw, 2, "ram_ddr3_8gb")
	Infrastructure.install_component(low, low_hw, 2, "storage_hdd_2tb")
	Infrastructure.install_component(low, low_hw, 2, "net_1gbe")
	check(Infrastructure.move_rack(low, low_hw, 1, Infrastructure.LOCATION_LOCAL) == "", "rack fits in low power budget")
	check(Infrastructure.place_server(low, low_hw, 2, 1) != "" and int(low.servers[0].rack) == Infrastructure.LOCATION_UNPLACED, "site power limit blocks server")
	check(Infrastructure.move_rack(low, hw, 1, Infrastructure.LOCATION_UNPLACED) == "" and Infrastructure.move_rack(low, hw, 1, Infrastructure.LOCATION_LOCAL) == "", "real office can host the same rack")
	check(Infrastructure.place_server(low, hw, 2, 1) == "", "real office power accepts server")

	# ------------------------------------------------------------ cloud
	var cloud = _company(sim, "Cloud")
	check(Infrastructure.set_cloud_payg(cloud, hw, -5) != "" and Infrastructure.set_cloud_payg(cloud, hw, 200) != "", "on-demand limit validated")
	check(Infrastructure.set_cloud_payg(cloud, hw, 40) == "" and cloud.cloud_payg_units == 40, "set on-demand limit")
	check(sim.daily_costs(cloud).cloud == 0 and Infrastructure.summary(cloud, hw, 0.0).payg_cost == 0, "on-demand unused costs nothing")
	cloud.extra_compute_demand = 20.0
	s = Infrastructure.summary(cloud, hw, sim.compute_demand(cloud))
	check(_near(s.total_capacity, 49.8, 0.001) and _near(s.served, 20.0) and _near(s.coverage, 1.0), "on-demand adds capacity")
	check(_near(s.payg_used_units, 10.0 / 0.995, 0.001) and int(s.payg_cost) == 18, "on-demand billed only for shortfall")
	check(sim.daily_costs(cloud).cloud == 18, "on-demand cost reaches daily costs")
	cash = cloud.finance.cash
	sim.advance_day(cloud)
	check(cash - cloud.finance.cash == 225 + 18 and cloud.finance.total.cloud == 18, "on-demand charged daily to cloud ledger")
	check(Infrastructure.cloud_buy_contract(cloud, hw, "contract_20_2014") == "" and cloud.cloud_contracts == ["contract_20_2014"], "subscribe to contract")
	check(Infrastructure.cloud_buy_contract(cloud, hw, "contract_20_2014") != "", "cannot duplicate contract")
	check(Infrastructure.cloud_buy_contract(cloud, hw, "contract_150_2017") != "" and cloud.cloud_contracts.size() == 1, "future contract locked")
	cloud.extra_compute_demand = 50.0
	s = Infrastructure.summary(cloud, hw, 50.0)
	check(_near(s.contract_capacity, 19.9, 0.001) and _near(s.payg_used_units, 20.1 / 0.995, 0.001) and int(s.payg_cost) == 36, "hybrid cloud uses contract before on-demand")
	check(sim.daily_costs(cloud).cloud == 30 + 36, "hybrid cloud daily cost")
	check(Infrastructure.cloud_cancel_contract(cloud, hw, "contract_20_2014") == "" and cloud.cloud_contracts.empty(), "cancel contract")
	check(Infrastructure.cloud_cancel_contract(cloud, hw, "contract_20_2014") != "", "cannot cancel missing contract")
	s = Infrastructure.summary(cloud, hw, 50.0)
	check(_near(s.coverage, 49.8 / 50.0, 0.001) and _near(s.payg_used_units, 40.0, 0.001) and int(s.payg_cost) == 72, "capacity shortfall visible in coverage")
	check(sim.daily_costs(cloud).cloud == 72, "on-demand cost caps at limit")
	check(Infrastructure.set_cloud_payg(cloud, hw, 0) == "" and sim.daily_costs(cloud).cloud == 0 and _near(Infrastructure.summary(cloud, hw, 50.0).coverage, 0.2, 0.001), "clearing on-demand limit")

	var max_contracts = _company(sim, "Contracts")
	max_contracts.day = 4000
	var contract_ids = ["contract_20_2014", "contract_60_2014", "contract_150_2017", "contract_500_2020"]
	for id in contract_ids:
		check(Infrastructure.cloud_buy_contract(max_contracts, hw, id) == "", "unlocked contract " + id)
	check(Infrastructure.cloud_buy_contract(max_contracts, hw, "contract_2000_2023") != "" and max_contracts.cloud_contracts.size() == 4, "contract limit enforced")
	check(sim.daily_costs(max_contracts).cloud == 30 + 80 + 75 + 200, "contract daily costs sum")
	check(Infrastructure.cloud_cancel_contract(max_contracts, hw, "contract_60_2014") == "" and sim.daily_costs(max_contracts).cloud == 30 + 75 + 200, "cancelled contract removed from costs")

	# ------------------------------------------------------------ data centers
	var dc_company = _company(sim, "DC")
	check(Infrastructure.construct_datacenter(dc_company, hw, "nope") != "", "unknown data center rejected")
	check(Infrastructure.construct_datacenter(dc_company, hw, "warehouse_dc") != "" and dc_company.data_centers.empty(), "small sites come first")
	check(Infrastructure.construct_datacenter(dc_company, hw, "colocation_cage") == "", "construct colocation cage")
	check(dc_company.data_centers.size() == 1 and int(dc_company.data_centers[0].id) == 1 and int(dc_company.data_centers[0].level) == 0, "data center state")
	check(dc_company.finance.cash == 85000 and dc_company.finance.total.infrastructure == 15000, "construction cost recorded")
	var site = Infrastructure.site_info(dc_company, hw, 1)
	check(site != null and int(site.racks) == 4 and _near(site.power_w, 5000.0) and _near(site.electricity_rate, 0.11) and _near(site.pue, 1.4), "level 0 site stats")
	for i in 5:
		check(Infrastructure.buy_rack(dc_company, hw, "rack_24u_2014") == "", "buy data-center rack %d" % (i + 1))
	check(dc_company.finance.cash == 81500, "racks paid")
	for id in [2, 3, 4, 5]:
		check(Infrastructure.move_rack(dc_company, hw, id, 1) == "", "rack %d placed in cage" % id)
	check(Infrastructure.move_rack(dc_company, hw, 6, 1) != "" and int(Infrastructure.find_rack(dc_company, 6).location) == 0, "rack limit enforced at level 0")
	check(sim.daily_costs(dc_company).maintenance == 152 and sim.daily_costs(dc_company).utilities == 1, "data-center upkeep and utilities billed")
	check(Infrastructure.expand_cost(hw, dc_company.data_centers[0]) == 15000, "expansion price")
	check(Infrastructure.expand_datacenter(dc_company, hw, 1) == "", "expand data center")
	check(dc_company.finance.cash == 66500 and int(dc_company.data_centers[0].level) == 1, "expansion cost recorded")
	site = Infrastructure.site_info(dc_company, hw, 1)
	check(int(site.racks) == 8 and _near(site.power_w, 10000.0), "expanded site stats")
	check(Infrastructure.move_rack(dc_company, hw, 6, 1) == "", "expanded rack limit")
	check(sim.daily_costs(dc_company).maintenance == 302, "expanded upkeep billed")
	check(Infrastructure.expand_datacenter(dc_company, hw, 1) == "" and int(dc_company.data_centers[0].level) == 2, "second expansion")
	check(dc_company.finance.cash == 41500 and int(Infrastructure.site_info(dc_company, hw, 1).racks) == 14, "second expansion stats")
	check(Infrastructure.expand_datacenter(dc_company, hw, 1) != "" and int(dc_company.data_centers[0].level) == 2 and dc_company.finance.cash == 41500, "maximum data-center level enforced")
	check(Infrastructure.expand_datacenter(dc_company, hw, 99) != "", "unknown data center expansion rejected")

	# ------------------------------------------------------------ decommissioning returns parts
	var dec = _company(sim, "Decom")
	check(Infrastructure.buy_server(dec, hw, "server_1u_2014") == "", "decommission test buys server")
	check(Infrastructure.buy_component(dec, hw, "cpu_core_i3_4130") == "" and Infrastructure.buy_component(dec, hw, "storage_hdd_2tb") == "" and Infrastructure.buy_component(dec, hw, "net_1gbe") == "", "decommission test buys parts")
	Infrastructure.install_component(dec, hw, 1, "cpu_core_i3_4130")
	Infrastructure.install_component(dec, hw, 1, "storage_hdd_2tb")
	Infrastructure.install_component(dec, hw, 1, "net_1gbe")
	Infrastructure.buy_rack(dec, hw, "rack_24u_2014")
	Infrastructure.move_rack(dec, hw, 2, Infrastructure.LOCATION_LOCAL)
	check(Infrastructure.place_server(dec, hw, 1, 2) == "", "decommission test hosts server")
	check(Infrastructure.server_metrics(dec, hw, dec.servers[0]).effective > 0.5, "decommission test server has capacity")
	cash = dec.finance.cash
	revenue = dec.finance.total.revenue
	asset_sales = dec.finance.total.asset_sales
	check(Infrastructure.decommission_server(dec, hw, 1) == "", "decommission server")
	check(dec.servers.empty() and _near(Infrastructure.total_capacity(dec, hw), 10.0), "decommission removes capacity")
	check(int(dec.components.get("cpu_core_i3_4130", 0)) == 1 and int(dec.components.get("storage_hdd_2tb", 0)) == 1 and int(dec.components.get("net_1gbe", 0)) == 1, "decommission returns parts")
	check(dec.finance.cash == cash + 450 and dec.finance.total.revenue == revenue and dec.finance.total.asset_sales == asset_sales + 450, "decommission pays salvage")
	check(Infrastructure.decommission_server(dec, hw, 1) != "", "cannot decommission missing server")

	# ------------------------------------------------------------ save/load and migration
	check(Infrastructure.buy_component(c, hw, "ram_ddr3_16gb") == "", "buy spare for save test")
	check(Infrastructure.set_cloud_payg(c, hw, 30) == "" and Infrastructure.cloud_buy_contract(c, hw, "contract_20_2014") == "", "add cloud state for save test")
	check(Marketing.create_campaign(c, "Hardware launch", "online_ads", 5000, 10).begins_with("Campaign funded"), "start marketing campaign for save test")
	Marketing.add_pr_event(c, "Press inquiry", "Reply to the press.", [{"label": "Issue statement", "cost": 100, "reputation": {"public_perception": 1.5}}])
	var pr_id = c.marketing.pr_events[0].id
	check(Marketing.resolve_pr(c, pr_id, 0).begins_with("PR response"), "resolve PR event for save test")
	var saves = SaveManager.new()
	saves.path = "user://test_infrastructure.json"
	_cleanup(saves)
	check(saves.save(c), "save infrastructure and marketing game")
	var f = File.new()
	check(f.open(saves.path, File.READ) == OK, "saved file exists")
	var saved_json = parse_json(f.get_as_text())
	f.close()

	# The save loader rejects physically impossible layouts, not just bad references.
	var topology_target = _company(sim, "TopologyValidation")
	var invalid_topology_hw = hw.duplicate(true)
	invalid_topology_hw.local_office.rack_limit = 0
	check(Infrastructure.load_data(topology_target, Infrastructure.save_data(c), invalid_topology_hw) != "", "save topology rejects site rack-limit overflow")
	check(topology_target.racks.empty() and topology_target.servers.empty(), "failed topology validation does not partially apply infrastructure")
	invalid_topology_hw = hw.duplicate(true)
	invalid_topology_hw.local_office.power_limit_w = 1
	check(Infrastructure.load_data(topology_target, Infrastructure.save_data(c), invalid_topology_hw) != "", "save topology rejects site power and cooling overflow")
	invalid_topology_hw = hw.duplicate(true)
	invalid_topology_hw.racks.rack_24u_2014.power_capacity = 1
	check(Infrastructure.load_data(topology_target, Infrastructure.save_data(c), invalid_topology_hw) != "", "save topology rejects rack power-strip overflow")
	invalid_topology_hw = hw.duplicate(true)
	invalid_topology_hw.racks.rack_24u_2014.capacity = 0
	check(Infrastructure.load_data(topology_target, Infrastructure.save_data(c), invalid_topology_hw) != "", "save topology rejects rack U-capacity overflow")

	check(int(saved_json.version) == 5 and saved_json.has("marketing") and saved_json.has("servers") and saved_json.has("racks") and saved_json.has("data_centers") and saved_json.has("components") and saved_json.has("cloud_payg_units") and saved_json.has("cloud_contracts") and saved_json.has("next_infra_id"), "save format version 5 stores marketing and infrastructure")
	check(saved_json.marketing.campaigns.size() == 1 and saved_json.marketing.pr_events[0].resolved and _near(saved_json.marketing.reputation.public_perception, 51.5, 0.0001), "saved marketing block")
	var loaded = saves.load_company()
	check(loaded != null and loaded.loaded_version == 5, "load version 5")
	if loaded != null:
		check(to_json(Infrastructure.save_data(loaded)) == to_json(Infrastructure.save_data(c)), "infrastructure state round trip")
		check(loaded.marketing.campaigns.size() == 1 and loaded.marketing.campaigns[0].id == "mkt_1" and loaded.marketing.campaigns[0].status == "active", "campaign state round trip")
		check(loaded.marketing.pr_events.size() == 1 and loaded.marketing.pr_events[0].resolved and loaded.marketing.pr_events[0].resolution == "Issue statement", "PR state round trip")
		check(_near(loaded.marketing.reputation.public_perception, 51.5, 0.0001), "marketing reputation round trip")
		check(loaded.finance.cash == c.finance.cash and loaded.finance.total.infrastructure == c.finance.total.infrastructure and loaded.finance.total.cloud == c.finance.total.cloud and loaded.finance.total.utilities == c.finance.total.utilities and loaded.finance.total.maintenance == c.finance.total.maintenance and loaded.finance.total.operations == c.finance.total.operations, "ledger round trip")
		sim.advance_day(c)
		sim.advance_day(loaded)
		check(loaded.finance.cash == c.finance.cash and to_json(loaded.finance.total) == to_json(c.finance.total), "same result after loading infrastructure")
		check(loaded.marketing.campaigns[0].status == c.marketing.campaigns[0].status and int(loaded.marketing.campaigns[0].customers) == int(c.marketing.campaigns[0].customers) and _near(loaded.marketing.reputation.public_perception, c.marketing.reputation.public_perception, 0.0001), "marketing progresses identically after loading")
		check(saves.save(loaded), "resave version 5")

	# Version 3 marketing-only save: marketing survives, infrastructure gets defaults.
	var v3_marketing = parse_json(to_json(saved_json))
	v3_marketing.version = 3
	for key in ["components", "servers", "racks", "data_centers", "cloud_payg_units", "cloud_contracts", "next_infra_id",
			"completed", "projects", "breakthroughs", "research_log"]:
		v3_marketing.erase(key)
	v3_marketing.cloud = 0
	for ledger in ["month", "total"]:
		for category in ["infrastructure", "cloud", "utilities"]:
			v3_marketing[ledger].erase(category)
	_write(saves.path, to_json(v3_marketing))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	var old_marketing = saves.load_company()
	check(old_marketing != null and old_marketing.loaded_version == 3, "marketing version 3 save loads")
	check(old_marketing != null and old_marketing.marketing.campaigns.size() == 1 and old_marketing.marketing.pr_events[0].resolved and _near(old_marketing.marketing.reputation.public_perception, 51.5, 0.0001), "marketing version 3 save preserves marketing state")
	check(old_marketing != null and old_marketing.components.empty() and old_marketing.servers.empty() and old_marketing.racks.empty() and old_marketing.data_centers.empty() and old_marketing.cloud_contracts.empty() and old_marketing.cloud_payg_units == 0 and old_marketing.next_infra_id == 1, "marketing version 3 save defaults infrastructure")
	check(old_marketing != null and old_marketing.finance.month.infrastructure == 0 and old_marketing.finance.month.cloud == 0 and old_marketing.finance.month.utilities == 0 and old_marketing.finance.total.cloud == 0, "marketing version 3 save defaults infrastructure ledgers")
	check(old_marketing != null and old_marketing.finance.cash == int(v3_marketing.cash), "marketing version 3 cash preserved")
	if old_marketing != null:
		check(saves.save(old_marketing), "migrated v3 marketing save rewrites as v5")
		f = File.new()
		f.open(saves.path, File.READ)
		var rewritten_marketing = parse_json(f.get_as_text())
		f.close()
		check(int(rewritten_marketing.version) == 5 and rewritten_marketing.marketing.campaigns.size() == 1 and rewritten_marketing.servers is Array and rewritten_marketing.components is Dictionary, "rewritten v3 marketing save is complete v5")

	# Version 3 infrastructure-only save: infrastructure survives, marketing gets defaults.
	var v3_infra = parse_json(to_json(saved_json))
	v3_infra.version = 3
	v3_infra.erase("marketing")
	for key in ["completed", "projects", "breakthroughs", "research_log", "cloud"]:
		v3_infra.erase(key)
	_write(saves.path, to_json(v3_infra))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	var old_infra = saves.load_company()
	check(old_infra != null and old_infra.loaded_version == 3, "infrastructure version 3 save loads")
	check(old_infra != null and old_infra.servers.size() == saved_json.servers.size() and old_infra.racks.size() == saved_json.racks.size() and old_infra.data_centers.size() == saved_json.data_centers.size() and old_infra.components.size() == saved_json.components.size() and int(old_infra.cloud_payg_units) == 30 and old_infra.cloud_contracts == ["contract_20_2014"] and int(old_infra.next_infra_id) == int(saved_json.next_infra_id), "infrastructure version 3 save preserves infrastructure state")
	check(old_infra != null and int(old_infra.servers[0].rack) == int(saved_json.servers[0].rack) and int(old_infra.servers[0].components.cpu.size()) == 1 and old_infra.servers[0].components.cpu[0] == saved_json.servers[0].components.cpu[0] and _near(old_infra.servers[0].condition, saved_json.servers[0].condition, 0.0001), "infrastructure version 3 server state preserved")
	check(old_infra != null and old_infra.finance.total.infrastructure == int(saved_json.total.infrastructure) and old_infra.finance.total.cloud == int(saved_json.total.cloud) and old_infra.finance.total.utilities == int(saved_json.total.utilities), "infrastructure version 3 ledgers preserved")
	check(old_infra != null and old_infra.finance.cash == int(v3_infra.cash), "infrastructure version 3 cash preserved")
	check(old_infra != null and old_infra.marketing.campaigns.empty() and old_infra.marketing.pr_events.empty() and _near(old_infra.marketing.reputation.public_perception, 50.0) and _near(old_infra.marketing.reputation.customer_trust, 50.0), "infrastructure version 3 save defaults marketing")
	if old_infra != null:
		check(saves.save(old_infra), "migrated v3 infrastructure save rewrites as v4")
		f = File.new()
		f.open(saves.path, File.READ)
		var rewritten_infra = parse_json(f.get_as_text())
		f.close()
		check(int(rewritten_infra.version) == 5 and rewritten_infra.marketing is Dictionary and rewritten_infra.marketing.campaigns.empty() and rewritten_infra.servers.size() == saved_json.servers.size() and rewritten_infra.data_centers.size() == saved_json.data_centers.size(), "rewritten v3 infrastructure save is complete v5")

	# Version 2 save: no infrastructure or marketing fields and old ledger categories only.
	var v2 = parse_json(to_json(saved_json))
	v2.version = 2
	for key in ["components", "servers", "racks", "data_centers", "cloud_payg_units", "cloud_contracts", "next_infra_id", "marketing"]:
		v2.erase(key)
	for ledger in ["month", "total"]:
		for category in ["infrastructure", "cloud", "utilities"]:
			v2[ledger].erase(category)
	_write(saves.path, to_json(v2))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	var old_v2 = saves.load_company()
	check(old_v2 != null and old_v2.loaded_version == 2, "version 2 save loads")
	check(old_v2 != null and old_v2.components.empty() and old_v2.servers.empty() and old_v2.racks.empty() and old_v2.data_centers.empty() and old_v2.cloud_contracts.empty() and old_v2.cloud_payg_units == 0 and old_v2.next_infra_id == 1, "version 2 save defaults infrastructure")
	check(old_v2 != null and old_v2.marketing.campaigns.empty() and old_v2.marketing.pr_events.empty() and _near(old_v2.marketing.reputation.customer_trust, 50.0), "version 2 save defaults marketing")
	check(old_v2 != null and old_v2.finance.month.infrastructure == 0 and old_v2.finance.month.cloud == 0 and old_v2.finance.month.utilities == 0 and old_v2.finance.total.cloud == 0, "version 2 ledgers default new categories")
	check(old_v2 != null and old_v2.finance.cash == int(v2.cash), "version 2 cash preserved")
	if old_v2 != null:
		check(saves.save(old_v2), "migrated v2 save rewrites as v4")
		f = File.new()
		f.open(saves.path, File.READ)
		var rewritten = parse_json(f.get_as_text())
		f.close()
		check(int(rewritten.version) == 5 and rewritten.servers is Array and rewritten.marketing is Dictionary and rewritten.marketing.campaigns.empty(), "rewritten save is version 5 with both systems")

	# Version 1 save.
	var ledger = {"revenue": 0, "salaries": 100, "rent": 60, "operations": 25, "research": 0}
	_write(saves.path, to_json({"version": 1, "name": "Old", "founder": "Ol", "difficulty": "normal", "day": 1,
		"reputation": 10, "employees": [{"name": "Ol", "role": "Founder and AI researcher", "salary_per_day": 100}],
		"cash": 99815, "month": ledger, "total": ledger, "research_points": 7,
		"research_active": true, "consulting": false, "insolvent": false, "cash_history": [100000, 99815]}))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	var old_v1 = saves.load_company()
	check(old_v1 != null and old_v1.loaded_version == 1 and old_v1.servers.empty() and old_v1.cloud_contracts.empty() and old_v1.finance.total.utilities == 0, "version 1 save migrates with empty infrastructure")
	check(old_v1 != null and old_v1.marketing.campaigns.empty() and old_v1.marketing.pr_events.empty() and _near(old_v1.marketing.reputation.customer_trust, 50.0), "version 1 save migrates with default marketing")
	check(old_v1 != null and old_v1.finance.cash == 99815 and old_v1.research_points == 7, "version 1 state preserved")
	if old_v1 != null:
		check(saves.save(old_v1), "migrated v1 save rewrites as v4")
		f = File.new()
		f.open(saves.path, File.READ)
		var rewritten_v1 = parse_json(f.get_as_text())
		f.close()
		check(int(rewritten_v1.version) == 5 and rewritten_v1.servers is Array and rewritten_v1.marketing is Dictionary, "rewritten v1 save is version 5 with both systems")

	# Corrupted version 5 saves are rejected.
	_write(saves.path, to_json(saved_json))
	dir.remove(saves.path + ".bak")
	dir.remove(saves.path + ".v1")
	var base = parse_json(to_json(saved_json))
	base.version = 6
	_reject(saves, base, "unsupported version 6")
	base = parse_json(to_json(saved_json))
	base.erase("marketing")
	_reject(saves, base, "version 4 missing marketing block")
	base = parse_json(to_json(saved_json))
	base.marketing = "bad"
	_reject(saves, base, "version 4 marketing not an object")
	base = parse_json(to_json(saved_json))
	base.marketing.campaigns[0].status = "bogus"
	_reject(saves, base, "version 4 invalid campaign")
	base = parse_json(to_json(saved_json))
	base.marketing.reputation.public_perception = 250
	_reject(saves, base, "version 4 invalid marketing reputation")
	base = parse_json(to_json(saved_json))
	base.marketing.pr_events = {}
	_reject(saves, base, "version 4 PR history not an array")
	base = parse_json(to_json(saved_json))
	base.marketing.pr_events[0].body = 17
	_reject(saves, base, "version 4 PR event with non-string body")
	base = parse_json(to_json(saved_json))
	base.marketing.pr_events[0].options[0].label = 17
	_reject(saves, base, "version 4 PR option with non-string label")
	base = parse_json(to_json(saved_json))
	base.marketing.pr_events[0].options[0].reputation = {"unknown_metric": 5}
	_reject(saves, base, "version 4 PR option with unknown reputation key")
	base = parse_json(to_json(saved_json))
	base.servers = {}
	_reject(saves, base, "servers not an array")
	base = parse_json(to_json(saved_json))
	base.servers.append(parse_json(to_json(base.servers[0])))
	_reject(saves, base, "duplicate server id")
	base = parse_json(to_json(saved_json))
	base.servers[0].model = "missing_model"
	_reject(saves, base, "unknown server model")
	base = parse_json(to_json(saved_json))
	base.servers[0].rack = 999
	_reject(saves, base, "server in missing rack")
	base = parse_json(to_json(saved_json))
	base.components["missing_part"] = 1
	_reject(saves, base, "unknown spare component")
	base = parse_json(to_json(saved_json))
	base.components["ram_ddr3_16gb"] = 0
	_reject(saves, base, "zero spare count")
	base = parse_json(to_json(saved_json))
	base.servers[0].components.cpu = ["gpu_gtx_780ti"]
	_reject(saves, base, "component in wrong slot category")
	base = parse_json(to_json(saved_json))
	base.racks[0].location = 42
	_reject(saves, base, "rack in missing location")
	base = parse_json(to_json(saved_json))
	base.data_centers = []
	base.racks[0].location = 1
	_reject(saves, base, "rack referencing missing data center")
	base = parse_json(to_json(saved_json))
	base.data_centers.append({"id": 77, "model": "colocation_cage", "level": 3})
	_reject(saves, base, "data center level out of range")
	base = parse_json(to_json(saved_json))
	base.cloud_payg_units = 121
	_reject(saves, base, "on-demand limit above maximum")
	base = parse_json(to_json(saved_json))
	base.cloud_contracts = ["contract_20_2014", "contract_20_2014"]
	_reject(saves, base, "duplicate cloud contract")
	base = parse_json(to_json(saved_json))
	base.cloud_contracts = ["missing_contract"]
	_reject(saves, base, "unknown cloud contract")
	base = parse_json(to_json(saved_json))
	base.next_infra_id = 1
	_reject(saves, base, "next infrastructure id behind existing ids")
	base = parse_json(to_json(saved_json))
	base.erase("racks")
	_reject(saves, base, "missing infrastructure block")
	base = parse_json(to_json(saved_json))
	base.month.erase("cloud")
	base.total.erase("cloud")
	_reject(saves, base, "version 4 ledger missing cloud category")
	base = parse_json(to_json(saved_json))
	base.servers[0].condition = "bad"
	_reject(saves, base, "non-numeric condition")

	# Corrupted version 3 saves are rejected.
	base = parse_json(to_json(v3_marketing))
	base.erase("marketing")
	for key in ["completed", "projects", "breakthroughs", "research_log", "cloud"]:
		base.erase(key)
	_reject(saves, base, "version 3 save with neither marketing, infrastructure nor research")
	base = parse_json(to_json(v3_marketing))
	base.marketing = []
	_reject(saves, base, "version 3 marketing not an object")
	base = parse_json(to_json(v3_marketing))
	base.marketing.campaigns[0].duration = 0
	_reject(saves, base, "version 3 invalid campaign")
	base = parse_json(to_json(saved_json))
	base.version = 3
	base.erase("marketing")
	base.erase("racks")
	_reject(saves, base, "version 3 partial infrastructure layout")
	_cleanup(saves)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
