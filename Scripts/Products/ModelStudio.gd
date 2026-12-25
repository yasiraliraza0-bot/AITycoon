extends Reference
# In-game model configuration and deterministic evaluation. No external ML is run.

const CAPABILITIES = ["coding", "debugging", "reasoning", "mathematics",
		"language", "knowledge", "creativity", "vision", "instruction_following"]
const Architecture = preload("res://Scripts/Products/ModelArchitecture.gd")

const LABELS = {
	"coding": "Coding", "debugging": "Debugging", "reasoning": "Reasoning",
	"mathematics": "Mathematics", "language": "Language", "knowledge": "Knowledge",
	"creativity": "Creativity", "vision": "Vision",
	"instruction_following": "Instruction following"
}

static func defaults(category):
	var values = {}
	for key in CAPABILITIES:
		values[key] = 30
	match category:
		"coding":
			values.coding = 55
			values.debugging = 45
		"image":
			values.vision = 60
			values.creativity = 55
		"enterprise":
			values.knowledge = 55
			values.instruction_following = 55
		"language", "voice":
			values.language = 60
			values.instruction_following = 45
		"video":
			values.vision = 55
			values.creativity = 60
	return {"capabilities": values, "architecture": "transformer",
			"model_size": "small", "parameters_b": 1.0,
			"dataset_quality": 50, "context_k": 8, "quantization": "fp16",
			"architecture_graph": Architecture.default_graph()}

static func validate(config):
	if typeof(config) != TYPE_DICTIONARY:
		return false
	if not config.has("capabilities") or typeof(config.capabilities) != TYPE_DICTIONARY:
		return false
	for key in CAPABILITIES:
		var value = config.capabilities.get(key, null)
		if typeof(value) != TYPE_INT or value < 0 or value > 100:
			return false
	if not config.get("architecture", "") in ["transformer"]:
		return false
	if not config.get("model_size", "") in ["small", "medium", "large", "massive"]:
		return false
	if not config.get("quantization", "") in ["fp16", "int8", "int4"]:
		return false
	if not (typeof(config.get("parameters_b")) in [TYPE_INT, TYPE_REAL]) or config.parameters_b < 0.1 or config.parameters_b > 1000.0:
		return false
	if typeof(config.get("dataset_quality")) != TYPE_INT or config.dataset_quality < 0 or config.dataset_quality > 100:
		return false
	if typeof(config.get("context_k")) != TYPE_INT or config.context_k < 1 or config.context_k > 128:
		return false
	if not TRAINING.has(config.get("training", "supervised")):
		return false
	if config.has("architecture_graph") and not Architecture.validate_graph(config.architecture_graph):
		return false
	return true

static func normalize(config, category):
	var result = defaults(category)
	if typeof(config) != TYPE_DICTIONARY:
		return result
	for key in config:
		result[key] = config[key]
	if not config.has("architecture_graph"):
		result.architecture_graph = Architecture.default_graph()
	return result

static func set_architecture_graph(config, graph):
	if not Architecture.validate_graph(graph):
		return "The model network contains invalid blocks or connections."
	config.architecture_graph = graph.duplicate(true)
	return ""

static func architecture_report(config):
	var graph = config.get("architecture_graph", Architecture.default_graph())
	return Architecture.metrics(graph)

static func set_model_size(config, value):
	if not value in ["small", "medium", "large", "massive"]:
		return "Choose a valid model size."
	config.model_size = value
	config.parameters_b = {"small": 1.0, "medium": 7.0, "large": 30.0, "massive": 70.0}[value]
	return ""

static func set_capability(config, key, value):
	if not key in CAPABILITIES:
		return "Unknown model capability."
	if not (typeof(value) in [TYPE_INT, TYPE_REAL]) or value < 0 or value > 100:
		return "Capability values must be between 0 and 100."
	config.capabilities[key] = int(round(value))
	return ""

const SIZES = ["small", "medium", "large", "massive"]
const QUANT_COST = {"fp16": 1.0, "int8": 0.75, "int4": 0.6}
const TRAINING = {"supervised": {}, "reinforcement": {"reasoning": 8, "instruction_following": 6},
	"instruction": {"instruction_following": 10, "language": 4}, "synthetic": {"knowledge": 6, "coding": 6}}

static func focus_score(config, category, extra = {}):
	var keys = ["language", "knowledge"]
	match category:
		"coding":
			keys = ["coding", "debugging", "reasoning", "instruction_following"]
		"image", "video":
			keys = ["vision", "creativity", "instruction_following"]
		"enterprise":
			keys = ["knowledge", "reasoning", "instruction_following"]
		"voice", "language":
			keys = ["language", "creativity", "instruction_following"]
	var total = 0.0
	var graph_bonus = Architecture.metrics(config.get("architecture_graph", Architecture.default_graph())).capability_bonus
	for key in keys:
		total += float(config.capabilities[key]) + float(graph_bonus.get(key, 0)) \
				+ float(TRAINING[config.get("training", "supervised")].get(key, 0)) + float(extra.get(key, 0))
	return clamp(total / keys.size(), 0.0, 100.0)

static func overall_score(config):
	var total = 0.0
	var graph_bonus = Architecture.metrics(config.get("architecture_graph", Architecture.default_graph())).capability_bonus
	for key in CAPABILITIES:
		total += float(config.capabilities[key]) + float(graph_bonus.get(key, 0))
	return clamp(total / CAPABILITIES.size(), 0.0, 100.0)

static func compute_factor(config):
	var size_factor = {"small": 1.0, "medium": 1.5, "large": 2.25, "massive": 3.5}[config.model_size]
	var context_factor = 1.0 + max(0, int(config.context_k) - 8) / 64.0
	var architecture_factor = Architecture.metrics(config.get("architecture_graph", Architecture.default_graph())).compute_factor
	var training_factor = 1.2 if config.get("training", "supervised") == "reinforcement" else 1.0
	return size_factor * context_factor * architecture_factor * training_factor

static func quality_bonus(config, category, extra = {}):
	var focus = focus_score(config, category, extra)
	var data_edge = (float(config.dataset_quality) - 50.0) * 0.12
	var graph_bonus = Architecture.metrics(config.get("architecture_graph", Architecture.default_graph())).quality_bonus
	var loss = {"fp16": 0.0, "int8": 1.0, "int4": 3.0}[config.quantization]
	return clamp((focus - 50.0) * 0.22 + data_edge + graph_bonus - loss, -12.0, 16.0)

static func evaluation(config, category):
	return {"overall": int(round(overall_score(config))),
			"category_fit": int(round(focus_score(config, category))),
			"data_quality": int(config.dataset_quality),
			"compute_factor": compute_factor(config),
			"architecture": architecture_report(config)}
