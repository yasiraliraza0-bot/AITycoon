extends Reference

const Facility = preload("res://Scripts/Facility/Facility.gd")
const TechData = preload("res://Scripts/Research/TechData.gd")
const TechEffects = preload("res://Scripts/Research/TechEffects.gd")
# Hardware, data-center and cloud rules. Static, no UI or scene dependencies.
# Every player command returns "" on success or a message that explains why not.
# Definitions live in Data/hardware.json; balance notes are in Docs/INFRASTRUCTURE.md.

const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const CATEGORIES = ["cpu", "gpu", "ram", "storage", "network"]
const LOCATION_UNPLACED = 0
const LOCATION_LOCAL = -1
const MAX_COUNT = 1000000000
const EPSILON = 0.0001

# ---------------------------------------------------------------- definitions

static func _is_leap(year):
	return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)

# Day number of the first day of a "YYYY-MM" release string. Day 0 is 1 Jan 2014.
static func release_day(text):
	var parts = str(text).split("-")
	if parts.size() < 2:
		return 999999
	var year = int(parts[0])
	var month = clamp(int(parts[1]), 1, 12)
	if year < 2014:
		return 0
	var days = 0
	for y in range(2014, year):
		if _is_leap(y):
			days += 366
		else:
			days += 365
	var month_days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if _is_leap(year):
		month_days[1] = 29
	for i in range(0, month - 1):
		days += int(month_days[i])
	return days

static func available(def, day):
	if typeof(def) != TYPE_DICTIONARY or not def.has("release"):
		return true
	return day >= release_day(def.release)

static func release_text(def):
	if typeof(def) != TYPE_DICTIONARY or not def.has("release"):
		return "Available now"
	return "Available " + Calendar.text(release_day(def.release))

static func find_server(c, id):
	for s in c.servers:
		if int(s.id) == int(id):
			return s
	return null

static func find_rack(c, id):
	for r in c.racks:
		if int(r.id) == int(id):
			return r
	return null

static func find_datacenter(c, id):
	for dc in c.data_centers:
		if int(dc.id) == int(id):
			return dc
	return null

static func empty_components():
	return {"cpu": [], "gpu": [], "ram": [], "storage": [], "network": []}

# ---------------------------------------------------------------- purchasing

static func buy_component(c, hw, comp_id):
	var def = hw.components.get(comp_id)
	if def == null:
		return "Unknown component."
	if not available(def, c.day):
		return "%s is not on sale yet (%s)." % [def.label, release_text(def).to_lower()]
	if not c.finance.spend("infrastructure", Facility.price(c, int(def.price), def.get("category") == "gpu")):
		return "Not enough cash."
	c.components[comp_id] = int(c.components.get(comp_id, 0)) + 1
	return ""

static func sell_component(c, hw, comp_id, count = 1):
	var def = hw.components.get(comp_id)
	if def == null:
		return "Unknown component."
	var n = int(count)
	var owned = int(c.components.get(comp_id, 0))
	if n < 1 or owned < n:
		return "No spare %s to sell." % def.label
	var value = salvage_value(hw, def.price) * n
	c.components[comp_id] = owned - n
	if c.components[comp_id] <= 0:
		c.components.erase(comp_id)
	c.finance.earn(value, "asset_sales")
	return ""

static func salvage_value(hw, price):
	return int(round(float(price) * float(hw.resale_rate)))

static func buy_server(c, hw, model_id):
	var def = hw.servers.get(model_id)
	if def == null:
		return "Unknown server model."
	if not available(def, c.day):
		return "%s is not on sale yet (%s)." % [def.label, release_text(def).to_lower()]
	if not c.finance.spend("infrastructure", Facility.price(c, int(def.price))):
		return "Not enough cash."
	c.servers.append({"id": c.next_infra_id, "model": model_id, "rack": LOCATION_UNPLACED,
		"components": empty_components(), "installed_day": c.day, "condition": 100.0})
	c.next_infra_id += 1
	return ""

# Selling a server returns every installed part to the spare inventory.
static func decommission_server(c, hw, server_id):
	var server = find_server(c, server_id)
	if server == null:
		return "That server no longer exists."
	var def = hw.servers[server.model]
	for category in CATEGORIES:
		for comp_id in server.components[category]:
			c.components[comp_id] = int(c.components.get(comp_id, 0)) + 1
	var value = int(round(salvage_value(hw, def.price) * clamp(float(server.condition) / 100.0, 0.0, 1.0)))
	if value > 0:
		c.finance.earn(value, "asset_sales")
	c.servers.erase(server)
	return ""

