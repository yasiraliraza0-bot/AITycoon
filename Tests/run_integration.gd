extends SceneTree
# End-to-end integration test for the merged Phase 5 marketing/news and Phase 6
# infrastructure systems through the real Game scene.
# Run: godot --no-window -s Tests/run_integration.gd

const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

const SAVE_PATH = "user://test_integration_save.json"

var checks = 0
var failures = 0
var gm
var company
var loaded
var control
var phase1_done = false
var waiting_for_reload = false
var phase2_done = false
var old_game_id = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _files(extra = ""):
	return [SAVE_PATH + extra, SAVE_PATH + ".bak" + extra, SAVE_PATH + ".v1" + extra, SAVE_PATH + ".tmp" + extra]

func _remove_saves():
	var dir = Directory.new()
	for path in _files():
		dir.remove(path)

func _read_json(path):
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return null
	var data = parse_json(f.get_as_text())
	f.close()
	return data

func _init():
	change_scene("res://Scenes/Main/MainMenu.tscn")

func _idle(_delta):
	if gm == null:
		gm = root.get_node_or_null("GameManager")
		if gm == null:
			push_error("GameManager autoload failed; integration test cannot start.")
			quit(1)
			return false
		gm.autosave = false
		gm.saves.path = SAVE_PATH
		_remove_saves()
		company = gm.simulation.new_company("Merged Labs", "Mia", "normal")
		gm.company = company
		change_scene("res://Scenes/Main/Game.tscn")
		return false
	if not phase1_done and current_scene != null and current_scene.has_method("start_campaign"):
		_run_phase1(current_scene)
		return false
	if waiting_for_reload and current_scene != null and current_scene.has_method("start_campaign") and current_scene.get_instance_id() != old_game_id:
		_run_phase2(current_scene)
		return false
	return false

