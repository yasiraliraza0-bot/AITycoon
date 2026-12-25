extends SceneTree
func _init():
	var sim = load("res://Scripts/Simulation/Simulation.gd").new()
	var S = load("res://Scripts/Managers/SaveManager.gd")
	var c = sim.new_company("A", "F", "normal")
	c.completed = ["nn_foundations", "ml_stats"]
	load("res://Scripts/Research/Research.gd").start(c, sim.office, "ml_linear")
	var s = S.new()
	s.path = "user://d.json"
	s.save(c)
	print("R1 ", s.load_company() != null, " ", s.last_error)
	quit()
