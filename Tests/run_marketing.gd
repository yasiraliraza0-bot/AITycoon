extends SceneTree
# Run: godot --no-window -s Tests/run_marketing.gd
# Deterministic checks for Phase 5 marketing, PR and save migration.

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")

var checks = 0
var failures = 0

func check(condition, label):
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: " + label)

func _init():
	var sim = Simulation.new()
	var company = sim.new_company("Test AI", "Founder", "normal")
	var initial_cash = company.finance.cash

	# Campaigns validate inputs and charge the real company ledger once.
	var invalid = Marketing.create_campaign(company, "", "online_ads", 5000, 10)
	check(not invalid.empty(), "empty campaign name rejected")
	invalid = Marketing.create_campaign(company, "Bad budget", "online_ads", -1, 10)
	check(not invalid.empty(), "negative budget rejected")
	var result = Marketing.create_campaign(company, "Launch", "online_ads", 5000, 3)
	check(result.begins_with("Campaign funded"), "valid campaign created")
	check(company.finance.cash == initial_cash - 5000, "campaign budget charged")
	check(company.finance.total.operations == 5000, "campaign cost recorded as operations")
	check(Marketing.active_count(company) == 1, "active campaign counted")

	# Cancellation before start returns the full unused amount and reverses
	# the expense rather than inventing revenue.
	var cancel_result = Marketing.cancel_campaign(company, "mkt_1")
	check(cancel_result.find("Refund: $5000") >= 0, "full unused budget refunded")
	check(company.finance.cash == initial_cash, "cash restored after full refund")
	check(company.finance.total.operations == 0, "refund reverses operations ledger")
	check(company.finance.total.revenue == 0, "refund is not misreported as revenue")

	# A prior-month refund must not reduce unrelated expenses in the current month.
	var cross_month = sim.new_company("Cross Month", "Founder", "normal")
	cross_month.day = 30 # 31 January 2014
	check(Marketing.create_campaign(cross_month, "January campaign", "online_ads", 5000, 3).begins_with("Campaign funded"), "cross-month campaign created")
	cross_month.day = 31 # 1 February 2014
	cross_month.finance.month.operations = 275 # unrelated February operations
	var lifetime_before_refund = int(cross_month.finance.total.operations)
	check(Marketing.cancel_campaign(cross_month, "mkt_1").begins_with("Campaign cancelled"), "cross-month campaign cancellation succeeds")
	check(cross_month.finance.month.operations == 275, "prior-month refund leaves current-month operations unchanged")
	check(cross_month.finance.total.operations < lifetime_before_refund, "prior-month refund reverses lifetime operations")

	# A running campaign accrues reach/customers and completes on its end day.
	result = Marketing.create_campaign(company, "Social push", "social_media", 5000, 3)
	check(result.begins_with("Campaign funded"), "second campaign created")
	for i in range(3):
		sim.advance_day(company)
	var campaign = company.marketing.campaigns[1]
	check(campaign.status == "completed", "campaign completes after duration")
	check(campaign.reach > 0, "campaign accumulates reach")
	check(campaign.customers > 0, "campaign acquires customers")
	check(company.marketing.reputation.public_perception != 50.0, "campaign outcome changes reputation")

	# Campaign history is bounded without discarding active work.
	var history_company = sim.new_company("Campaign Archive", "Founder", "normal")
	for i in range(Marketing.MAX_HISTORY + 10):
		history_company.marketing.campaigns.append({"id": "old_%d" % i, "status": "completed"})
	Marketing._trim_history(history_company)
	check(history_company.marketing.campaigns.size() <= Marketing.MAX_HISTORY + Marketing.MAX_ACTIVE,
			"campaign history stays within its configured bound")

	# PR decisions are one-shot and cannot be applied twice.
	Marketing.add_pr_event(company, "Press request", "Respond to press.", [
		{"label": "Issue statement", "cost": 100, "reputation": {"public_perception": 1.0}}
	])
	var pr = company.marketing.pr_events[0]
	var before = company.marketing.reputation.public_perception
	check(Marketing.resolve_pr(company, pr.id, 0).begins_with("PR response"), "first PR decision succeeds")
	check(not Marketing.resolve_pr(company, pr.id, 0).begins_with("PR response"), "duplicate PR decision rejected")
	check(company.marketing.reputation.public_perception == before + 1.0, "PR reputation applied once")

	# PR save validation rejects nested fields that the UI reads directly.
	var valid_pr_state = Marketing.defaults()
	valid_pr_state.pr_events.append({"id": "pr_test", "day": 0, "title": "Press request",
		"body": "A press inquiry.", "options": [{"label": "Reply", "cost": 100,
		"reputation": {"public_perception": 1.0}}], "resolved": false, "resolution": ""})
	check(Marketing.validate_state(valid_pr_state) == "", "valid nested PR state accepted")
	var bad_pr_state = valid_pr_state.duplicate(true)
	bad_pr_state.pr_events[0].erase("body")
	check(Marketing.validate_state(bad_pr_state) != "", "PR event missing body rejected")
	bad_pr_state = valid_pr_state.duplicate(true)
	bad_pr_state.pr_events[0].options[0].label = 42
	check(Marketing.validate_state(bad_pr_state) != "", "PR option with non-string label rejected")
	bad_pr_state = valid_pr_state.duplicate(true)
	bad_pr_state.pr_events[0].options[0].reputation = {"unknown_metric": 5}
	check(Marketing.validate_state(bad_pr_state) != "", "PR option with unknown reputation key rejected")
	bad_pr_state = valid_pr_state.duplicate(true)
	bad_pr_state.pr_events[0].options[0].cost = -1
	check(Marketing.validate_state(bad_pr_state) != "", "PR option with negative cost rejected")

	# Save/load preserves campaigns, PR decisions and reputation.
	var saves = SaveManager.new()
	saves.path = "user://test_marketing_save.json"
	check(saves.save(company), "save with marketing state succeeds")
	var loaded = saves.load_company()
	check(loaded != null, "saved company reloads")
	if loaded != null:
		check(loaded.marketing.campaigns.size() == 2, "campaign history restored")
		check(loaded.marketing.pr_events.size() == 1, "PR history restored")
		check(loaded.marketing.pr_events[0].resolved, "PR resolution restored")
		check(abs(loaded.marketing.reputation.public_perception - company.marketing.reputation.public_perception) < 0.001, "reputation restored")
	var dir = Directory.new()
	for suffix in ["", ".bak", ".tmp"]:
		dir.remove(saves.path + suffix)

	# Old Phase 1/2 saves without marketing data normalize to safe defaults.
	var legacy = Marketing.normalize({})
	check(legacy.campaigns.empty() and legacy.pr_events.empty(), "legacy marketing state defaults safely")
	check(legacy.reputation.customer_trust == 50.0, "legacy reputation defaults safely")

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
