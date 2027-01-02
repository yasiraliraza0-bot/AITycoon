extends Reference
# Infrastructure screens: statistics, hardware inventory, catalogue, servers, data centers, cloud and
# operating expenses. Like OfficePages/StaffPages this only renders state and sends commands to Game.run().

const UI = preload("res://Scripts/UI/UI.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Finance = preload("res://Scripts/Finance/Finance.gd")

const TABS = ["Overview", "Hardware", "Catalogue", "Servers", "Data centers", "Upgrades", "Cloud", "Expenses"]
const CATALOGUE_TABS = ["CPU", "GPU", "RAM", "Storage", "Network", "Servers", "Racks"]

static func build(root, game):
	UI.tabs(root, game, "infra_tab", TABS)
	var c = game.company
	var hw = game.sim.hardware
	match game.infra_tab:
		"Overview":
			_overview(root, game, c, hw)
		"Hardware":
			_hardware(root, game, c, hw)
		"Catalogue":
			_catalogue(root, game, c, hw)
		"Servers":
			_servers(root, game, c, hw)
		"Data centers":
			_datacenters(root, game, c, hw)
		"Upgrades":
			_upgrades(root, game, c)
		"Cloud":
			_cloud(root, game, c, hw)
		"Expenses":
			_expenses(root, game, c, hw)

# ---------------------------------------------------------------- overview

static func _overview(root, game, c, hw):
	var sim = game.sim
	var demand = sim.compute_demand(c)
	var s = Infrastructure.summary(c, hw, demand)
	var row = UI.hbox(root, 14)
	UI.stat(row, "Total capacity", "%d CU" % int(round(float(s.total_capacity))))
	UI.stat(row, "Demand today", "%d CU" % int(round(float(s.demand))))
	UI.stat(row, "Utilisation", _pct(s.utilization))
	UI.stat(row, "Research compute met", _pct(min(1.0, sim.compute_capacity_ratio(c))))
	var row2 = UI.hbox(root, 14)
	UI.stat(row2, "Owned capacity", "%d CU" % int(round(float(s.owned_capacity))))
	UI.stat(row2, "Hosted servers", "%d of %d" % [int(s.servers_hosted), int(s.servers_total)])
	UI.stat(row2, "Server reliability", _pct(s.reliability))
	UI.stat(row2, "Total draw", "%d W" % int(round(float(s.server_power_w) + float(s.rack_power_w))))

	var cap = UI.card(root, "Computing capacity")
	UI.line(cap, "Baseline (no hardware)", "%d CU" % int(round(float(s.baseline))))
	UI.line(cap, "Hosted servers", "%d CU" % int(round(float(s.server_capacity))))
	UI.line(cap, "Reserved cloud contracts", "%d CU" % int(round(float(s.contract_capacity))))
	UI.line(cap, "On-demand cloud limit", "%d CU" % Research.cloud_limit(c, game.sim.office, game.sim))
	UI.line(cap, "Total capacity", "%d CU" % int(round(float(s.total_capacity))), UI.color("ACCENT"))
	UI.line(cap, "Demand served", "%d of %d CU" % [int(round(float(s.served))), int(round(float(s.demand)))])
	cap.add_child(UI.note("Each active technology needs its own compute, shared with products. When demand exceeds capacity, research slows in proportion."))

	var gear = UI.card(root, "Hardware at a glance")
	UI.line(gear, "Memory installed", "%.0f GB (GPU memory %.0f GB)" % [float(s.memory_gb), float(s.vram_gb)])
	UI.line(gear, "Storage and network", "%.1f TB, %.0f Gbps" % [float(s.storage_tb), float(s.network_gbps)])
	UI.line(gear, "Servers and racks", "%d servers, %d of %d racks placed" % [int(s.servers_total), int(s.racks_placed), int(s.rack_count)])
	UI.line(gear, "Data centers", str(int(s.dc_count)))
	UI.line(gear, "Power", "%d W servers, %d W racks" % [int(round(float(s.server_power_w))), int(round(float(s.rack_power_w)))])

	var oc = Infrastructure.operating_costs(c, hw, demand)
	var cost = UI.card(root, "Infrastructure costs today")
	UI.line(cost, "Hardware upkeep", UI.money(int(round(float(oc.server_upkeep) + float(oc.rack_upkeep)))))
	UI.line(cost, "Data-center upkeep", UI.money(int(round(float(oc.dc_upkeep)))))
	UI.line(cost, "Electricity and cooling", UI.money(int(round(float(oc.utilities)))))
	UI.line(cost, "Cloud contracts", UI.money(int(round(float(oc.cloud_contracts)))))
	UI.line(cost, "Cloud on-demand", UI.money(int(round(float(oc.cloud_payg)))))
	UI.line(cost, "Total", UI.money(int(round(float(oc.total)))), UI.color("ACCENT"))
	cost.add_child(UI.note("A fresh company with no hardware pays nothing here. The Expenses tab shows the full daily breakdown and finance ledgers."))

# ---------------------------------------------------------------- hardware inventory

static func _hardware(root, game, c, hw):
	var spare = UI.card(root, "Spare components")
	var any = false
	for category in Infrastructure.CATEGORIES:
		for comp_id in c.components:
			var def = hw.components.get(comp_id)
			if def == null or def.category != category:
				continue
			any = true
			var row = UI.hbox(spare)
			row.add_child(UI.clipped("%s x%d - %s" % [def.label, int(c.components[comp_id]), hw.categories[category].label]))
			row.add_child(UI.command("Sell one for %s" % UI.money(Infrastructure.salvage_value(hw, def.price)), game, "sell_component", [comp_id, 1]))
	if not any:
		spare.add_child(UI.note("No spare parts. Buy components in the Catalogue, or decommission a server to get its parts back."))

	var servers = UI.card(root, "Servers (%d)" % c.servers.size())
	if c.servers.empty():
		servers.add_child(UI.note("You own no servers. Buy a server and matching parts in the Catalogue, then install the parts on the Servers tab."))
	for server in c.servers:
		var sdef = Infrastructure.server_def(hw, server)
		if sdef == null:
			continue
		var m = Infrastructure.server_metrics(c, hw, server)
		var row = UI.hbox(servers)
		row.add_child(UI.clipped("#%d %s - %s" % [int(server.id), sdef.label, _location_name(c, hw, server.rack)]))
		row.add_child(UI.label("Condition %d%%, %d CU" % [int(round(float(server.condition))), int(round(float(m.effective)))], 0, UI.color("MUTED")))
		row.add_child(UI.command("Decommission", game, "decommission_server", [int(server.id)]))
	if not c.servers.empty():
		servers.add_child(UI.note("Decommissioning returns installed parts to spares and pays salvage. Condition, parts and placement are managed on the Servers tab."))

	var racks = UI.card(root, "Racks (%d)" % c.racks.size())
	if c.racks.empty():
		racks.add_child(UI.note("You own no racks. Buy one in the Catalogue, then place servers into it on the Servers tab."))
	for rack in c.racks:
		var rdef = hw.racks.get(rack.model)
		if rdef == null:
			continue
		UI.line(racks, "#%d %s at %s" % [int(rack.id), rdef.label, _location_name(c, hw, rack.location)],
			"%d of %d U, %d of %d W" % [Infrastructure.rack_units(c, hw, rack), int(rdef.capacity),
			int(round(Infrastructure.rack_power(c, hw, rack))), int(rdef.power_capacity)])
		var row = UI.hbox(racks)
		row.add_child(UI.label("Move:", 0, UI.color("MUTED")))
		if int(rack.location) != Infrastructure.LOCATION_LOCAL:
			row.add_child(UI.command("Office server room", game, "move_rack", [int(rack.id), Infrastructure.LOCATION_LOCAL]))
		if int(rack.location) != Infrastructure.LOCATION_UNPLACED:
			row.add_child(UI.command("Unplace", game, "move_rack", [int(rack.id), Infrastructure.LOCATION_UNPLACED]))
		for dc in c.data_centers:
			if int(rack.location) != int(dc.id):
				row.add_child(UI.command("Data center #%d (%s)" % [int(dc.id), _dc_label(hw, dc)], game, "move_rack", [int(rack.id), int(dc.id)]))

# ---------------------------------------------------------------- catalogue

static func _catalogue(root, game, c, hw):
	UI.tabs(root, game, "infra_catalogue", CATALOGUE_TABS)
	var pick = game.infra_catalogue
	if pick == "Servers":
		for model_id in hw.servers:
			_server_card(root, game, c, hw, model_id, hw.servers[model_id])
		return
	if pick == "Racks":
		for model_id in hw.racks:
			_rack_card(root, game, c, hw, model_id, hw.racks[model_id])
		return
	var map = {"CPU": "cpu", "GPU": "gpu", "RAM": "ram", "Storage": "storage", "Network": "network"}
	var category = map.get(pick, "cpu")
	for comp_id in hw.components:
		var def = hw.components[comp_id]
		if def.category == category:
			_component_card(root, game, c, hw, comp_id, def)

static func _component_card(root, game, c, hw, comp_id, def):
	var v = UI.card(root, def.label)
	var owned = int(c.components.get(comp_id, 0))
	v.add_child(UI.note(def.note + (" You own %d." % owned if owned > 0 else "")))
	UI.line(v, hw.categories[def.category].metric, _component_effect(def))
	var price = Facility.price(c, int(def.price), def.category == "gpu")
	_price_line(v, price, int(def.price))
	UI.line(v, "Power and upkeep", "%d W, %s a day" % [int(def.power), UI.money(int(round(float(def.upkeep))))])
	UI.line(v, "Reliability", _pct(def.reliability))
	var on_sale = Infrastructure.available(def, c.day)
	UI.line(v, "Availability", Infrastructure.release_text(def), UI.color("GOOD") if on_sale else UI.color("MUTED"))
	if on_sale:
		v.add_child(UI.command("Buy for %s" % UI.money(price), game, "buy_component", [comp_id]))

static func _server_card(root, game, c, hw, model_id, def):
	var v = UI.card(root, def.label)
	v.add_child(UI.note(def.note))
	var price = Facility.price(game.company, int(def.price))
	_price_line(v, price, int(def.price))
	UI.line(v, "Size and power", "%d U, %d W, %s a day upkeep" % [int(def.capacity), int(def.power), UI.money(int(round(float(def.upkeep))))])
	UI.line(v, "Reliability", _pct(def.reliability))
	var slots = []
	for category in Infrastructure.CATEGORIES:
		slots.append("%s %d" % [hw.categories[category].label, int(def.slots[category])])
	UI.line(v, "Slots", PoolStringArray(slots).join(", "))
	var on_sale = Infrastructure.available(def, c.day)
	UI.line(v, "Availability", Infrastructure.release_text(def), UI.color("GOOD") if on_sale else UI.color("MUTED"))
	if on_sale:
		v.add_child(UI.command("Buy for %s" % UI.money(price), game, "buy_server", [model_id]))

static func _rack_card(root, game, c, hw, model_id, def):
	var v = UI.card(root, def.label)
	v.add_child(UI.note(def.note))
	UI.line(v, "Price", UI.money(int(def.price)))
	UI.line(v, "Capacity", "%d U, %d W power strip, %d W overhead" % [int(def.capacity), int(def.power_capacity), int(def.power)])
	UI.line(v, "Upkeep and reliability", "%s a day, %s" % [UI.money(int(round(float(def.upkeep)))), _pct(def.reliability)])
	var on_sale = Infrastructure.available(def, c.day)
	UI.line(v, "Availability", Infrastructure.release_text(def), UI.color("GOOD") if on_sale else UI.color("MUTED"))
	if on_sale:
		v.add_child(UI.command("Buy for %s" % UI.money(int(def.price)), game, "buy_rack", [model_id]))

# ---------------------------------------------------------------- server management

static func _servers(root, game, c, hw):
	if c.servers.empty():
		UI.card(root, "Server management").add_child(UI.note("You own no servers. Buy a server and matching parts in the Catalogue; a server needs a CPU, network card, storage and enough memory and GPU memory to produce usable compute."))
		return
	for server in c.servers:
		_server_panel(root, game, c, hw, server)

static func _server_panel(root, game, c, hw, server):
	var def = Infrastructure.server_def(hw, server)
	if def == null:
		return
	var m = Infrastructure.server_metrics(c, hw, server)
	var v = UI.card(root, "Server #%d - %s" % [int(server.id), def.label])
	var state = "Running normally." if m.problems.empty() else "Problems: " + PoolStringArray(m.problems).join(", ") + "."
	v.add_child(UI.note("Condition %d%%. %s. %s" % [int(round(float(server.condition))), _location_name(c, hw, server.rack), state]))
	UI.line(v, "Compute", "%d CU effective of %d raw" % [int(round(float(m.effective))), int(round(float(m.raw)))])
	UI.line(v, "Parts", "CPU score %.1f, GPU score %.1f, RAM %.0f GB, GPU memory %.0f GB, storage %.1f TB, network %.0f Gbps" % [
		float(m.cpu_perf), float(m.gpu_perf), float(m.ram_gb), float(m.vram_gb), float(m.storage_tb), float(m.network_gbps)])
	UI.line(v, "Power and reliability", "%d W, %s uptime when hosted" % [int(round(float(m.power))), _pct(m.reliability)])

	var actions = UI.hbox(v)
	var repair = Infrastructure.repair_cost(c, hw, int(server.id))
	actions.add_child(UI.command("Repair for %s" % UI.money(repair), game, "repair_server", [int(server.id)], float(server.condition) >= 100.0))
	actions.add_child(UI.command("Decommission and salvage", game, "decommission_server", [int(server.id)]))

	var rack_row = UI.hbox(v)
	rack_row.add_child(UI.label("Rack placement", 0, UI.color("MUTED")))
	if int(server.rack) != Infrastructure.LOCATION_UNPLACED:
		rack_row.add_child(UI.command("Take out of rack", game, "place_server", [int(server.id), Infrastructure.LOCATION_UNPLACED]))
	if c.racks.empty():
		rack_row.add_child(UI.label("No racks owned. Buy one in the Catalogue.", 0, UI.color("MUTED")))
	for rack in c.racks:
		if int(rack.id) == int(server.rack):
			continue
		var rdef = hw.racks.get(rack.model)
		if rdef == null:
			continue
		rack_row.add_child(UI.command("Move to %s #%d (%s)" % [rdef.label, int(rack.id), _location_name(c, hw, rack.location)], game, "place_server", [int(server.id), int(rack.id)]))

	for category in Infrastructure.CATEGORIES:
		var list = server.components[category]
		for i in range(0, list.size()):
			var comp = hw.components.get(list[i])
			if comp == null:
				continue
			var row = UI.hbox(v)
			row.add_child(UI.clipped("%s: %s" % [hw.categories[category].label, comp.label]))
			row.add_child(UI.command("Remove", game, "remove_component", [int(server.id), category, i]))

	var has_spares = false
	for comp_id in c.components:
		var comp = hw.components.get(comp_id)
		if comp == null or int(c.components[comp_id]) < 1:
			continue
		if not has_spares:
			v.add_child(UI.label("Install a spare", 0, UI.color("MUTED")))
			has_spares = true
		var row = UI.hbox(v)
		row.add_child(UI.clipped("%s spare: %s x%d" % [hw.categories[comp.category].label, comp.label, int(c.components[comp_id])]))
		row.add_child(UI.command("Install", game, "install_component", [int(server.id), comp_id]))
	if not has_spares:
		v.add_child(UI.note("No spare parts. Buy components in the Catalogue; when a category's slots are full, installing a better part swaps out the weakest installed one."))

# ---------------------------------------------------------------- data centers

static func _datacenters(root, game, c, hw):
	var local = Infrastructure.site_info(c, hw, Infrastructure.LOCATION_LOCAL)
	var lv = UI.card(root, local.label if local != null else "Office server room")
	if local != null:
		UI.line(lv, "Racks", "%d of %d" % [Infrastructure.site_rack_count(c, Infrastructure.LOCATION_LOCAL), int(local.racks)])
		UI.line(lv, "Power and cooling", "%d of %d W" % [int(round(Infrastructure.site_power(c, hw, Infrastructure.LOCATION_LOCAL))), int(local.power_w)])
		UI.line(lv, "Electricity", "$%.2f per kWh, PUE %.2f" % [float(local.electricity_rate), float(local.pue)])
		UI.line(lv, "Reliability", _pct(local.reliability))
	lv.add_child(UI.note("The office server room is cheap and limited to one rack. Move racks here from the Hardware tab, or build a data center below for more room and power."))

	for dc in c.data_centers:
		var def = hw.data_centers.get(dc.model)
		if def == null:
			continue
		var site = Infrastructure.site_info(c, hw, int(dc.id))
		var level = int(dc.level)
		var lvl = def.levels[level]
		var card = UI.card(root, "%s #%d - level %d of %d" % [def.label, int(dc.id), level + 1, def.levels.size()])
		_picture(card, game, def, level)
		if site != null:
			UI.line(card, "Racks", "%d of %d" % [Infrastructure.site_rack_count(c, int(dc.id)), int(site.racks)])
			UI.line(card, "Power and cooling", "%d of %d W" % [int(round(Infrastructure.site_power(c, hw, int(dc.id)))), int(site.power_w)])
			UI.line(card, "Reliability", _pct(site.reliability))
		UI.line(card, "Electricity and upkeep", "$%.2f per kWh, PUE %.2f, %s a day" % [float(def.electricity_rate), float(def.pue), UI.money(int(round(float(lvl.upkeep))))])
		if level + 1 < def.levels.size():
			var next_lvl = def.levels[level + 1]
			card.add_child(UI.note("Next level: %d racks, %d W, upkeep %s a day." % [int(next_lvl.racks), int(next_lvl.power_w), UI.money(int(round(float(next_lvl.upkeep))))]))
			card.add_child(UI.command("Expand for %s" % UI.money(Infrastructure.expand_cost(hw, dc)), game, "expand_datacenter", [int(dc.id)]))
		else:
			card.add_child(UI.label("Maximum size reached", 0, UI.color("MUTED")))
		var names = []
		for rack in c.racks:
			if int(rack.location) == int(dc.id):
				var rdef = hw.racks.get(rack.model)
				names.append("#%d %s" % [int(rack.id), rdef.label if rdef != null else str(rack.model)])
		if names.empty():
			card.add_child(UI.note("No racks here yet. Move a rack from the Hardware tab."))
		else:
			card.add_child(UI.note("Racks here: " + PoolStringArray(names).join(", ") + "."))

	for model_id in hw.data_centers:
		var def = hw.data_centers[model_id]
		var card = UI.card(root, "Build: " + def.label)
		card.add_child(UI.note(def.note))
		_picture(card, game, def, 0)
		for i in range(0, def.levels.size()):
			var lvl = def.levels[i]
			var cost = "build %s" % UI.money(int(lvl.cost)) if i == 0 else "expand %s" % UI.money(int(lvl.cost))
			card.add_child(UI.label("Level %d: %d racks, %d W, %s, upkeep %s a day" % [i + 1, int(lvl.racks), int(lvl.power_w), cost, UI.money(int(round(float(lvl.upkeep))))], 0, UI.color("MUTED")))
		UI.line(card, "Electricity", "$%.2f per kWh, PUE %.2f" % [float(def.electricity_rate), float(def.pue)])
		var locked = Infrastructure.locked_reason(c, hw, model_id)
		if locked != "":
			card.add_child(UI.note(locked))
		card.add_child(UI.command("Construct for %s" % UI.money(int(def.levels[0].cost)), game, "construct_datacenter", [model_id], locked != ""))

static func _picture(card, game, def, level):
	var path = "res://Assets/DataCenters/%s.webp" % def.images[level]
	if not ResourceLoader.exists(path):
		card.add_child(UI.note("Picture unavailable: " + path))
		return
	var picture = TextureRect.new()
	picture.texture = load(path)
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.rect_min_size = Vector2(0, 260)
	card.add_child(picture)
	card.add_child(UI.button("Zoom in", game, "zoom_office", [picture.texture]))

# ---------------------------------------------------------------- cloud

static func _cloud(root, game, c, hw):
	var s = Infrastructure.summary(c, hw, game.sim.compute_demand(c))
	var payg = hw.cloud.payg
	var top = UI.card(root, "Cloud capacity today")
	UI.line(top, "Reserved contracts", "%d CU" % int(round(float(s.contract_capacity))))
	UI.line(top, "On-demand limit", "%d CU" % Research.cloud_limit(c, game.sim.office, game.sim))
	UI.line(top, "On-demand used", "%d of %d units" % [int(round(float(s.payg_used_units))), int(c.cloud_payg_units)])
	UI.line(top, "Cloud cost today", "%s (%s contracts, %s on-demand)" % [
		UI.money(int(s.contract_daily_cost) + int(s.payg_cost)), UI.money(int(s.contract_daily_cost)), UI.money(int(s.payg_cost))], UI.color("ACCENT"))
	top.add_child(UI.note("Reserved contracts cost the same every day (1/30 of the monthly price). On-demand compute is billed only for units used after your own servers and reserved contracts, at %s per unit a day. Cloud capacity is scaled by provider reliability." % UI.money(int(round(float(payg.price_per_unit_day))))))

	var pc = UI.card(root, "On-demand cloud compute")
	if not Infrastructure.available(payg, c.day):
		pc.add_child(UI.label(Infrastructure.release_text(payg), 0, UI.color("MUTED")))
	else:
		pc.add_child(UI.note("%s Current limit: %d units (step %d, maximum %d)." % [payg.note, int(c.cloud_payg_units), int(payg.step), Research.cloud_limit(c, game.sim.office, game.sim)]))
		var row = UI.hbox(pc, 8)
		var step = int(payg.step)
		var cur = int(c.cloud_payg_units)
		var max_units = Research.cloud_limit(c, game.sim.office, game.sim)
		row.add_child(UI.command("- %d units" % step, game, "set_cloud_payg", [max(0, cur - step)], cur <= 0))
		row.add_child(UI.label("%d units%s" % [cur, " (max)" if cur >= max_units else ""], 0, null, true))
		row.add_child(UI.command("+ %d units" % step, game, "set_cloud_payg", [min(max_units, cur + step)], cur >= max_units))
		row.add_child(UI.command("Set 0", game, "set_cloud_payg", [0], cur == 0))
		row.add_child(UI.command("Set maximum", game, "set_cloud_payg", [max_units], cur >= max_units))
		UI.line(pc, "Price", "%s per unit-day" % UI.money(int(round(float(payg.price_per_unit_day)))))
		UI.line(pc, "Unit and reliability", "%.2f CU per unit, %s reliability" % [float(payg.unit_compute), _pct(payg.reliability)])

	UI.card(root, "Reserved cloud contracts (%d of %d)" % [c.cloud_contracts.size(), int(hw.cloud.max_contracts)]).add_child(
		UI.note("A contract adds fixed capacity at a lower price per unit and is billed daily. You can hold at most %d contracts." % int(hw.cloud.max_contracts)))
	for contract_id in hw.cloud.contracts:
		var def = hw.cloud.contracts[contract_id]
		var card = UI.card(root, def.label)
		card.add_child(UI.note(def.note))
		UI.line(card, "Capacity", "%d units, reliability %s" % [int(def.units), _pct(def.reliability)])
		UI.line(card, "Price", "%s a month (%s a day)" % [UI.money(int(def.monthly_cost)), UI.money(Infrastructure.contract_daily_cost(def))])
		if not Infrastructure.available(def, c.day):
			UI.line(card, "Availability", Infrastructure.release_text(def), UI.color("MUTED"))
		elif contract_id in c.cloud_contracts:
			UI.line(card, "Status", "Active", UI.color("GOOD"))
			card.add_child(UI.command("Cancel contract", game, "cloud_cancel_contract", [contract_id]))
		else:
			card.add_child(UI.command("Subscribe for %s a month" % UI.money(int(def.monthly_cost)), game, "cloud_buy_contract", [contract_id], c.cloud_contracts.size() >= int(hw.cloud.max_contracts)))

# ---------------------------------------------------------------- operating expenses

static func _expenses(root, game, c, hw):
	var sim = game.sim
	var demand = sim.compute_demand(c)
	var oc = Infrastructure.operating_costs(c, hw, demand)
	var costs = sim.daily_costs(c)
	var card = UI.card(root, "Infrastructure operating costs a day")
	UI.line(card, "Server upkeep", UI.money(int(round(float(oc.server_upkeep)))))
	UI.line(card, "Rack upkeep", UI.money(int(round(float(oc.rack_upkeep)))))
	UI.line(card, "Data-center upkeep", UI.money(int(round(float(oc.dc_upkeep)))))
	UI.line(card, "Electricity", UI.money(int(round(float(oc.electricity)))))
	UI.line(card, "Cooling", UI.money(int(round(float(oc.cooling)))))
	UI.line(card, "Cloud contracts", UI.money(int(round(float(oc.cloud_contracts)))))
	UI.line(card, "Cloud on-demand", UI.money(int(round(float(oc.cloud_payg)))))
	UI.line(card, "Total infrastructure", UI.money(int(round(float(oc.total)))), UI.color("ACCENT"))

	var day = UI.card(root, "Total running costs a day")
	var total = sim.daily_research_cost(c)
	for key in ["salaries", "rent", "operations", "maintenance", "utilities", "cloud"]:
		UI.line(day, Finance.label(key), UI.money(int(round(float(costs[key])))))
		total += int(round(float(costs[key])))
	UI.line(day, "Research while active", UI.money(sim.daily_research_cost(c)))
	UI.line(day, "Total", UI.money(total), UI.color("ACCENT"))
	day.add_child(UI.note("Maintenance includes office upkeep and hardware upkeep. Staff with infrastructure or finance skills lower maintenance and operations; difficulty adjusts salaries, rent, operations and office upkeep. Purchases such as hardware and construction are recorded under Hardware and construction in the ledger."))

	var ledger = UI.card(root, "Finance ledgers")
	UI.line(ledger, "Category", "This month / since founding", UI.color("MUTED"))
	for key in Finance.CATEGORIES:
		if key == "revenue":
			continue
		UI.line(ledger, Finance.label(key), "%s / %s" % [UI.money(c.finance.month[key]), UI.money(c.finance.total[key])])

# ---------------------------------------------------------------- helpers

static func _pct(value):
	return "%d%%" % int(round(100.0 * float(value)))

static func _component_effect(def):
	match def.category:
		"cpu":
			return "Compute score %s" % str(def.performance)
		"gpu":
			return "Compute score %s, %s GB GPU memory" % [str(def.performance), str(def.capacity)]
		"ram":
			return "%s GB capacity" % str(def.capacity)
		"storage":
			return "%s TB capacity, speed score %s" % [str(def.capacity), str(def.performance)]
		"network":
			return "%s Gbps bandwidth" % str(def.capacity)
	return str(def.performance)

static func _dc_label(hw, dc):
	var def = hw.data_centers.get(dc.model)
	if def == null:
		return str(dc.model)
	return "%s, level %d" % [def.label, int(dc.level) + 1]

static func _location_name(c, hw, location):
	var loc = int(location)
	if loc == Infrastructure.LOCATION_UNPLACED:
		return "Unplaced"
	if loc == Infrastructure.LOCATION_LOCAL:
		return str(hw.local_office.label)
	var dc = Infrastructure.find_datacenter(c, loc)
	if dc == null:
		return "Unknown site"
	return _dc_label(hw, dc)

# ---------------------------------------------------------------- upgrades

static func _price_line(v, price, usual):
	if price == usual:
		UI.line(v, "Price", UI.money(price))
	else:
		UI.line(v, "Price (usually %s)" % UI.money(usual), UI.money(price), UI.color("BAD" if price > usual else "GOOD"))

static func _row(parent, text, note = ""):
	var row = UI.hbox(parent, 8)
	var label = UI.clipped(text)
	if note != "":
		label.hint_tooltip = note
		label.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(label)
	return row

static func _upgrades(root, game, c):
	var s = Facility.state(c)
	var market = UI.card(root, "Supply and power contracts")
	if s.shortage_until > c.day:
		UI.badge(market, "Chip shortage for %d more days" % (s.shortage_until - c.day), "BAD")
	if s.brownout_until > c.day:
		UI.badge(market, "Power cut in progress", "BAD")
	var supply = _row(market, "Chip supply deal: 15% off and no shortage prices for a year")
	if s.supply_until > c.day:
		UI.badge(supply, "%d days left" % (s.supply_until - c.day), "GOOD")
	else:
		supply.add_child(UI.command("Sign (%s)" % UI.money(Facility.SUPPLY_FEE), game, "sign_supply", [], s.shortage_until > c.day))
	var power = _row(market, "Fixed-price power: electricity 15% cheaper for a year")
	if s.contract_until > c.day:
		UI.badge(power, "%d days left" % (s.contract_until - c.day), "GOOD")
	else:
		power.add_child(UI.command("Sign (%s)" % UI.money(Facility.POWER_FEE), game, "sign_power", []))
	var upgrades = UI.card(root, "Engineering")
	for key in Facility.UPGRADES:
		var info = Facility.UPGRADES[key]
		var level = s[key]
		var row = _row(upgrades, "%s%s" % [info.label, "" if info.costs.size() == 1 else ", level %d of %d" % [level, info.costs.size()]], info.note)
		if key == "chips" and s.chips_due > c.day:
			UI.badge(row, "Arrives in %d days" % (s.chips_due - c.day), "WARN")
		elif level >= info.costs.size():
			UI.badge(row, "Installed", "GOOD")
		else:
			var later = Facility.year(c) < info.year
			row.add_child(UI.command("From %d" % info.year if later else "Buy " + UI.money(info.costs[level]), game, "upgrade", [key], later))
		var about = UI.note(info.note)
		upgrades.add_child(about)
	var plants = UI.card(root, "Own power plants")
	for kind in Facility.PLANTS:
		var info = Facility.PLANTS[kind]
		var row = _row(plants, "%s: cuts the electricity bill by %d%%" % [info.label, int(round(info.saving * 100))])
		if kind in s.plants:
			UI.badge(row, "Running", "GOOD")
		else:
			var later = Facility.year(c) < info.year
			row.add_child(UI.command("From %d" % info.year if later else "Build " + UI.money(info.cost), game, "build_plant", [kind], later))
	var edge = UI.card(root, "Edge nodes: %d of %d" % [s.edge, Facility.MAX_EDGE])
	edge.add_child(UI.note("Small servers near your users: %d compute units each, happier users for the first three, %s a day each." % [Facility.EDGE_UNITS, UI.money(Facility.EDGE_UPKEEP)]))
	var h = UI.hbox(edge)
	h.add_child(UI.command("Add one (%s)" % UI.money(Facility.EDGE_COST), game, "add_edge", [], s.edge >= Facility.MAX_EDGE))
	h.add_child(UI.command("Remove one", game, "remove_edge", [], s.edge <= 0))
	var sites = UI.card(root, "Where to build the next data center")
	var picks = UI.hbox(sites, 6)
	for region in Facility.REGIONS:
		picks.add_child(UI.skin(UI.toggle(Facility.REGIONS[region].label, game, "run", ["set_region", [region]], s.region == region), "tab"))
	sites.add_child(UI.note("Cold north: cooling 40% cheaper, upkeep 10% higher. Tax haven: upkeep 20% lower, cooling 10% dearer. Big air-cooled clusters slow in summer; big water users get fined."))
	var news = UI.card(root, "Facility log")
	if s.log.empty():
		news.add_child(UI.note("Nothing yet."))
	for i in range(s.log.size() - 1, int(max(-1, s.log.size() - 7)), -1):
		news.add_child(UI.note("%s: %s" % [Calendar.text(s.log[i].day), s.log[i].text]))
