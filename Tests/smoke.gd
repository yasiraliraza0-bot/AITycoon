extends SceneTree
# Drives menu -> creation -> game. Uses the real user:// save, so run with a temporary HOME.
# Run: godot --no-window -s Tests/smoke.gd

var step = 0

func _init():
	change_scene("res://Scenes/Main/MainMenu.tscn")

func _idle(_delta):
	step += 1
	var gm = root.get_node_or_null("GameManager")
	if gm == null:
		push_error("GameManager autoload failed; smoke test cannot start.")
		quit(1)
		return false
	var s = current_scene
	if step == 3:
		assert(s.continue_button.disabled)
		s._on_new()
	elif step == 6:
		s.company_input.text = "Smoke Labs"
		s.founder_input.text = "Sam"
		s._on_start()
	elif step == 9:
		for page in s.PAGES:
			s.show_page(page)
		s.research("start", ["nn_foundations"])
		s.toggle_consulting()
		s.clock.set_speed(5)
		for i in 30:
			s.clock.advance(0.6)
		s.clock.set_speed(0)
		for page in s.PAGES:
			s.show_page(page)
		print("day ", s.company.day, " cash ", s.company.finance.cash)
		s._on_menu()
	elif step == 12:
		assert(not s.continue_button.disabled)
		s._on_continue()
	elif step == 15:
		print("loaded ", s.company.name, " day ", s.company.day, " cash ", s.company.finance.cash)
		print("SMOKE DONE")
		quit()
	return false
