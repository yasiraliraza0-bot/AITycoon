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
var research_active = false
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
var loaded_version = 2
var tier = 1

# Phase 5: persistent marketing, reputation and public-relations state.
var marketing = Marketing.defaults()
# Phase 4
var products = []