static func buy_rack(c, hw, model_id):
	var def = hw.racks.get(model_id)
	if def == null:
		return "Unknown rack model."
	if not available(def, c.day):
		return "%s is not on sale yet (%s)." % [def.label, release_text(def).to_lower()]
	if not c.finance.spend("infrastructure", int(def.price)):
		return "Not enough cash."
	c.racks.append({"id": c.next_infra_id, "model": model_id, "location": LOCATION_UNPLACED})
	c.next_infra_id += 1
	return ""

# ---------------------------------------------------------------- racks and hosting

static func server_def(hw, server):
	return hw.servers.get(server.model)

static func server_power(hw, server):
	var def = server_def(hw, server)
	if def == null:
		return 0.0
	var power = float(def.power)
	for category in CATEGORIES:
		for comp_id in server.components[category]:
			var comp = hw.components.get(comp_id)
			if comp != null:
				power += float(comp.power)
	return power

static func rack_power(c, hw, rack, skip_server_id = -1):
	var def = hw.racks.get(rack.model)
	var power = float(def.power) if def != null else 0.0
	for s in c.servers:
		if int(s.rack) == int(rack.id) and int(s.id) != int(skip_server_id):
			power += server_power(hw, s)
	return power

static func rack_units(c, hw, rack, skip_server_id = -1):
	var used = 0
	for s in c.servers:
		if int(s.rack) == int(rack.id) and int(s.id) != int(skip_server_id):
			var def = server_def(hw, s)
			if def != null:
				used += int(def.capacity)
	return used

static func site_info(c, hw, location):
	if int(location) == LOCATION_LOCAL:
		var lo = hw.local_office
		return {"label": lo.label, "racks": int(lo.rack_limit), "power_w": float(lo.power_limit_w),
			"cooling_w": float(lo.power_limit_w), "electricity_rate": float(lo.electricity_rate),
			"pue": float(lo.pue), "reliability": float(lo.reliability)}
	var dc = find_datacenter(c, location)
	if dc == null:
		return null
	var def = hw.data_centers.get(dc.model)
	if def == null or int(dc.level) < 0 or int(dc.level) >= def.levels.size():
		return null
	var lvl = def.levels[int(dc.level)]
	return {"label": def.label, "racks": int(lvl.racks), "power_w": float(lvl.power_w),
		"cooling_w": float(lvl.cooling_w), "electricity_rate": float(def.electricity_rate),
		"pue": float(def.pue), "reliability": float(lvl.reliability)}

static func site_rack_count(c, location, skip_rack_id = 0):
	var count = 0
	for r in c.racks:
		if int(r.location) == int(location) and int(r.id) != int(skip_rack_id):
			count += 1
	return count

static func site_power(c, hw, location, skip_server_id = -1):
	var power = 0.0
	for r in c.racks:
		if int(r.location) != int(location):
			continue
		var def = hw.racks.get(r.model)
		if def != null:
			power += float(def.power)
		for s in c.servers:
			if int(s.rack) == int(r.id) and int(s.id) != int(skip_server_id):
				power += server_power(hw, s)
	return power

static func move_rack(c, hw, rack_id, location):
	var rack = find_rack(c, rack_id)
	if rack == null:
		return "That rack no longer exists."
	var loc = int(location)
	if loc != LOCATION_LOCAL and loc != LOCATION_UNPLACED and find_datacenter(c, loc) == null:
		return "Choose the office server room, a data center, or unplace the rack."
	if int(rack.location) == loc:
		return "The rack is already there."
	if loc == LOCATION_UNPLACED:
		rack.location = LOCATION_UNPLACED
		return ""
	var site = site_info(c, hw, loc)
	if site == null:
		return "That site is not available."
	if site_rack_count(c, loc) + 1 > int(site.racks):
		return "%s cannot hold another rack (%d rack limit)." % [site.label, int(site.racks)]
	# The servers inside the rack move with it, so check the destination power budget.
	# Include the rack's own overhead draw as well as the installed servers.
	var rack_def = hw.racks.get(rack.model)
	if rack_def == null:
		return "Unknown rack hardware definition."
	var power = site_power(c, hw, loc) + float(rack_def.power)
	for s in c.servers:
		if int(s.rack) == int(rack.id):
			power += server_power(hw, s)
	if power > float(site.power_w) + EPSILON:
		return "%s does not have enough power capacity for this rack (%.0f W of %.0f W)." % [site.label, power, float(site.power_w)]
	if power > float(site.cooling_w) + EPSILON:
		return "%s cannot cool this rack (%.0f W of %.0f W)." % [site.label, power, float(site.cooling_w)]
	rack.location = loc
	return ""