func _run_phase1(game):
	# 1. Open every navigation page; both Marketing and Infrastructure must exist.
	var expected = ["Dashboard", "Office", "Research", "Products", "Market", "News", "Employees", "Finance", "Marketing", "Infrastructure"]
	check(game.nav.size() == game.PAGES.size(), "every navigation entry has a button")
	var seen = {}
	for p in game.PAGES:
		check(not seen.has(p), "navigation entry unique: " + p)
		seen[p] = true
	for p in expected:
		check(p in game.PAGES and game.nav.has(p), "navigation has page: " + p)
	for p in expected:
		game.show_page(p)
		check(game.page == p, "opened page: " + p)
		check(game.content != null and game.content.get_child_count() > 0, "page builds content: " + p)

	# 2. Start a marketing campaign through the Game UI command.
	game.show_page("Marketing")
	var cash_before_campaign = company.finance.cash
	var ops_before_campaign = int(company.finance.total.operations)
	game.start_campaign("online_ads")
	check(game.message.begins_with("Campaign funded"), "marketing campaign started from UI")
	check(company.marketing.campaigns.size() == 1 and company.marketing.campaigns[0].status == "active", "campaign stored as active")
	check(company.finance.cash == cash_before_campaign - 5000, "campaign budget charged once")
	check(int(company.finance.total.operations) == ops_before_campaign + 5000, "campaign budget recorded under operations")

	# 3. Buy hardware, a server and a rack, then install every part via Game.run().
	var commands = [
		["buy_server", ["server_1u_2014"]],
		["buy_component", ["cpu_xeon_e3_1230v3"]],
		["buy_component", ["gpu_gtx_750ti"]],
		["buy_component", ["ram_ddr3_8gb"]],
		["buy_component", ["storage_hdd_2tb"]],
		["buy_component", ["net_1gbe"]],
		["buy_rack", ["rack_24u_2014"]],
		["move_rack", [2, Infrastructure.LOCATION_LOCAL]],
		["place_server", [1, 2]],
		["install_component", [1, "cpu_xeon_e3_1230v3"]],
		["install_component", [1, "gpu_gtx_750ti"]],
		["install_component", [1, "ram_ddr3_8gb"]],
		["install_component", [1, "storage_hdd_2tb"]],
		["install_component", [1, "net_1gbe"]]
	]
	game.show_page("Infrastructure")
	for item in commands:
		game.run(item[0], item[1])
		check(game.message == "", "infrastructure command succeeds: " + str(item[0]))
	var hw = gm.simulation.hardware
	check(company.servers.size() == 1 and company.racks.size() == 1, "server and rack purchased")
	check(int(company.servers[0].rack) == 2 and int(company.racks[0].location) == Infrastructure.LOCATION_LOCAL, "server hosted in office rack")
	check(company.components.empty() and company.servers[0].components.cpu.size() == 1 and company.servers[0].components.gpu.size() == 1, "parts installed on server")
	var metrics = Infrastructure.server_metrics(company, hw, company.servers[0])
	check(metrics.hosted and metrics.effective > 1.0, "hosted server produces compute")
	check(Infrastructure.total_capacity(company, hw) > 10.0, "hardware raises computing capacity")

	# 4. Finance on the next day: both systems update once and expenses match.
	var costs_before = gm.simulation.daily_costs(company)
	check(int(costs_before.maintenance) >= 2 and int(costs_before.utilities) > 0, "hardware adds maintenance and utilities")
	var day_before = company.day
	var cash_before = company.finance.cash
	var maintenance_before = int(company.finance.total.maintenance)
	var utilities_before = int(company.finance.total.utilities)
	var cloud_before = int(company.finance.total.cloud)
	var operations_before = int(company.finance.total.operations)
	var revenue_before = int(company.finance.total.revenue)
	game.clock.set_speed(5)
	game.clock.advance(0.6)
	game.clock.set_speed(0)
	check(company.day == day_before + 1, "one in-game day advanced")
	var spent = 0
	for amount in costs_before.values():
		spent += int(amount)
	check(company.finance.cash == cash_before - spent, "daily cash change equals summed daily costs")
	check(int(company.finance.total.revenue) == revenue_before, "no unexpected revenue")
	check(int(company.finance.total.maintenance) == maintenance_before + int(costs_before.maintenance), "maintenance charged once")
	check(int(company.finance.total.utilities) == utilities_before + int(costs_before.utilities), "utilities charged once")
	check(int(company.finance.total.cloud) == cloud_before + int(costs_before.cloud), "cloud charged once")
	check(int(company.finance.total.operations) == operations_before + int(costs_before.operations), "operations charged once without campaign double-charge")

	# 5. Advance to campaign completion; server wears and still runs.
	for i in 9:
		game.clock.set_speed(5)
		game.clock.advance(0.6)
		game.clock.set_speed(0)
	check(company.day == 10, "ten days advanced")
	var campaign = company.marketing.campaigns[0]
	check(campaign.status == "completed", "marketing campaign completes after its duration")
	check(campaign.reach > 0 and campaign.customers > 0, "campaign accrues reach and customers")
	check(abs(float(company.marketing.reputation.public_perception) - 50.0) > 0.001, "campaign changes marketing reputation")
	check(float(company.servers[0].condition) < 100.0, "hosted server wears over days")

	# 6. Save and reload: both systems must survive.
	game._on_save()
	check(game.message == "Game saved.", "game saved from UI")
	var saved = _read_json(SAVE_PATH)
	check(saved != null and int(saved.version) == 5, "save file is version 5")
	check(saved != null and saved.has("marketing") and saved.has("servers") and saved.has("racks") and saved.has("next_infra_id"), "save file contains marketing and infrastructure")
	loaded = gm.saves.load_company()
	check(loaded != null and loaded.loaded_version == 5, "saved game loads as version 5")
	if loaded != null:
		check(loaded.marketing.campaigns.size() == 1 and loaded.marketing.campaigns[0].status == "completed", "marketing campaign survives save/load")
		check(int(loaded.marketing.campaigns[0].customers) == int(campaign.customers) and abs(float(loaded.marketing.campaigns[0].reach) - float(campaign.reach)) < 0.001, "campaign results survive save/load")
		check(abs(float(loaded.marketing.reputation.public_perception) - float(company.marketing.reputation.public_perception)) < 0.001, "marketing reputation survives save/load")
		check(to_json(Infrastructure.save_data(loaded)) == to_json(Infrastructure.save_data(company)), "infrastructure state survives save/load")
		check(loaded.finance.cash == company.finance.cash and to_json(loaded.finance.total) == to_json(company.finance.total), "finance survives save/load")
		control = gm.saves.load_company()
	check(loaded != null, "loaded game available for scene reload")
	if loaded == null:
		_finish()
		return
	old_game_id = game.get_instance_id()
	phase1_done = true
	waiting_for_reload = true
	gm.company = loaded
	change_scene("res://Scenes/Main/Game.tscn")

func _run_phase2(game):
	phase2_done = true
	check(game.company == loaded, "Game scene continues with loaded company")
	check(game.company.marketing.campaigns.size() == 1 and game.company.servers.size() == 1, "loaded scene has both systems")
	game.show_page("Marketing")
	check(game.content != null and game.content.get_child_count() > 0, "Marketing page renders after load")
	game.show_page("Infrastructure")
	check(game.content != null and game.content.get_child_count() > 0, "Infrastructure page renders after load")
	# 7. Continue playing after load: a day advanced in the scene matches a control load.
	game.clock.set_speed(5)
	game.clock.advance(0.6)
	game.clock.set_speed(0)
	gm.simulation.advance_day(control)
	check(game.company.day == control.day and game.company.day == 11, "continued play advances one day after load")
	check(game.company.finance.cash == control.finance.cash, "continued play finance matches control")
	check(to_json(game.company.finance.total) == to_json(control.finance.total), "continued play ledgers match control")
	check(to_json(Infrastructure.save_data(game.company)) == to_json(Infrastructure.save_data(control)), "continued play infrastructure matches control")
	check(game.company.marketing.campaigns.size() == 1 and abs(float(game.company.marketing.reputation.public_perception) - float(control.marketing.reputation.public_perception)) < 0.001, "continued play marketing matches control")
	check(game.message != null, "game remains interactive after load")
	_finish()

func _finish():
	_remove_saves()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
