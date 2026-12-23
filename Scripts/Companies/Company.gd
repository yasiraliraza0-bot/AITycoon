extends Reference
# All state for the player's company. No UI dependencies.

const Finance = preload("res://Scripts/Finance/Finance.gd")
const HISTORY_LIMIT = 90

var name = ""
var founder = ""
var difficulty = "normal"
var day = 0
var reputation = 0
var employees = []
var finance = Finance.new()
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
var loaded_version = 3
var tier = 1
# Phase 3
var completed = []
var projects = {} # tech id -> {progress, paid, active, boost, rolled, team}
var breakthroughs = []
var research_log = []
var cloud = 0
