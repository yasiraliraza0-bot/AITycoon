extends SceneTree
# Deterministic unit tests for the in-game model configuration system.
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")
const Architecture = preload("res://Scripts/Products/ModelArchitecture.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
var checks = 0
var failures = 0

func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _init():
	var coding = ModelStudio.defaults("coding")
	check(ModelStudio.validate(coding), "default model config validates")
	check(Architecture.validate_graph(coding.architecture_graph), "default architecture graph validates")
	check(Architecture.is_buildable(coding.architecture_graph), "default model network connects input to output")
	var expanded = Architecture.add_node(coding.architecture_graph, "memory")
	check(expanded.error == "", "memory block can be added")
	var memory_id = expanded.id
	var first_wire = Architecture.connect_nodes(expanded.graph, "attention", memory_id)
	check(first_wire.error == "", "new block can receive a branch wire")
	var second_wire = Architecture.connect_nodes(first_wire.graph, memory_id, "normalization")
	check(second_wire.error == "" and Architecture.is_buildable(second_wire.graph), "branched model network validates")
	check(Architecture.connect_nodes(second_wire.graph, "normalization", "attention").error != "", "feedback loop is rejected")
	check(Architecture.remove_node(second_wire.graph, memory_id).error == "", "component can be removed");
	check(Architecture.metrics(second_wire.graph).capability_bonus.knowledge > 0, "memory component improves knowledge capability")
	check(Architecture.metrics(second_wire.graph).compute_factor > 1.0, "advanced architecture increases compute requirements")
	var corrupt_config = coding.duplicate(true)
	corrupt_config.architecture_graph = {"nodes": [], "connections": []}
	check(not ModelStudio.validate(corrupt_config), "corrupt architecture graph is rejected")
	check(coding.capabilities.coding > coding.capabilities.vision, "coding model starts with coding focus")
	var before = ModelStudio.focus_score(coding, "coding")
	check(ModelStudio.set_capability(coding, "coding", 95) == "", "coding capability can be tuned")
	check(ModelStudio.focus_score(coding, "coding") > before, "coding tuning improves coding fit")
	check(ModelStudio.set_capability(coding, "unknown", 50) != "", "unknown capability rejected")
	check(ModelStudio.set_capability(coding, "coding", 101) != "", "out-of-range capability rejected")
	var small_factor = ModelStudio.compute_factor(coding)
	coding.model_size = "large"
	var large_factor = ModelStudio.compute_factor(coding)
	check(large_factor > small_factor, "larger model requires more compute")
	check(ModelStudio.quality_bonus(coding, "coding") > ModelStudio.quality_bonus(coding, "image"), "capability focus affects category fit")
	var sim = Simulation.new()
	var company = sim.new_company("Model Test", "Founder", "normal")
	company.completed.append("nn_foundations")
	company.day = 200 # coding products need an industry date
	company.completed += ["tf_attention", "cv_convnet", "nlp_rag", "ai_agents"] # editor components need research
	check(Products.create(company, sim, "Code Model", "coding") == "", "model product can be created")
	var product = company.products[0]
	check(ModelStudio.validate(product.model), "new product receives model configuration")
	check(product.model.architecture_graph.nodes.size() == 7, "every new model receives its own network")
	check(Products.create(company, sim, "Second Code Model", "coding") == "", "second independent model can be created")
	check(company.products[1].model.architecture_graph.nodes.size() == 7, "each product starts with an independent graph")
	var disconnected = Architecture.add_node(product.model.architecture_graph, "memory")
	check(Products.set_model_graph(company, sim, product.id, disconnected.graph) == "", "editable graph can be saved while drafting")
	check(Products.start_development(company, sim, product.id) != "", "disconnected architecture cannot start development")
	var connected_a = Architecture.connect_nodes(disconnected.graph, "attention", disconnected.id)
	var connected_b = Architecture.connect_nodes(connected_a.graph, disconnected.id, "normalization")
	check(Products.set_model_graph(company, sim, product.id, connected_b.graph) == "", "connected graph can be applied to its model")
	check(Architecture.is_buildable(product.model.architecture_graph), "edited model graph is ready for training")
	var saves = SaveManager.new()
	saves.path = "user://model_architecture_test.json"
	var cleanup = Directory.new()
	for suffix in ["", ".bak", ".tmp", ".v4"]:
		cleanup.remove(saves.path + suffix)
	check(saves.save(company), "model architecture save succeeds")
	var loaded = saves.load_company()
	check(loaded != null and to_json(loaded.products[0].model.architecture_graph) == to_json(product.model.architecture_graph),
			"custom architecture graph survives save and load")
	var dir = Directory.new()
	for suffix in ["", ".bak", ".tmp", ".v4"]:
		dir.remove(saves.path + suffix)
	check(Products.set_model_capability(company, sim, product.id, "coding", 90) == "", "product capability command works")
	check(product.model.capabilities.coding == 90, "product capability persists in state")
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