static func place_server(c, hw, server_id, rack_id):
	var server = find_server(c, server_id)
	if server == null:
		return "That server no longer exists."
	var target = int(rack_id)
	if target == LOCATION_UNPLACED:
		server.rack = LOCATION_UNPLACED
		return ""
	var rack = find_rack(c, target)
	if rack == null:
		return "That rack no longer exists."
	var rack_def = hw.racks.get(rack.model)
	var server_model = server_def(hw, server)
	if rack_def == null or server_model == null:
		return "Unknown hardware definition."
	var used = rack_units(c, hw, rack, server.id) + int(server_model.capacity)
	if used > int(rack_def.capacity):
		return "The %s has not enough free rack units (%d of %d used)." % [rack_def.label, used, int(rack_def.capacity)]
	var power = rack_power(c, hw, rack, server.id) + server_power(hw, server)
	if power > float(rack_def.power_capacity) + EPSILON:
		return "The %s power strip is full (%.0f W of %d W)." % [rack_def.label, power, int(rack_def.power_capacity)]
	var loc = int(rack.location)
	if loc != LOCATION_UNPLACED:
		var site = site_info(c, hw, loc)
		if site == null:
			return "The rack is in an unknown location."
		var site_total = site_power(c, hw, loc, server.id) + server_power(hw, server)
		if site_total > float(site.power_w) + EPSILON:
			return "%s does not have enough power capacity (%.0f W of %.0f W)." % [site.label, site_total, float(site.power_w)]
		if site_total > float(site.cooling_w) + EPSILON:
			return "%s cannot cool this load (%.0f W of %.0f W)." % [site.label, site_total, float(site.cooling_w)]
	server.rack = target
	return ""

# ---------------------------------------------------------------- components in servers

# Higher is better inside one category: compute score for CPU/GPU, capacity for the rest.
static func component_score(hw, comp_id):
	var def = hw.components.get(comp_id)
	if def == null:
		return 0.0
	if def.category == "cpu" or def.category == "gpu":
		return float(def.performance)
	return float(def.capacity)

static func install_component(c, hw, server_id, comp_id):
	var server = find_server(c, server_id)
	if server == null:
		return "That server no longer exists."
	var comp = hw.components.get(comp_id)
	if comp == null:
		return "Unknown component."
	var owned = int(c.components.get(comp_id, 0))
	if owned < 1:
		return "You have no spare %s." % comp.label
	var model = server_def(hw, server)
	if model == null or not model.slots.has(comp.category):
		return "This server cannot take that kind of component."
	var list = server.components[comp.category]
	var limit = int(model.slots[comp.category])
	var replaced = ""
	if list.size() >= limit:
		# Upgrade in place: the weakest installed part makes room for a better one.
		var worst_index = 0
		for i in range(1, list.size()):
			if component_score(hw, list[i]) < component_score(hw, list[worst_index]):
				worst_index = i
		if component_score(hw, comp_id) <= component_score(hw, list[worst_index]) + EPSILON:
			return "All %s slots are full and none of the installed parts is weaker than the %s." % [hw.categories[comp.category].label.to_lower(), comp.label]
		replaced = list[worst_index]
	# Check the power budget at the rack and site before committing anything.
	var new_power = server_power(hw, server) + float(comp.power)
	if replaced != "":
		new_power -= float(hw.components[replaced].power)
	if int(server.rack) != LOCATION_UNPLACED:
		var rack = find_rack(c, server.rack)
		if rack == null:
			return "The server is in a rack that no longer exists."
		var rack_def = hw.racks[rack.model]
		if rack_power(c, hw, rack, server.id) + new_power > float(rack_def.power_capacity) + EPSILON:
			return "The %s power strip is full." % rack_def.label
		var loc = int(rack.location)
		if loc != LOCATION_UNPLACED:
			var site = site_info(c, hw, loc)
			if site == null:
				return "The rack is in an unknown location."
			var total = site_power(c, hw, loc, server.id) + new_power
			if total > float(site.power_w) + EPSILON:
				return "%s does not have enough power capacity." % site.label
			if total > float(site.cooling_w) + EPSILON:
				return "%s cannot cool this load." % site.label
	# Commit: take the new part, return any replaced part to inventory.
	c.components[comp_id] = owned - 1
	if c.components[comp_id] <= 0:
		c.components.erase(comp_id)
	if replaced != "":
		var worst_index2 = list.find(replaced)
		list.remove(worst_index2)
		c.components[replaced] = int(c.components.get(replaced, 0)) + 1
	list.append(comp_id)
	return ""

static func remove_component(c, hw, server_id, category, index):
	var server = find_server(c, server_id)
	if server == null:
		return "That server no longer exists."
	if not category in CATEGORIES:
		return "Unknown component category."
	var list = server.components[category]
	if int(index) < 0 or int(index) >= list.size():
		return "That slot is already empty."
	var comp_id = list[int(index)]
	list.remove(int(index))
	c.components[comp_id] = int(c.components.get(comp_id, 0)) + 1
	return ""

# ---------------------------------------------------------------- repair and wear

