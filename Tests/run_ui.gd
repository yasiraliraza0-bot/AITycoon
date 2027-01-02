extends SceneTree

const UI = preload("res://Scripts/UI/UI.gd")
# Opens every page and tab, presses every button, and fails on buttons that call nothing.
# Run with a temporary HOME: godot --no-window -s Tests/run_ui.gd

const VIEWS = [["Dashboard", "", ""], ["Office", "office_tab", "My office"], ["Office", "office_tab", "Next tier"],
	["Office", "office_tab", "Overview"], ["Office", "office_tab", "Upgrades"],
	["Research", "", ""], ["Products", "product_tab", "Portfolio"], ["Products", "product_tab", "Develop"],
	["Market", "", ""], ["Investors", "", ""], ["Law", "", ""], ["Ventures", "", ""], ["News", "", ""], ["Employees", "staff_tab", "Directory"], ["Employees", "staff_tab", "Recruit"],
	["Employees", "staff_tab", "Departments"], ["Finance", "", ""], ["Marketing", "", ""],
	["Infrastructure", "infra_tab", "Overview"], ["Infrastructure", "infra_tab", "Hardware"],
	["Infrastructure", "infra_tab", "Servers"], ["Infrastructure", "infra_tab", "Data centers"],
	["Infrastructure", "infra_tab", "Cloud"], ["Infrastructure", "infra_tab", "Upgrades"],
	["Infrastructure", "infra_tab", "Catalogue"], ["Infrastructure", "infra_tab", "Expenses"]]

var frame = 0
var failures = 0
var pressed = 0

func _init():
	change_scene("res://Scenes/Main/MainMenu.tscn")

func _buttons(node, out):
	if node is BaseButton and not node is OptionButton:
		out.append(node)
	for child in node.get_children():
		_buttons(child, out)

func _open(game, view):
	game.show_page(view[0])
	if view[1] != "":
		game.set_view(view[1], view[2])

func _test_appearance(game, manager):
	var original_theme = manager.ui_theme
	for theme_id in UI.THEME_IDS:
		manager.ui_theme = theme_id
		var colors = UI.palette()
		for key in ["BG_TOP", "BG_BOTTOM", "PANEL", "CARD_BG", "LINE", "TEXT", "ACCENT", "GOOD", "BAD"]:
			if not colors.has(key):
				failures += 1
				print("FAIL: theme ", theme_id, " missing color ", key)
		if UI.theme() == null or UI.background_texture() == null:
			failures += 1
			print("FAIL: theme ", theme_id, " could not build theme resources")
		if UI.color("ACCENT") == UI.color("BG"):
			failures += 1
			print("FAIL: theme ", theme_id, " has no visible accent")
		game._apply_theme()
	manager.ui_theme = original_theme
	game._apply_theme()

func _press_all(game):
	for view in VIEWS:
		_open(game, view)
		var count = [] 
		_buttons(game.content, count)
		for i in count.size():
			_open(game, view)
			game.company.finance.cash = 5000000
			var now = []
			_buttons(game.content, now)
			if i >= now.size() or now[i].disabled:
				continue
			var links = now[i].get_signal_connection_list("pressed")
			if links.empty() and not now[i].toggle_mode:
				failures += 1
				print("FAIL: unconnected button ", view, " ", now[i].text)
			for link in links:
				if not link.target.has_method(link.method):
					failures += 1
					print("FAIL: ", view, " ", now[i].text, " calls missing ", link.method)
			now[i].emit_signal("pressed")
			pressed += 1
			# Let a frame pass, as in real play, so freed pages and queued layout are processed.
			yield(self, "idle_frame")

func _idle(_delta):
	frame += 1
	var manager = root.get_node_or_null("GameManager")
	if manager == null:
		push_error("GameManager autoload failed; UI test cannot start.")
		quit(1)
		return false
	if frame == 3:
		var sim = manager.simulation
		var c = sim.new_company("UI Labs", "U", "normal")
		c.finance.cash = 5000000
		c.research_points = 180.0
		c.cloud_payg_units = 40
		manager.company = c
		manager.go_to("Game")
	elif frame == 8:
		var game = current_scene
		game.run("hire", [game.company.candidates[0].id])
		game.product_name = "Helper"
		game.run("create", [])
		_test_appearance(game, manager)
		_run(game)
	return false

func _run(game):
	# Twice, so buttons that appear after a purchase are pressed too.
	for i in 2:
		yield(_press_all(game), "completed")
	print("%d buttons pressed, %d failures" % [pressed, failures])
	quit(1 if failures > 0 else 0)
