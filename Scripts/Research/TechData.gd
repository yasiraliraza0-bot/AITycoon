extends Reference
# Loads and validates Data/research.json. Returns {branches, techs, order, errors}.

const PATH = "res://Data/research.json"
const EFFECTS = ["consulting", "research_speed", "compute_efficiency", "compute_capacity",
	"cloud_discount", "cloud_limit", "ops_saving", "reputation", "trust", "language_quality", "unlock",
	"components", "sizes", "quantization", "context", "training", "serving_efficiency", "capability"]

static func load_data(path = PATH):
	var file = File.new()
	if file.open(path, File.READ) != OK:
		return {"branches": {}, "techs": {}, "order": [], "errors": ["Cannot open " + path]}
	var raw = parse_json(file.get_as_text())
	file.close()
	if typeof(raw) != TYPE_DICTIONARY:
		return {"branches": {}, "techs": {}, "order": [], "errors": ["Invalid JSON in " + path]}
	return build(raw)

static func build(raw):
	var errors = []
	var techs = {}
	var order = []
	for t in raw.get("technologies", []):
		var missing = false
		for key in ["id", "name", "category", "description", "release_year", "research_cost", "research_duration",
				"prerequisites", "required_researchers", "compute_requirement", "difficulty", "effects"]:
			if not t.has(key):
				errors.append("%s: missing %s" % [t.get("id", "?"), key])
				missing = true
		if missing:
			continue
		if techs.has(t.id):
			errors.append(t.id + ": duplicate ID")
			continue
		if not raw.branches.has(t.category):
			errors.append(t.id + ": unknown category")
		if t.research_cost <= 0 or t.research_duration <= 0 or t.compute_requirement < 0:
			errors.append(t.id + ": invalid cost, duration or compute")
		if t.release_year < 2014 or t.release_year > 2100 or t.required_researchers < 1 \
				or t.required_researchers > 6 or t.difficulty < 1 or t.difficulty > 5:
			errors.append(t.id + ": impossible unlock condition")
		for key in t.effects:
			if not key in EFFECTS:
				errors.append("%s: unknown effect %s" % [t.id, key])
		techs[t.id] = t
		order.append(t.id)
	for id in order:
		for need in techs[id].prerequisites:
			if not techs.has(need):
				errors.append("%s: missing prerequisite %s" % [id, need])
			elif techs[need].release_year > techs[id].release_year:
				errors.append("%s: prerequisite %s unlocks later" % [id, need])
	var state = {}
	for id in order:
		if _cycle(id, techs, state):
			errors.append(id + ": circular prerequisites")
			break
	return {"branches": raw.get("branches", {}), "techs": techs, "order": order, "errors": errors}

static func _cycle(id, techs, state):
	if state.get(id) == 1:
		return true
	if state.get(id) == 2 or not techs.has(id):
		return false
	state[id] = 1
	for need in techs[id].prerequisites:
		if _cycle(need, techs, state):
			return true
	state[id] = 2
	return false