static func repair_cost(c, hw, server_id):
	var server = find_server(c, server_id)
	if server == null:
		return 0
	var def = server_def(hw, server)
	if def == null:
		return 0
	return int(ceil(max(0.0, 100.0 - float(server.condition)) / 100.0 * float(def.price) * float(hw.repair_fraction)))

static func repair_server(c, hw, server_id):
	var server = find_server(c, server_id)
	if server == null:
		return "That server no longer exists."
	if float(server.condition) >= 100.0:
		return "That server is already in perfect condition."
	var cost = repair_cost(c, hw, server_id)
	if not c.finance.spend("maintenance", cost):
		return "Not enough cash."
	server.condition = 100.0
	return ""

# ---------------------------------------------------------------- data centers

static func construct_datacenter(c, hw, model_id):
	var def = hw.data_centers.get(model_id)
	if def == null:
		return "Unknown data-center type."
	if not available(def, c.day):
		return "%s is not available yet." % def.label
	var needed = locked_reason(c, hw, model_id)
	if needed != "":
		return needed
	var cost = int(def.levels[0].cost)
	if not c.finance.spend("infrastructure", cost):
		return "Not enough cash."
	c.data_centers.append({"id": c.next_infra_id, "model": model_id, "level": 0})
	Facility.place_site(c, c.next_infra_id)
	c.next_infra_id += 1
	return ""

# Sites are built small to big: the one before must be fully expanded.
static func locked_reason(c, hw, model_id):
	var need = hw.data_centers[model_id].get("requires", "")
	if need == "":
		return ""
	var before = hw.data_centers[need]
	for dc in c.data_centers:
		if dc.model == need and int(dc.level) == before.levels.size() - 1:
			return ""
	return "First build a %s and expand it to level %d." % [before.label.to_lower(), before.levels.size()]

static func expand_cost(hw, dc):
	var def = hw.data_centers.get(dc.model)
	if def == null or int(dc.level) + 1 >= def.levels.size():
		return 0
	return int(def.levels[int(dc.level) + 1].cost)

static func expand_datacenter(c, hw, dc_id):
	var dc = find_datacenter(c, dc_id)
	if dc == null:
		return "That data center no longer exists."
	var def = hw.data_centers.get(dc.model)
	if def == null:
		return "Unknown data-center type."
	if int(dc.level) + 1 >= def.levels.size():
		return "%s is already at its maximum size." % def.label
	var cost = expand_cost(hw, dc)
	if not c.finance.spend("infrastructure", cost):
		return "Not enough cash."
	dc.level = int(dc.level) + 1
	return ""

# ---------------------------------------------------------------- cloud

static func set_cloud_payg(c, hw, units):
	var payg = hw.cloud.payg
	if not available(payg, c.day):
		return "On-demand cloud compute is not available yet."
	var n = int(units)
	var limit = int(payg.max_units)
	if n < 0 or n > limit:
		return "On-demand units must be between 0 and %d. Research can increase this limit." % limit
	c.cloud_payg_units = n
	c.cloud = n # compatibility mirror for the Phase 3 research UI and v3 saves
	return ""

static func cloud_buy_contract(c, hw, contract_id):
	var def = hw.cloud.contracts.get(contract_id)
	if def == null:
		return "Unknown cloud contract."
	if not available(def, c.day):
		return "%s is not offered yet (%s)." % [def.label, release_text(def).to_lower()]
	if contract_id in c.cloud_contracts:
		return "You already have that contract."
	if c.cloud_contracts.size() >= int(hw.cloud.max_contracts):
		return "You can hold at most %d cloud contracts." % int(hw.cloud.max_contracts)
	c.cloud_contracts.append(contract_id)
	return ""

static func cloud_cancel_contract(c, hw, contract_id):
	if not contract_id in hw.cloud.contracts:
		return "Unknown cloud contract."
	if not contract_id in c.cloud_contracts:
		return "You do not have that contract."
	c.cloud_contracts.erase(contract_id)
	return ""

static func contract_daily_cost(def):
	return int(round(float(def.monthly_cost) / 30.0))

# ---------------------------------------------------------------- computing capacity

static func _average(values, fallback):
	if values.empty():
		return fallback
	var sum = 0.0
	for v in values:
		sum += float(v)
	return sum / values.size()

