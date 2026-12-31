extends SceneTree
# Law, safety and public opinion. Run: godot --no-window -s Tests/run_law.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Products = preload("res://Scripts/Products/Products.gd")

var failures = 0
var checks = 0
var sim

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _company(title = "L", revenue = 20000):
	var c = sim.new_company(title, "F", "normal")
	c.completed = ["nn_foundations"]
	c.finance.cash = 5000000
	Products.create(c, sim, "Model", "language")
	var p = c.products[0]
	p.status = "released"
	p.price = 20
	p.quality = 60.0
	p.launched_day = 0
	p.revenue_last = revenue
	p.customers = 1000
	p.enterprise = 10
	return c

func _months(c, n):
	for i in n:
		c.day += 30
		Law.monthly(c, sim)

func _case(c, kind):
	c.law.cases = []
	Law.open_case(c, sim, kind, c.products[0])
	return c.law.cases[0]

func _init():
	sim = Simulation.new()
	var c = _company("Small", 1000)
	Law.state(c)
	c.day = 365 * 9
	_months(c, 60)
	check(c.law.cases.empty(), "small companies are left alone")

	c = _company("Big")
	Law.state(c)
	c.day = 365 * 9
	_months(c, 1)
	var opened = {}
	for i in 400:
		c.day += 30
		Law.monthly(c, sim)
		check_open(c)
		for case in c.law.cases:
			opened[case.kind] = true
		c.law.cases = []
	check(opened.has("lawsuit") and opened.has("jailbreak") and opened.has("breach") and opened.has("hearing"), "cases happen (%s)" % str(opened.keys()))
	check(not opened.has("deepfake"), "a language model makes no deepfakes")

	# Protections lower the odds.
	var p = c.products[0]
	for kind in ["jailbreak", "breach", "bias"]:
		c.law = Law.empty_state()
		var before = Law.chance(c, kind, p)
		c.law.protections = {"security": 3, "clearances": 1, "patch_team": 1, "interpretability": 1}
		check(Law.chance(c, kind, p) < before, "protections reduce " + kind)
	c.law = Law.empty_state()
	var clean = Law.chance(c, "lawsuit", p)
	p.run.mix.scraped = 100
	check(Law.chance(c, "lawsuit", p) > clean, "scraping invites lawsuits")
	p.run.mix.scraped = 0

	# Choices.
	var case = _case(c, "lawsuit")
	var cash = c.finance.cash
	check(Law.resolve_case(c, sim, case.id, "settle") == "" and c.finance.cash == cash - 60000 and c.law.cases.empty(), "settle")
	case = _case(c, "lawsuit")
	check(Law.resolve_case(c, sim, case.id, "license") == "" and p.id in c.law.licensed, "license")
	_months(c, 100)
	var sued = false
	for open in c.law.cases:
		sued = sued or open.kind == "lawsuit"
	check(not sued, "a licensed product is not sued again")
	c.law.licensed = []
	case = _case(c, "bias")
	var enterprise = p.enterprise
	check(Law.resolve_case(c, sim, case.id, "defend") == "" and p.enterprise < enterprise, "defending loses business customers")
	check(Law.resolve_case(c, sim, 999, "fix") != "", "closed case")
	case = _case(c, "breach")
	var score = c.rivals.companies.northlight.scores.language
	Law.resolve_case(c, sim, case.id, "disclose")
	check(c.rivals.companies.northlight.scores.language == score + 2, "stolen weights help rivals")
	case = _case(c, "jailbreak")
	c.finance.cash = 10
	check(Law.resolve_case(c, sim, case.id, "patch") != "" and c.law.cases.size() == 1, "cannot afford the fix")
	c.day = case.until
	Law.daily(c, sim)
	check(c.law.cases.empty() and c.finance.cash >= 0, "no answer picks the last choice without debt")

	# Upkeep and lapse.
	c = _company("Guard")
	check(Law.buy_protection(c, sim, "security") == "" and Law.level(c, "security") == 1 and Law.upkeep(c, sim) == 40, "buy security")
	check(Law.buy_protection(c, sim, "watermark") != "", "watermarking needs a later year")
	cash = c.finance.cash
	Law.daily(c, sim)
	check(c.finance.cash == cash - 40, "daily upkeep")
	Law.buy_protection(c, sim, "security")
	c.finance.cash = 0
	Law.daily(c, sim)
	check(Law.level(c, "security") == 0, "protections lapse without money")

	# Guardrails.
	check(Law.set_moderation(c, sim, "strict") == "" and Law.satisfaction_change(c) < 0, "strict annoys users")
	Law.set_moderation(c, sim, "loose")
	check(Law.satisfaction_change(c) > 0 and Law.set_moderation(c, sim, "none") != "", "loose pleases users")

	# Compute caps, permits and lobbying.
	c = _company("Caps")
	var draft = {"model": {"model_size": "massive"}}
	check(Law.permit_block(c, draft) == "" and Law.buy_permit(c, sim) != "", "no caps before 2024")
	c.day = 365 * 11
	check(Law.permit_block(c, draft) != "" and Law.permit_block(c, {"model": {"model_size": "large"}}) == "", "caps stop massive runs")
	check(Law.buy_permit(c, sim) == "" and Law.permit_block(c, draft) == "", "permit")
	c.law = Law.empty_state()
	check(Law.lobby(c, sim, "caps") == "" and Law.permit_block(c, draft) != "" and Law.lobby(c, sim, "caps") == ""
		and Law.permit_block(c, draft) == "", "enough lobbying lifts the caps")
	var slow = _company("Rules")
	var fast = _company("Rules")
	slow.day = 365 * 6
	fast.day = slow.day
	Rivals.ensure(slow, sim)
	Rivals.ensure(fast, sim)
	check(Law.lobby(slow, sim, "rules") == "", "lobby for rules")
	for i in 5:
		slow.day += 30
		fast.day += 30
		Rivals.monthly(slow, sim)
		Rivals.monthly(fast, sim)
	check(slow.rivals.companies.northlight.scores.language < fast.rivals.companies.northlight.scores.language, "rules slow rivals")

	# Saves.
	c = _company("Saved")
	Law.buy_protection(c, sim, "security")
	Law.set_moderation(c, sim, "strict")
	_case(c, "lawsuit")
	c.law.licensed = [c.products[0].id]
	var saves = SaveManager.new()
	saves.path = "user://law.json"
	check(saves.save(c), "save")
	var loaded = saves.load_company()
	check(loaded != null and loaded.law.moderation == "strict" and loaded.law.protections.security == 1
		and loaded.law.cases.size() == 1 and loaded.law.licensed == c.law.licensed, "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	var broken = data.duplicate(true)
	broken.law.protections.security = 9
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(broken))
	f.close()
	Directory.new().remove(saves.path + ".bak")
	check(saves.load_company() == null, "rejects an impossible protection level")
	data.erase("law")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	loaded = saves.load_company()
	check(loaded != null and loaded.law.empty() and Law.state(loaded).moderation == "balanced", "older save loads")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_open(c):
	if c.law.cases.size() > Law.MAX_OPEN:
		check(false, "too many open cases")
