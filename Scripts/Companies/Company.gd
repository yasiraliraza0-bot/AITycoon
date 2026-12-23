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
var research_points = 0 # two points are one full-speed day
var research_active = false
var consulting = false
var insolvent = false
var cash_history = []
