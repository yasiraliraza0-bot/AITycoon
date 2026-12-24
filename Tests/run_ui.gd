extends SceneTree
# Opens every page and tab, presses every button, and fails on buttons that call nothing.
# Run with a temporary HOME: godot --no-window -s Tests/run_ui.gd

const VIEWS = [["Dashboard", "", ""], ["Office", "office_tab", "My office"], ["Office", "office_tab", "Next tier"],
	["Office", "office_tab", "Floor"], ["Office", "office_tab", "Overview"], ["Office", "office_tab", "Upgrades"],
	["Research", "research_tab", "Tree"], ["Research", "research_tab", "Projects"], ["Research", "research_tab", "Team"],
	["Research", "research_tab", "Compute"], ["Research", "research_tab", "History"], ["Products", "product_tab", "Portfolio"], ["Products", "product_tab", "Develop"],
	["Market", "", ""], ["News", "", ""], ["Employees", "staff_tab", "Directory"], ["Employees", "staff_tab", "Recruit"],
	["Employees", "staff_tab", "Departments"], ["Finance", "", ""], ["Marketing", "", ""],
	["Infrastructure", "infra_tab", "Overview"], ["Infrastructure", "infra_tab", "Hardware"],
	["Infrastructure", "infra_tab", "Servers"], ["Infrastructure", "infra_tab", "Data centers"],
	["Infrastructure", "infra_tab", "Cloud"],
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

func _idle(_delta):
	frame += 1
	var manager = root.get_node("GameManager")
	if frame == 3:
		var sim = manager.simulation
		var c = sim.new_company("UI Labs", "U", "normal")
		c.finance.cash = 5000000
		c.completed = ["nn_foundations"]
		c.cloud_payg_units = 40
		manager.company = c
		manager.go_to("Game")
	elif frame == 8:
		var game = current_scene
		game.run("hire", [game.company.candidates[0].id])
		game.product_name = "Helper"
		game.run("create", [])
		# Twice, so buttons that appear after a purchase are pressed too.
		_press_all(game)
		_press_all(game)
		print("%d buttons pressed, %d failures" % [pressed, failures])
		quit(1 if failures > 0 else 0)
	return false
