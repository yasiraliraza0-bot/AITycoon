extends Reference
# Data center engineering: cooling, power, chips, network, sites, supply and shortages.
# Everything is neutral until bought. Troubles only reach clusters that are already large.

const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

# key: label, what it does, price of each level, upkeep a day of each level, first year.
const UPGRADES = {
	"cooling": {"label": "Liquid cooling", "note": "Level 1 liquid, level 2 immersion. Less cooling power and wear, no summer throttling.",
		"costs": [60000, 250000], "upkeep": [20, 60], "year": 2016},
	"layout": {"label": "Airflow and cabling layout", "note": "Cooling 10% cheaper, less wear.", "costs": [15000], "upkeep": [0], "year": 2014},
	"closed_loop": {"label": "Closed-loop water system", "note": "Ends water fines.", "costs": [120000], "upkeep": [30], "year": 2016},
	"backup": {"label": "Backup generators", "note": "Power cuts no longer stop your servers.", "costs": [50000], "upkeep": [40], "year": 2014},
	"interconnect": {"label": "High-speed interconnect", "note": "Your own servers work together better: +10% then +20% capacity.",
		"costs": [100000, 400000], "upkeep": [20, 60], "year": 2016},
	"chips": {"label": "Custom AI chips", "note": "Design your own chips: +20% then +40% server capacity and less electricity. Takes half a year to arrive.",
		"costs": [1500000, 6000000], "upkeep": [200, 500], "year": 2018},
	"quantum": {"label": "Quantum co-processor", "note": "Experimental. Research works 25% faster.", "costs": [20000000], "upkeep": [2000], "year": 2030}}
const PLANTS = {"solar": {"label": "Solar farm", "cost": 200000, "saving": 0.2, "year": 2014},
	"wind": {"label": "Wind farm", "cost": 450000, "saving": 0.3, "year": 2014},
	"reactor": {"label": "Nuclear micro-reactor", "cost": 8000000, "saving": 0.9, "year": 2028}}
const REGIONS = {"city": {"label": "City business park", "cooling": 1.0, "upkeep": 1.0},
	"north": {"label": "Cold north", "cooling": 0.6, "upkeep": 1.1},
	"haven": {"label": "Tax haven", "cooling": 1.1, "upkeep": 0.8}}
const SUPPLY_FEE = 100000
const SUPPLY_DISCOUNT = 0.85
const POWER_FEE = 40000
const POWER_DISCOUNT = 0.85
const CONTRACT_DAYS = 365
const CHIP_DAYS = 180
const EDGE_COST = 40000
const EDGE_UPKEEP = 100
const EDGE_UNITS = 4
const MAX_EDGE = 12
const SHORTAGE_DAYS = 120
const BROWNOUT_DAYS = 5
const HOT_KW = 20.0
const WATER_KW = 50.0
const LOG_LIMIT = 20

static func empty_state():
	return {"cooling": 0, "layout": 0, "closed_loop": 0, "backup": 0, "interconnect": 0, "chips": 0,
		"quantum": 0, "chips_due": 0, "plants": [], "edge": 0, "region": "city", "sites": {},
		"supply_until": 0, "contract_until": 0, "shortage_until": 0, "brownout_until": 0, "log": []}

static func state(c):
	if not c.facility.has("cooling"):
		c.facility = empty_state()
	return c.facility

# Read without creating state, so pure capacity checks stay side-effect free.
static func value(c, key, fallback = 0):
	return c.facility.get(key, fallback)

static func year(c):
	return Calendar.date_of(c.day).year

static func month(c):
	return Calendar.date_of(c.day).month

static func _note(c, text):
	var s = state(c)
	s.log.append({"day": c.day, "text": text})
	while s.log.size() > LOG_LIMIT:
		s.log.pop_front()

# Chips that are still being made do not count yet.
static func chip_level(c):
	var level = value(c, "chips")
	return level - 1 if value(c, "chips_due") > c.day else level

# --- effects ------------------------------------------------------------------

static func capacity_factor(c, hosted_kw):
	var factor = [1.0, 1.1, 1.2][value(c, "interconnect")] * [1.0, 1.2, 1.4][chip_level(c)]
	if hosted_kw > HOT_KW and value(c, "cooling") == 0 and month(c) in [6, 7, 8]:
		factor *= 0.92 # summer heat throttles air-cooled halls
	if value(c, "brownout_until") > c.day and value(c, "backup") == 0:
		factor *= 0.5
	return factor

static func edge_units(c):
	return value(c, "edge") * EDGE_UNITS

static func satisfaction_bonus(c):
	return min(3.0, value(c, "edge") * 1.0)

static func electricity_factor(c):
	var saving = 0.0
	for plant in value(c, "plants", []):
		saving += PLANTS[plant].saving
	var factor = 1.0 - min(0.95, saving)
	factor *= [1.0, 0.9, 0.8][chip_level(c)]
	if value(c, "contract_until") > c.day:
		factor *= POWER_DISCOUNT
	return factor

