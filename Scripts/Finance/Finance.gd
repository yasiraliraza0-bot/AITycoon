extends Reference
# Cash in whole dollars. Cash can never go below zero.

const CATEGORIES = ["revenue", "salaries", "rent", "operations", "research",
	"maintenance", "hiring", "equipment", "compute", "development", "infrastructure", "cloud", "utilities", "product_ops", "asset_sales", "investment", "buyback"]
# Asset resale is an income category, not operating revenue. Older saves default it to zero.
const INFRASTRUCTURE_CATEGORIES = ["infrastructure", "cloud", "utilities"]
const LABELS = {
	"salaries": "Salaries", "rent": "Rent", "operations": "Operations", "research": "Research",
	"maintenance": "Maintenance", "hiring": "Hiring", "equipment": "Equipment",
	"development": "Product development", "product_ops": "Product running costs",
	"compute": "Legacy research cloud", "infrastructure": "Hardware and construction", "cloud": "Cloud services",
	"utilities": "Electricity and cooling", "asset_sales": "Asset resale", "revenue": "Revenue",
	"investment": "Funding and grants", "buyback": "Share buybacks"
}

var cash = 0
var month = {}
var total = {}

func _init():
	for c in CATEGORIES:
		month[c] = 0
		total[c] = 0

func earn(amount, category = "revenue"):
	if not (typeof(amount) in [TYPE_INT, TYPE_REAL]) or amount < 0 or not category in ["revenue", "asset_sales", "investment"]:
		push_error("Finance.earn: invalid %s amount %d" % [category, amount])
		return
	cash += amount
	_record(category, amount)

func spend(category, amount):
	if amount < 0 or category in ["revenue", "asset_sales", "investment"] or not category in CATEGORIES:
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

static func label(category):
	return str(LABELS.get(category, str(category).capitalize()))

static func expenses_of(ledger):
	var sum = 0
	for c in CATEGORIES:
		if not c in ["revenue", "asset_sales", "investment"]:
			sum += ledger[c]
	return sum

# Reverse a previously recorded expense without misreporting it as revenue.
func refund(category, amount, reduce_current_month = true):
	if amount < 0 or category == "revenue" or not category in CATEGORIES:
		push_error("Finance.refund: invalid %s %d" % [category, amount])
		return false
	if amount > total[category]:
		return false
	cash += amount
	total[category] -= amount
	# A refund for a prior-month purchase must not reduce unrelated spending
	# in the current month. Callers identify whether the original charge belongs
	# to this ledger period; lifetime totals are reversed in either case.
	if reduce_current_month:
		month[category] = max(0, int(month[category]) - int(amount))
	return true
