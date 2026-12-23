extends Reference
# Cash in whole dollars. Cash can never go below zero.

const CATEGORIES = ["revenue", "salaries", "rent", "operations", "research",
	"maintenance", "hiring", "equipment", "development"]

var cash = 0
var month = {}
var total = {}

func _init():
	for c in CATEGORIES:
		month[c] = 0
		total[c] = 0

func earn(amount):
	if amount < 0:
		push_error("Finance.earn: negative amount %d" % amount)
		return
	cash += amount
	_record("revenue", amount)

func spend(category, amount):
	if amount < 0 or category == "revenue" or not category in CATEGORIES:
		push_error("Finance.spend: invalid %s %d" % [category, amount])
		return false
	if amount > cash:
		return false
	cash -= amount
	_record(category, amount)
	return true

func start_month():
	for c in CATEGORIES:
		month[c] = 0

func _record(category, amount):
	month[category] += amount
	total[category] += amount

static func expenses_of(ledger):
	var sum = 0
	for c in CATEGORIES:
		if c != "revenue":
			sum += ledger[c]
	return sum

# Reverse a previously recorded expense without misreporting it as revenue.
func refund(category, amount):
	if amount < 0 or category == "revenue" or not category in CATEGORIES:
		push_error("Finance.refund: invalid %s %d" % [category, amount])
		return false
	if amount > total[category]:
		return false
	cash += amount
	total[category] -= amount
	month[category] = max(0, int(month[category]) - int(amount))
	return true