# Detailed numbers for one server. Hosted servers contribute effective compute.
static func server_metrics(c, hw, server):
	var def = server_def(hw, server)
	var result = {"raw": 0.0, "effective": 0.0, "power": 0.0, "cpu_perf": 0.0, "gpu_perf": 0.0,
		"ram_gb": 0.0, "vram_gb": 0.0, "storage_tb": 0.0, "network_gbps": 0.0,
		"ram_factor": 1.0, "network_factor": 1.0, "storage_factor": 1.0, "condition_factor": 1.0,
		"uptime": 0.0, "hosted": false, "site": "", "racks": 0, "reliability": 0.0, "problems": []}
	if def == null:
		result.problems.append("Unknown server model")
		return result
	var reliabilities = []
	for category in CATEGORIES:
		for comp_id in server.components[category]:
			var comp = hw.components.get(comp_id)
			if comp == null:
				continue
			reliabilities.append(float(comp.reliability))
			match category:
				"cpu":
					result.cpu_perf += float(comp.performance)
				"gpu":
					result.gpu_perf += float(comp.performance)
					result.vram_gb += float(comp.capacity)
				"ram":
					result.ram_gb += float(comp.capacity)
				"storage":
					result.storage_tb += float(comp.capacity)
				"network":
					result.network_gbps += float(comp.capacity)
	result.power = server_power(hw, server)
	result.raw = result.cpu_perf * float(hw.cpu_weight) + result.gpu_perf
	if server.components.cpu.empty():
		result.raw = 0.0
		result.problems.append("Needs a CPU to run")
	if result.vram_gb > 0.0:
		result.ram_factor = min(1.0, result.ram_gb / (result.vram_gb * float(hw.ram_per_gpu_vram)))
	if result.raw > 0.0:
		result.network_factor = min(1.0, result.network_gbps / (result.raw * float(hw.network_gbps_per_compute)))
		result.storage_factor = min(1.0, result.storage_tb / (result.raw * float(hw.storage_tb_per_compute)))
		if result.ram_factor < 0.999:
			result.problems.append("RAM limits GPU memory")
		if result.network_factor < 0.999:
			result.problems.append("Network limits scaling")
		if result.storage_factor < 0.999:
			result.problems.append("Storage limits data")
	result.condition_factor = 0.35 + 0.65 * clamp(float(server.condition) / 100.0, 0.0, 1.0)
	var comp_rel = _average(reliabilities, 1.0)
	var rack = find_rack(c, server.rack) if int(server.rack) != LOCATION_UNPLACED else null
	result.reliability = float(def.reliability) * comp_rel
	if rack == null:
		result.problems.append("Not in a rack")
		return result
	var rack_def = hw.racks.get(rack.model)
	if rack_def == null:
		result.problems.append("Unknown rack model")
		return result
	result.reliability *= float(rack_def.reliability)
	result.site = str(rack.location)
	if int(rack.location) == LOCATION_UNPLACED:
		result.problems.append("Rack is not installed anywhere")
		return result
	var site = site_info(c, hw, rack.location)
	if site == null:
		result.problems.append("Unknown site")
		return result
	result.reliability *= float(site.reliability)
	result.site = str(site.label)
	result.hosted = true
	result.uptime = result.reliability
	result.effective = result.raw * min(result.ram_factor, min(result.network_factor, result.storage_factor)) \
		* result.condition_factor * result.reliability
	return result

# All capacity, cost and utilisation numbers for the current day.
static func summary(c, hw, demand):
	var wanted = max(0.0, float(demand))
	var s = {"baseline": float(hw.baseline_compute), "server_capacity": 0.0, "owned_capacity": 0.0,
		"contract_capacity": 0.0, "payg_limit": 0.0, "total_capacity": 0.0, "demand": wanted,
		"served": 0.0, "payg_used_units": 0.0, "payg_cost": 0, "contract_daily_cost": 0,
		"utilization": 0.0, "coverage": 1.0, "memory_gb": 0.0, "vram_gb": 0.0, "storage_tb": 0.0,
		"network_gbps": 0.0, "power_w": 0.0, "server_power_w": 0.0, "rack_power_w": 0.0,
		"servers_hosted": 0, "servers_total": c.servers.size(), "rack_count": c.racks.size(),
		"racks_placed": 0, "dc_count": c.data_centers.size(), "reliability": 0.0, "breakdown": []}
	var hosted_reliability = 0.0
	for server in c.servers:
		var m = server_metrics(c, hw, server)
		s.memory_gb += m.ram_gb
		s.vram_gb += m.vram_gb
		s.storage_tb += m.storage_tb
		s.network_gbps += m.network_gbps
		if m.hosted:
			s.servers_hosted += 1
			s.server_capacity += m.effective
			s.server_power_w += m.power
			hosted_reliability += m.reliability
		var entry = {"server": server, "metrics": m}
		s.breakdown.append(entry)
	s.server_capacity *= Facility.capacity_factor(c, s.server_power_w / 1000.0)
	s.owned_capacity = s.baseline + s.server_capacity + Facility.edge_units(c)
	if not c.board.empty() and c.board.partner_until > c.day:
		s.owned_capacity += c.board.partner_units # lent by a cloud partner
	s.rack_power_w = 0.0
	for rack in c.racks:
		if int(rack.location) != LOCATION_UNPLACED:
			s.racks_placed += 1
			var rdef = hw.racks.get(rack.model)
			if rdef != null:
				s.rack_power_w += float(rdef.power)
	var contracts = hw.cloud.contracts
	for id in c.cloud_contracts:
		var def = contracts.get(id)
		if def != null:
			s.contract_capacity += float(def.units) * float(def.reliability)
			s.contract_daily_cost += contract_daily_cost(def)
	var payg = hw.cloud.payg
	s.payg_limit = float(c.cloud_payg_units) * float(payg.unit_compute) * float(payg.reliability)
	s.total_capacity = s.owned_capacity + s.contract_capacity + s.payg_limit
	s.served = min(wanted, s.total_capacity)
	var payg_effective_used = clamp(s.served - s.owned_capacity - s.contract_capacity, 0.0, s.payg_limit)
	if float(payg.reliability) > 0.0:
		s.payg_used_units = payg_effective_used / float(payg.reliability)
	s.payg_cost = int(round(s.payg_used_units * float(payg.price_per_unit_day)))
	if s.total_capacity > 0.0:
		s.utilization = min(1.0, wanted / s.total_capacity)
	if wanted > 0.0:
		s.coverage = min(1.0, s.total_capacity / wanted)
	if s.servers_hosted > 0:
		s.reliability = hosted_reliability / s.servers_hosted
	return s

