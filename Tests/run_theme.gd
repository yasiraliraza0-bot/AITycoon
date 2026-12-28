extends SceneTree
# Switching appearance must update every screen that is already open.
# Run with a temporary HOME: godot --no-window -s Tests/run_theme.gd

const UI = preload("res://Scripts/UI/UI.gd")

var frame = 0
var checks = 0
var failures = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _init():
	change_scene("res://Scenes/Main/MainMenu.tscn")

func _face(control):
	return control.get_stylebox("panel").bg_color

func _idle(_delta):
	frame += 1
	var manager = root.get_node("GameManager")
	if frame == 3:
		check(manager.ui_theme == "light", "new players start on the light theme")
		manager.company = manager.simulation.new_company("T", "F", "normal")
		manager.go_to("Game")
	elif frame == 8:
		var game = current_scene
		game.toggle_production()
		game.production_view._add("source")
		for i in UI.THEME_IDS.size():
			game._on_theme_selected(i)
			var id = UI.THEME_IDS[i]
			check(manager.ui_theme == id, id + " selected")
			check(_face(game.top_bar) == UI.color("PANEL"), id + " top bar")
			var card = null
			for child in game.production_view.graph.get_children():
				if child is GraphNode:
					card = child
			check(card != null and card.get_stylebox("frame").bg_color == UI.color("CARD_BG"), id + " studio cards")
			check(game.production_view.graph.get_stylebox("bg").bg_color == UI.color("PANEL_LIGHT"), id + " studio canvas")
			game.toggle_datacenters()
			check(_face(game.dc_view.card) == UI.alpha(UI.color("CARD_BG"), 0.94), id + " blueprint card")
			game.show_page("Research")
			check(_face(game.panel) == UI.color("PANEL"), id + " page panel")
			game.toggle_production()
		# Every page belongs to exactly one dock group and has a tab.
		for page in game.PAGES:
			var groups = 0
			for group in game.GROUPS:
				groups += 1 if page in group[3] else 0
			check(groups == 1 and game.nav.has(page), page + " reachable from the dock")
		for i in game.group_buttons.size():
			game.close_page()
			game._on_group(i)
			check(game.group_buttons[i].pressed, "dock highlights group %d" % i)
		game.build_first_site("colocation_cage")
		check(game.company.data_centers.size() == 1, "blueprint button builds the first site")
		print("%d checks, %d failures" % [checks, failures])
		quit(1 if failures > 0 else 0)
	return false
