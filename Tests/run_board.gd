extends SceneTree
# Investors and board. Run: godot --no-window -s Tests/run_board.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

var failures = 0
var checks = 0
var sim

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _company(title = "B"):
	var c = sim.new_company(title, "F", "normal")
	c.completed = ["nn_foundations"]
	return c

func _release(c, revenue = 0):
	Products.create(c, sim, "Model %d" % c.products.size(), "language")
	var p = c.products[c.products.size() - 1]
	p.status = "released"
	p.price = 20
	p.quality = 60.0
	p.launched_day = c.day
	p.revenue_last = revenue
	return p

func _month(c):
	c.day += 30
	Board.monthly(c, sim)

func _init():
	sim = Simulation.new()
	var c = _company()
	var s = Board.state(c)
	check(s.ownership == 100.0 and s.round == 0 and s.goal.empty(), "founder owns everything at the start")

	# First round.
	var amount = Board.offer_amount(c, sim, false)
	check(Board.offer_amount(c, sim, true) > amount and amount > 100000, "hype raises more")
	var cash = c.finance.cash
	check(Board.raise_round(c, sim, false) == "" and c.finance.cash == cash + amount and abs(s.ownership - 88.0) < 0.001, "seed round")
	check(c.finance.total.investment == amount and c.finance.total.revenue == 0, "funding is not revenue")
	check(c.finance.cash == 100000 + amount - c.finance.expenses_of(c.finance.total), "ledger reconciles")
	check(s.goal.kind == "release" and s.goal.target == 1, "board asks for a product")
	check(Board.buyback_price(c) * 12 / 5 > amount, "buying the shares back costs more than they raised")
	check(Board.blocked_reason(c, sim) == "Needs a released product.", "Series A needs a product")

	# Goals.
	var confidence = s.confidence
	_release(c, 4000)
	_month(c)
	check(s.confidence > confidence + 15 and s.goal.kind == "revenue" and s.goal.target == 5200, "goal met, new goal")
	check(Board.blocked_reason(c, sim) == "", "Series A opens")
	confidence = s.confidence
	s.goal.deadline = c.day + 30
	_month(c)
	check(s.confidence < confidence - 20, "missed goal hurts")
	check(Board.raise_round(c, sim, true) == "", "hype round")
	var mood = s.mood
	confidence = s.confidence
	s.goal.deadline = c.day + 30
	_month(c)
	check(s.confidence < confidence - 30 and s.mood < mood + 6, "missed hype hurts more")

	# Losing the company.
	s.ownership = 45.0
	s.confidence = 10.0
	s.goal = {}
	_month(c)
	check(s.warning_until > c.day and not s.ousted, "warning first")
	s.confidence = 60.0
	_month(c)
	check(s.warning_until == 0, "recovered confidence clears it")
	s.confidence = 5.0
	_month(c)
	s.confidence = 5.0
	c.finance.cash = 50000000
	var price = Board.buyback_price(c)
	cash = c.finance.cash
	check(Board.buy_back(c, sim) == "" and s.ownership == 50.0 and c.finance.cash == cash - price and s.warning_until == 0, "buying back control")
	s.ownership = 45.0
	for i in 5:
		s.confidence = 5.0
		_month(c)
	check(s.ousted and c.insolvent, "ousted after the warning")
	var day = c.day
	sim.advance_day(c)
	check(c.day == day, "the game is over")

	c = _company("Safe")
	s = Board.state(c)
	Board.raise_round(c, sim, false)
	s.confidence = 0.0
	for i in 6:
		s.confidence = 0.0
		_month(c)
	check(not s.ousted and s.warning_until == 0, "a majority founder cannot be removed")

	# Non-profit.
	c = _company("Charity")
	s = Board.state(c)
	var perception = c.marketing.reputation.public_perception
	check(Board.choose_charter(c, sim, "nonprofit") == "" and c.marketing.reputation.public_perception > perception, "non-profit")
	check(Board.raise_round(c, sim, false) != "" and Board.sign_partnership(c, sim) != "", "no shares to sell")
	cash = c.finance.cash
	_month(c)
	check(c.finance.cash > cash and s.goal.empty(), "grant arrives")
	check(Board.choose_charter(c, sim, "profit") == "" and Board.raise_round(c, sim, false) == "", "may turn for-profit")
	check(Board.choose_charter(c, sim, "nonprofit") != "", "cannot go back once shares are sold")

	# Partnership.
	c = _company("Cloud")
	s = Board.state(c)
	check(Board.sign_partnership(c, sim) != "", "partners want proof")
	_release(c)
	var capacity = Infrastructure.total_capacity(c, sim.hardware)
	check(Board.sign_partnership(c, sim) == "" and abs(s.ownership - 90.0) < 0.001, "partnership costs shares")
	check(Infrastructure.total_capacity(c, sim.hardware) == capacity + 60 and Board.sign_partnership(c, sim) != "", "lends compute, one at a time")
	for i in 13:
		_month(c)
	check(s.partner_units == 0 and Infrastructure.total_capacity(c, sim.hardware) == capacity, "partnership ends")

	# Share options.
	c = _company("Options")
	s = Board.state(c)
	var e = Staff.founder("Dev", 300)
	e.id = 70
	e.role = "developer"
	e.department = "engineering"
	e.morale = 50.0
	c.employees.append(e)
	c.candidates = []
	c.next_id = 71
	check(Board.grant_options(c, sim, 70) == "" and e.morale == 70.0 and s.ownership == 99.5, "options lift morale")
	check(Board.grant_options(c, sim, 70) != "" and Board.grant_options(c, sim, 0) != "", "once a year, not the founder")
	e.skill = 80
	Rivals.make_offer(c, sim, "northlight")
	cash = c.finance.cash
	check(Board.counter_with_options(c, sim, c.rivals.offers[0].id) == "" and c.finance.cash == cash
		and c.rivals.offers.empty() and s.ownership == 98.5, "keep them with shares")

	# Mood follows the years and stays in range.
	c = _company("Mood")
	s = Board.state(c)
	var seen = {}
	for i in 140:
		_month(c)
		seen[Board.mood_label(c)] = true
		if s.mood < 0.0 or s.mood > 100.0:
			check(false, "mood out of range")
	check(seen.has("Boom") and seen.has("Normal market"), "booms happen")

	# Saves.
	c = _company("Saved")
	s = Board.state(c)
	Board.raise_round(c, sim, true)
	var saves = SaveManager.new()
	saves.path = "user://board.json"
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.board.round == 1 and loaded.board.goal.hype and abs(loaded.board.ownership - s.ownership) < 0.001
		and loaded.finance.total.investment == c.finance.total.investment, "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	var broken = data.duplicate(true)
	broken.board.ownership = 500
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(broken))
	f.close()
	Directory.new().remove(saves.path + ".bak")
	check(saves.load_company() == null, "rejects impossible ownership")
	data.erase("board")
	for ledger in ["month", "total"]:
		data[ledger].erase("investment")
		data[ledger].erase("buyback")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and loaded.board.empty() and Board.state(loaded).ownership == 100.0, "older save loads")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
