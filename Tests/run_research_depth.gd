extends SceneTree
# Specialists, funding, events, editor locks. Run: godot --no-window -s Tests/run_research_depth.gd

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Architecture = preload("res://Scripts/Products/ModelArchitecture.gd")

var failures = 0
var checks = 0

func check(ok, what):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _init():
	var sim = Simulation.new()
	var cfg = sim.office
	check(cfg.tech.errors.empty() and cfg.tech.order.size() == 67 and cfg.tech.branches.size() == 10, "67 technologies, 10 branches")
	for id in ["ml_linear", "ml_logistic", "ml_trees", "ml_forests", "ml_boosting", "ml_svm", "ml_deep", "nlp_lm", "nlp_rag",
			"nlp_instruct", "cv_segment", "cv_vit", "infra_modelpar", "infra_datapar", "infra_quant", "infra_compress",
			"infra_infer", "infra_serving", "adv_moe", "adv_longctx", "adv_synth"]:
		check(cfg.tech.techs.has(id) and not cfg.tech.techs[id].prerequisites.empty(), id + " exists with prerequisites")

	check(Research.specialty("nlp_researcher", "nlp") > 1.0 and Research.specialty("nlp_researcher", "cv") < 1.0, "specialty")
	for role in ["research_scientist", "nlp_researcher", "cv_engineer"]:
		check(cfg.roles.has(role) and Research.ROLE_WEIGHT.has(role), role)

	var c = sim.new_company("A", "F", "normal")
	Research.start(c, cfg, "nn_foundations")
	var normal = Research.speed(c, cfg, "nn_foundations", true, sim)
	var cost = Research.day_cost(c, cfg, "nn_foundations", 1.0)
	check(Research.fund(c, cfg, "nn_foundations", 50) == "" and Research.speed(c, cfg, "nn_foundations", true, sim) < normal
		and Research.day_cost(c, cfg, "nn_foundations", 1.0) < cost, "lean budget")
	Research.fund(c, cfg, "nn_foundations", 150)
	check(Research.speed(c, cfg, "nn_foundations", true, sim) > normal and Research.day_cost(c, cfg, "nn_foundations", 1.0) > cost, "high budget")
	check(Research.fund(c, cfg, "nn_foundations", 500) != "", "invalid budget")

	var p = c.projects.nn_foundations
	p.progress = 40.0
	Research.apply_event(c, cfg, "nn_foundations", {"text": "x", "progress": -0.1})
	check(p.progress == 31.0, "setback")
	Research.apply_event(c, cfg, "nn_foundations", {"text": "x", "delay": 3})
	check(Research.speed(c, cfg, "nn_foundations", true, sim) == 0, "delay stops work")
	for i in 3:
		sim.advance_day(c)
	check(p.delay == 0 and p.progress > 31.0, "delay ends")
	var cash = c.finance.cash
	Research.apply_event(c, cfg, "nn_foundations", {"text": "x", "repair": 0.05})
	check(c.finance.cash == cash - 675, "equipment repair is paid")
	Research.apply_event(c, cfg, "nn_foundations", {"text": "x", "discount": 0.2})
	check(c.discounts.size() == 1, "opportunity discount")
	c.completed = ["nn_foundations", "ml_stats"]
	c.projects = {}

	# Editor locks.
	check(Products.create(c, sim, "Helper", "language") == "", "create product")
	var product = c.products[0]
	var id = product.id
	check(Products.set_model_size(c, sim, id, "large") != "" and product.model.model_size == "small", "size locked")
	check(Products.set_model_quantization(c, sim, id, "int8") != "", "quantization locked")
	check(Products.set_model_context(c, sim, id, 128) != "", "context locked")
	check(Products.set_model_training(c, sim, id, "reinforcement") != "", "training locked")
	var memory = Architecture.add_node(product.model.architecture_graph, "memory")
	check(Products.set_model_graph(c, sim, id, memory.graph) != "", "component locked")
	var moved = product.model.architecture_graph.duplicate(true)
	moved.nodes[0].x += 5
	check(Products.set_model_graph(c, sim, id, moved) == "", "existing model stays editable")
	c.completed += ["infra_distributed", "infra_quant", "adv_longctx", "rob_learning", "nlp_rag"]
	check(Products.set_model_size(c, sim, id, "large") == "" and Products.set_model_context(c, sim, id, 128) == "", "size and context unlocked")
	check(Products.set_model_training(c, sim, id, "reinforcement") == "" and Products.set_model_graph(c, sim, id, memory.graph) == "", "training and component unlocked")
	var full = Products.serving_factor(c, sim, product)
	check(Products.set_model_quantization(c, sim, id, "int8") == "" and Products.serving_factor(c, sim, product) < full, "quantization cuts serving cost")
	product.status = "released"
	var demand = Products.compute_demand(c, sim)
	c.completed += ["infra_infer", "infra_serving"]
	check(Products.compute_demand(c, sim) < demand, "inference optimisation cuts demand")
	product.status = "draft"
	var quality = product.model.dataset_quality
	cash = c.finance.cash
	check(Products.buy_data(c, sim, id) == "" and product.model.dataset_quality == quality + 10 and c.finance.cash < cash, "data acquisition")

	var saves = SaveManager.new()
	saves.path = "user://depth.json"
	Research.start(c, cfg, "ml_linear")
	c.projects.ml_linear.funding = 50
	c.projects.ml_linear.days = 7
	c.discounts = {"ml_logistic": 0.2}
	check(Research.rename(c, cfg, "ml_linear", "  Project Apollo ") == "" and Research.project_name(c, cfg, "ml_linear") == "Project Apollo", "rename")
	check(Research.rename(c, cfg, "ml_linear", "x".repeat(41)) != "", "long name rejected")
	check(saves.save(c), "save")
	var l = saves.load_company()
	check(l != null and Research.project_name(l, cfg, "ml_linear") == "Project Apollo" and l.projects.ml_linear.funding == 50 and l.projects.ml_linear.days == 7 and l.discounts.has("ml_logistic")
		and l.products[0].model.training == "reinforcement" and l.products[0].model.quantization == "int8", "round trip")
	var f = File.new()
	f.open(saves.path, File.READ)
	var data = parse_json(f.get_as_text())
	f.close()
	for key in ["funding", "days", "delay"]:
		data.projects.ml_linear.erase(key)
	data.projects.ml_linear.boost = true
	data.erase("discounts")
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	l = saves.load_company()
	check(l != null and l.projects.ml_linear.funding == 150, "older research project migrates")
	Directory.new().remove(saves.path + ".bak")
	data.projects.ml_linear.funding = 999
	f.open(saves.path, File.WRITE)
	f.store_string(to_json(data))
	f.close()
	check(saves.load_company() == null, "invalid funding rejected")
	Directory.new().remove(saves.path)

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