static func cooling_factor(c):
	return [1.0, 0.6, 0.3][value(c, "cooling")] * (0.9 if value(c, "layout") > 0 else 1.0)

static func wear_factor(c):
	return [1.0, 0.8, 0.6][value(c, "cooling")] * (0.85 if value(c, "layout") > 0 else 1.0)

static func region_of(c, site_id):
	return REGIONS[value(c, "sites", {}).get(str(site_id), "city")]

static func research_factor(c):
	return 1.25 if value(c, "quantum") > 0 else 1.0

static func upkeep(c):
	var total = 0
	for key in UPGRADES:
		var level = value(c, key)
		if level > 0:
			total += UPGRADES[key].upkeep[level - 1]
	return total + value(c, "edge") * EDGE_UPKEEP

# What hardware costs today: shortages raise it, a supply deal lowers it.
static func price(c, base, is_gpu = false):
	if value(c, "supply_until") > c.day:
		return int(round(base * SUPPLY_DISCOUNT))
	if value(c, "shortage_until") > c.day:
		return int(round(base * (3.0 if is_gpu else 1.5)))
	return int(base)

# --- events ---------------------------------------------------------------------

static func monthly(c, summary):
	var s = state(c)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|facility" % [c.name, c.founder, c.day])
	var now = year(c)
	if now >= 2017 and s.shortage_until <= c.day and rng.randf() < (0.12 if now in [2021, 2023] else 0.03):
		s.shortage_until = c.day + SHORTAGE_DAYS
		_note(c, "Chip shortage: graphics cards cost three times as much for four months." if s.supply_until <= c.day
				else "Chip shortage, but your supply deal protects you.")
	var kw = summary.server_power_w / 1000.0
	if summary.servers_hosted >= 4 and rng.randf() < 0.03:
		s.brownout_until = c.day + BROWNOUT_DAYS
		_note(c, "Power cut: your backup generators carried you." if s.backup > 0 else "Power cut: half your server capacity is down for %d days." % BROWNOUT_DAYS)
	if kw > WATER_KW and s.closed_loop == 0:
		var fine = int(min(c.finance.cash, (kw - WATER_KW) * 100))
		if fine > 0 and c.finance.spend("utilities", fine):
			_note(c, "Water use fine: $%d." % fine)

# --- commands: "" on success or a message for the player ---------------------

static func upgrade(c, _sim, key):
	var s = state(c)
	if not UPGRADES.has(key):
		return "Unknown upgrade."
	var info = UPGRADES[key]
	var level = s[key]
	if level >= info.costs.size():
		return "Already at the highest level."
	if year(c) < info.year:
		return "Available from %d." % info.year
	if key == "chips" and s.chips_due > c.day:
		return "Your chips are still being made."
	if not c.finance.spend("equipment", info.costs[level]):
		return "Not enough cash."
	s[key] = level + 1
	if key == "chips":
		s.chips_due = c.day + CHIP_DAYS
	_note(c, "Bought: %s." % info.label)
	return ""

static func build_plant(c, _sim, kind):
	var s = state(c)
	if not PLANTS.has(kind) or kind in s.plants:
		return "You already have that."
	if year(c) < PLANTS[kind].year:
		return "Available from %d." % PLANTS[kind].year
	if not c.finance.spend("equipment", PLANTS[kind].cost):
		return "Not enough cash."
	s.plants.append(kind)
	_note(c, "Built: %s." % PLANTS[kind].label)
	return ""

static func add_edge(c, _sim):
	var s = state(c)
	if s.edge >= MAX_EDGE:
		return "You cover the world already."
	if not c.finance.spend("equipment", EDGE_COST):
		return "Not enough cash."
	s.edge += 1
	return ""

static func remove_edge(c, _sim):
	var s = state(c)
	if s.edge <= 0:
		return "There are no edge nodes."
	s.edge -= 1
	return ""

static func set_region(c, _sim, region):
	if not REGIONS.has(region):
		return "Unknown region."
	state(c).region = region
	return ""

static func sign_supply(c, _sim):
	var s = state(c)
	if s.supply_until > c.day:
		return "Your supply deal is still running."
	if s.shortage_until > c.day:
		return "Chip makers sign nothing new during a shortage."
	if not c.finance.spend("infrastructure", SUPPLY_FEE):
		return "Not enough cash."
	s.supply_until = c.day + CONTRACT_DAYS
	_note(c, "Signed a supply deal with a chip maker.")
	return ""

static func sign_power(c, _sim):
	var s = state(c)
	if s.contract_until > c.day:
		return "Your power contract is still running."
	if not c.finance.spend("utilities", POWER_FEE):
		return "Not enough cash."
	s.contract_until = c.day + CONTRACT_DAYS
	_note(c, "Signed a fixed-price power contract.")
	return ""

# Called when a data center is built, so it keeps the chosen location.
static func place_site(c, site_id):
	state(c).sites[str(site_id)] = state(c).region