static func total_capacity(c, hw):
	return float(summary(c, hw, 0.0).total_capacity)

# Integration point for the research system (Claude). Pure function: callers pass
# their own demand in compute units. Returns the multiplier for research speed.
static func research_compute_factor(c, hw, demand):
	var wanted = max(0.0, float(demand))
	if wanted <= 0.0:
		return 1.0
	var capacity = total_capacity(c, hw)
	if capacity <= 0.0:
		return 0.5
	if capacity < wanted:
		return 0.5 + 0.5 * capacity / wanted
	var surplus = (capacity - wanted) / wanted
	return 1.0 + float(hw.surplus_factor) * min(1.0, surplus)

# ---------------------------------------------------------------- running costs

# Detailed daily operating costs. Amounts are floats here and rounded by daily_costs().
static func operating_costs(c, hw, demand):
	var site_power_w = {}
	# Electricity and cooling for each site that has placed racks.
	for rack in c.racks:
		var loc = int(rack.location)
		if loc == LOCATION_UNPLACED:
			continue
		if not site_power_w.has(loc):
			site_power_w[loc] = 0.0
		site_power_w[loc] += float(hw.racks[rack.model].power)
	for server in c.servers:
		if int(server.rack) == LOCATION_UNPLACED:
			continue
		var rack2 = find_rack(c, server.rack)
		if rack2 == null or int(rack2.location) == LOCATION_UNPLACED:
			continue
		site_power_w[int(rack2.location)] = float(site_power_w.get(int(rack2.location), 0.0)) + server_power(hw, server)
	var electricity = 0.0
	var cooling = 0.0
	for loc in site_power_w:
		var site = site_info(c, hw, loc)
		if site == null:
			continue
		var kwh = float(site_power_w[loc]) * 24.0 / 1000.0
		var rate = float(site.electricity_rate) * Facility.electricity_factor(c)
		electricity += kwh * rate
		cooling += kwh * rate * (float(site.pue) - 1.0) * Facility.cooling_factor(c) * Facility.region_of(c, loc).cooling
	var server_upkeep = 0.0
	for server in c.servers:
		var def = server_def(hw, server)
		if def == null:
			continue
		server_upkeep += float(def.upkeep)
		for category in CATEGORIES:
			for comp_id in server.components[category]:
				var comp = hw.components.get(comp_id)
				if comp != null:
					server_upkeep += float(comp.upkeep)
	var rack_upkeep = 0.0
	for rack in c.racks:
		var rdef = hw.racks.get(rack.model)
		if rdef != null:
			rack_upkeep += float(rdef.upkeep)
	var dc_upkeep = 0.0
	for dc in c.data_centers:
		var ddef = hw.data_centers.get(dc.model)
		if ddef != null and int(dc.level) < ddef.levels.size():
			dc_upkeep += float(ddef.levels[int(dc.level)].upkeep) * Facility.region_of(c, dc.id).upkeep
	var cloud_contracts = 0.0
	for id in c.cloud_contracts:
		var cdef = hw.cloud.contracts.get(id)
		if cdef != null:
			cloud_contracts += float(contract_daily_cost(cdef))
	var payg = hw.cloud.payg
	var metered = summary(c, hw, demand).payg_cost
	return {"electricity": electricity, "cooling": cooling, "server_upkeep": server_upkeep,
		"rack_upkeep": rack_upkeep, "dc_upkeep": dc_upkeep, "cloud_contracts": cloud_contracts,
		"cloud_payg": float(metered),
		"maintenance": server_upkeep + rack_upkeep + dc_upkeep + Facility.upkeep(c),
		"utilities": electricity + cooling,
		"cloud": cloud_contracts + float(metered),
		"total": electricity + cooling + server_upkeep + rack_upkeep + dc_upkeep + cloud_contracts + float(metered) + Facility.upkeep(c),
		"site_power_w": site_power_w}

