extends SceneTree
# Deterministic unit tests for the in-game model configuration system.
const ModelStudio = preload("res://Scripts/Products/ModelStudio.gd")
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
	check(Products.create(company, sim, "Code Model", "coding") == "", "model product can be created")
	var product = company.products[0]
	check(ModelStudio.validate(product.model), "new product receives model configuration")
	check(Products.set_model_capability(company, sim, product.id, "coding", 90) == "", "product capability command works")
	check(product.model.capabilities.coding == 90, "product capability persists in state")
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
