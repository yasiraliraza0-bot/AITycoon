extends Reference
# All state for the player's company. No UI dependencies.

const Finance = preload("res://Scripts/Finance/Finance.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const HISTORY_LIMIT = 90

var name = ""
var founder = ""
var difficulty = "normal"
var day = 0
var reputation = 0
var employees = []
var finance = Finance.new()
var research_points = 0.0 # two points are one founder-only day
var research_active = false # legacy starter-research fields retained for save migration
# Phase 3: persistent technology research state.
var completed = []
var projects = {} # technology id -> progress, paid, active, boost, rolled, team
var breakthroughs = []
var research_log = []
var cloud = 0
var discounts = {} # tech id -> cost reduction from research opportunities # legacy research-cloud units; mirrors cloud_payg_units after migration
var consulting = false
var insolvent = false
var cash_history = []
# Phase 2
var rooms = []
var upgrades = []
var condition = 100.0
var candidates = []
var former = []
var next_id = 1
var batch = 0
var loaded_version = 4
var tier = 1
# Phase 6 hardware and infrastructure (see Docs/INFRASTRUCTURE.md)
var components = {} # spare components: component id -> count
var servers = [] # owned servers: {id, model, rack, components, installed_day, condition}
var racks = [] # owned racks: {id, model, location}
var data_centers = [] # owned data centers: {id, model, level}
var cloud_payg_units = 0
var cloud_contracts = [] # active contract ids
var next_infra_id = 1
var extra_compute_demand = 0.0 # public hook for future products/markets (compute units a day)

# Phase 5: persistent marketing, reputation and public-relations state.
var marketing = Marketing.defaults()
# Production pipeline (see Scripts/Production/Pipeline.gd)
var pipeline = {"nodes": [], "links": [], "next_id": 1, "power": 0.0, "skills": {}}
# Phase 4
var products = []
var rivals = {} # competing companies, offers and news (see Rivals.gd)
var board = {} # charter, shares, investors and board goals (see Board.gd)
var law = {} # legal cases, protections and policy (see Law.gd)
var business = {} # ventures and idle server rental (see Business.gd)
var facility = {} # data center upgrades, contracts and events (see Facility.gd)