# The three daily cost lines added to Simulation.daily_costs().
static func daily_costs(c, hw, demand):
	var costs = operating_costs(c, hw, demand)
	return {"maintenance": int(round(costs.maintenance)),
		"utilities": int(round(costs.utilities)),
		"cloud": int(round(costs.cloud))}

# Once-a-day wear on powered servers. Costs are charged by daily_costs().
static func advance_day(c, hw, demand):
	var s = summary(c, hw, demand)
	var load_factor = clamp(s.utilization, 0.0, 1.0)
	for entry in s.breakdown:
		var server = entry.server
		var m = entry.metrics
		if not m.hosted:
			continue
		var wear = float(hw.wear_per_day) * (0.5 + 0.5 * load_factor) * Facility.wear_factor(c)
		server.condition = max(0.0, float(server.condition) - wear)

# ---------------------------------------------------------------- save data

static func save_data(c):
	return {"components": c.components, "servers": c.servers, "racks": c.racks,
		"data_centers": c.data_centers, "cloud_payg_units": c.cloud_payg_units,
		"cloud_contracts": c.cloud_contracts, "next_infra_id": c.next_infra_id}

static func _is_count(value):
	return typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 0 and value <= MAX_COUNT and value == floor(value)

static func _is_condition(value):
	return typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 0 and value <= 100

static func _topology_site(hw, data_centers, location):
	if int(location) == LOCATION_LOCAL:
		var local = hw.local_office
		return {"label": local.label, "racks": int(local.rack_limit),
			"power_w": float(local.power_limit_w), "cooling_w": float(local.power_limit_w)}
	for dc in data_centers:
		if int(dc.id) != int(location):
			continue
		var definition = hw.data_centers.get(dc.model)
		if definition == null or int(dc.level) < 0 or int(dc.level) >= definition.levels.size():
			return null
		var level = definition.levels[int(dc.level)]
		return {"label": definition.label, "racks": int(level.racks),
			"power_w": float(level.power_w), "cooling_w": float(level.cooling_w)}
	return null

# Validate the reconstructed physical layout before accepting a save.
# Checks each rack and every hosted site, including rack overhead power.
static func _validate_topology(hw, data_centers, racks, servers):
	var site_totals = {}
	for rack in racks:
		var rack_def = hw.racks.get(rack.model)
		if rack_def == null:
			return "unknown rack model in topology"
		var used_units = 0
		var rack_watts = float(rack_def.power)
		for server in servers:
			if int(server.rack) != int(rack.id):
				continue
			var server_model = hw.servers.get(server.model)
			if server_model == null:
				return "unknown server model in topology"
			used_units += int(server_model.capacity)
			rack_watts += server_power(hw, server)
		if used_units > int(rack_def.capacity):
			return "rack exceeds its rack-unit capacity"
		if rack_watts > float(rack_def.power_capacity) + EPSILON:
			return "rack exceeds its power-strip capacity"
		var location = int(rack.location)
		if location == LOCATION_UNPLACED:
			continue
		var site = _topology_site(hw, data_centers, location)
		if site == null:
			return "rack references an unavailable site"
		var key = str(location)
		if not site_totals.has(key):
			site_totals[key] = {"racks": 0, "power_w": 0.0}
		site_totals[key].racks += 1
		site_totals[key].power_w += rack_watts
	for key in site_totals:
		var location = int(key)
		var site = _topology_site(hw, data_centers, location)
		var totals = site_totals[key]
		if totals.racks > int(site.racks):
			return "%s exceeds its rack limit" % site.label
		if totals.power_w > float(site.power_w) + EPSILON:
			return "%s exceeds its power limit" % site.label
		if totals.power_w > float(site.cooling_w) + EPSILON:
			return "%s exceeds its cooling limit" % site.label
	return ""

# Validates a saved hardware block and applies it to c. Returns "" or the reason it was rejected.
static func load_data(c, data, hw):
	if typeof(data) != TYPE_DICTIONARY:
		return "hardware block is not an object"
	var components = {}
	var raw_components = data.get("components")
	if typeof(raw_components) != TYPE_DICTIONARY:
		return "components is not an object"
	for comp_id in raw_components:
		var comp_def = hw.components.get(comp_id)
		if typeof(comp_id) != TYPE_STRING or comp_def == null or not _is_count(raw_components[comp_id]) or int(raw_components[comp_id]) < 1:
			return "invalid spare component"
		components[comp_id] = int(raw_components[comp_id])
	var data_centers = []
	var dc_ids = {}
	var raw_dcs = data.get("data_centers")
	if typeof(raw_dcs) != TYPE_ARRAY:
		return "data_centers is not an array"
	for item in raw_dcs:
		if typeof(item) != TYPE_DICTIONARY or not _is_count(item.get("id")) or int(item.id) < 1 or dc_ids.has(int(item.id)):
			return "invalid data center id"
		var model = hw.data_centers.get(item.get("model"))
		if model == null or not _is_count(item.get("level")) or int(item.level) >= model.levels.size():
			return "invalid data center"
		dc_ids[int(item.id)] = true
		data_centers.append({"id": int(item.id), "model": str(item.model), "level": int(item.level)})
	var racks = []
	var rack_ids = {}
	var raw_racks = data.get("racks")
	if typeof(raw_racks) != TYPE_ARRAY:
		return "racks is not an array"
	for item in raw_racks:
		if typeof(item) != TYPE_DICTIONARY or not _is_count(item.get("id")) or int(item.id) < 1 or rack_ids.has(int(item.id)):
			return "invalid rack id"
		var rack_def = hw.racks.get(item.get("model"))
		var raw_location = item.get("location")
		var location_ok = typeof(raw_location) in [TYPE_INT, TYPE_REAL] and raw_location == floor(raw_location) \
			and raw_location >= LOCATION_LOCAL and raw_location <= MAX_COUNT
		if rack_def == null or not location_ok:
			return "invalid rack"
		var loc = int(raw_location)
		if not (loc == LOCATION_UNPLACED or loc == LOCATION_LOCAL or dc_ids.has(loc)):
			return "invalid rack location"
		rack_ids[int(item.id)] = true
		racks.append({"id": int(item.id), "model": str(item.model), "location": loc})
	var servers = []
	var server_ids = {}
	var raw_servers = data.get("servers")
	if typeof(raw_servers) != TYPE_ARRAY:
		return "servers is not an array"
	for item in raw_servers:
		if typeof(item) != TYPE_DICTIONARY or not _is_count(item.get("id")) or int(item.id) < 1 or server_ids.has(int(item.id)):
			return "invalid server id"
		var model = hw.servers.get(item.get("model"))
		if model == null or not _is_condition(item.get("condition")) or not _is_count(item.get("installed_day")):
			return "invalid server"
		var rack = int(item.get("rack")) if _is_count(item.get("rack")) else -999
		if not (rack == LOCATION_UNPLACED or rack_ids.has(rack)):
			return "invalid server rack"
		if typeof(item.get("components")) != TYPE_DICTIONARY:
			return "invalid server components"
		var comps = empty_components()
		for category in CATEGORIES:
			var list = item.components.get(category)
			if typeof(list) != TYPE_ARRAY or list.size() > int(model.slots[category]):
				return "invalid %s slot list" % category
			for comp_id in list:
				var cdef = hw.components.get(comp_id)
				if typeof(comp_id) != TYPE_STRING or cdef == null or cdef.category != category:
					return "invalid component in server"
				comps[category].append(comp_id)
		server_ids[int(item.id)] = true
		servers.append({"id": int(item.id), "model": str(item.model), "rack": rack,
			"components": comps, "installed_day": int(item.installed_day),
			"condition": clamp(float(item.condition), 0.0, 100.0)})
	if not _is_count(data.get("cloud_payg_units")) or int(data.cloud_payg_units) > int(hw.cloud.payg.max_units):
		return "invalid cloud pay-as-you-go units"
	var cloud_contracts = []
	var raw_contracts = data.get("cloud_contracts")
	if typeof(raw_contracts) != TYPE_ARRAY or raw_contracts.size() > int(hw.cloud.max_contracts):
		return "invalid cloud contracts"
	for contract_id in raw_contracts:
		if typeof(contract_id) != TYPE_STRING or hw.cloud.contracts.get(contract_id) == null or contract_id in cloud_contracts:
			return "invalid cloud contract"
		cloud_contracts.append(contract_id)
	var next_id = data.get("next_infra_id")
	if not _is_count(next_id) or int(next_id) < 1:
		return "invalid next_infra_id"
	# Every stored id must stay below the next id, so new purchases never collide.
	for old_id in dc_ids:
		if old_id >= int(next_id):
			return "next_infra_id is too small"
	for old_id in rack_ids:
		if old_id >= int(next_id):
			return "next_infra_id is too small"
	for old_id in server_ids:
		if old_id >= int(next_id):
			return "next_infra_id is too small"
	var topology_error = _validate_topology(hw, data_centers, racks, servers)
	if topology_error != "":
		return topology_error
	c.components = components
	c.data_centers = data_centers
	c.racks = racks
	c.servers = servers
	c.cloud_payg_units = int(data.cloud_payg_units)
	c.cloud_contracts = cloud_contracts
	c.next_infra_id = int(next_id)
	return ""
