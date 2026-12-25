extends Reference
# Production pipeline: a node graph that trains the company's model. No UI code.
# State is company.pipeline: {nodes: [{id, type, level, x, y}], links: [[from, to]], next_id, power}.
# Node 0 is the company's model, which every trained output must reach.

const CORE = 0
const ORDER = ["source", "cleaner", "gpu", "trainer", "evaluator"]
const PATH = "res://Data/pipeline.json"

static func config():
	var file = File.new()
	if file.open(PATH, File.READ) != OK:
		push_error("Cannot open " + PATH)
		return {}
	var result = parse_json(file.get_as_text())
	file.close()
	return result

static func defaults():
	return {"nodes": [], "links": [], "next_id": 1, "power": 0.0, "skills": {}}

static func find(c, id):
	for n in c.pipeline.nodes:
		if int(n.id) == int(id):
			return n
	return null

# 0..1: how far the trained model lifts products.
# A product category also counts the intelligence trained for it.
static func bonus(c, category = ""):
	var cfg = config()
	var skills = c.pipeline.get("skills", {})
	# "power" is all training; only general training helps every category.
	var power = float(c.pipeline.power)
	for domain in skills:
		power -= float(skills[domain])
	for domain in cfg.products.get(category, []) + cfg.everywhere:
		power += float(skills.get(domain, 0.0))
	if category == "":
		power = float(c.pipeline.power)
	return max(0.0, power) / (max(0.0, power) + float(cfg.half_power))

# Why a node cannot be bought yet, or "". Research itself is gated by year.
static func locked_reason(c, tech, type):
	var def = config().nodes[type]
	if not def.has("requires"):
		return ""
	var needed = tech.techs[def.requires]
	if def.requires in c.completed:
		return ""
	return "Research %s first (from %d)." % [needed.name, needed.release_year]

static func add(c, tech, type, x, y):
	var cfg = config()
	if not cfg.nodes.has(type):
		return "Unknown node."
	var locked = locked_reason(c, tech, type)
	if locked != "":
		return locked
	if c.pipeline.nodes.size() >= int(cfg.max_nodes):
		return "The board is full."
	if not c.finance.spend("equipment", int(cfg.nodes[type].cost)):
		return "Not enough cash."
	c.pipeline.nodes.append({"id": int(c.pipeline.next_id), "type": type, "level": 1, "x": x, "y": y})
	c.pipeline.next_id = int(c.pipeline.next_id) + 1
	return ""

static func upgrade_cost(c, id):
	var n = find(c, id)
	return int(config().nodes[n.type].cost) * int(n.level)

static func upgrade(c, id):
	var n = find(c, id)
	if n == null:
		return "That node no longer exists."
	if int(n.level) >= int(config().max_level):
		return "Already at the highest level."
	if not c.finance.spend("equipment", upgrade_cost(c, id)):
		return "Not enough cash."
	n.level = int(n.level) + 1
	return ""

static func sell(c, id):
	var n = find(c, id)
	if n == null:
		return "That node no longer exists."
	var cfg = config()
	c.finance.earn(int(cfg.nodes[n.type].cost * float(cfg.resale)))
	c.pipeline.nodes.erase(n)
	for link in c.pipeline.links.duplicate():
		if int(link[0]) == int(id) or int(link[1]) == int(id):
			c.pipeline.links.erase(link)
	return ""

static func _has_link(c, from, to):
	for link in c.pipeline.links:
		if int(link[0]) == int(from) and int(link[1]) == int(to):
			return true
	return false

static func can_link(c, from, to):
	var a = find(c, from)
	if a == null:
		return false
	var out = config().nodes[a.type].out
	if int(to) == CORE:
		return out == "model"
	var b = find(c, to)
	# Evaluators cannot feed each other: that would stack boosts and allow loops.
	if b == null or config().nodes[a.type].role == config().nodes[b.type].role:
		return false
	return out in config().nodes[b.type]["in"]

static func link(c, from, to):
	if not can_link(c, from, to):
		return "Those two cannot be connected."
	if not _has_link(c, from, to):
		c.pipeline.links.append([int(from), int(to)])
	return ""

static func unlink(c, from, to):
	for l in c.pipeline.links.duplicate():
		if int(l[0]) == int(from) and int(l[1]) == int(to):
			c.pipeline.links.erase(l)
	return ""

# One day of flow at full compute: {out: id -> amount, compute: units needed, power: gain}.
# A node's output is split equally between its connections.
static func flow(c):
	var result = {"out": {}, "compute": 0.0, "power": 0.0, "skills": {}}
	if c.pipeline.nodes.empty():
		return result
	var cfg = config()
	var fan = {}
	for l in c.pipeline.links:
		fan[int(l[0])] = fan.get(int(l[0]), 0) + 1
	var inbox = {} # id -> {kind: amount}
	var mixes = {} # id -> {domain: share of the incoming model}
	for role in ORDER:
		for n in c.pipeline.nodes:
			if cfg.nodes[n.type].role != role:
				continue
			var id = int(n.id)
			var def = cfg.nodes[n.type]
			var amount = float(def.rate) * int(n.level)
			var got = inbox.get(id, {})
			for kind in def["in"]:
				amount = min(amount, got.get(kind, 0.0))
			if role == "trainer":
				result.compute += amount
			result.out[id] = amount
			if fan.get(id, 0) == 0:
				continue
			var sent = amount * float(def.get("boost", 1.0)) / fan[id]
			for l in c.pipeline.links:
				if int(l[0]) != id:
					continue
				var to = int(l[1])
				var mix = {def.domain: sent} if def.has("domain") else {}
				if role == "evaluator":
					var total = inbox.get(id, {}).get("model", 0.0)
					for domain in mixes.get(id, {}):
						mix[domain] = sent * mixes[id][domain] / max(0.001, total)
				if to == CORE:
					result.power += sent
					for domain in mix:
						result.skills[domain] = result.skills.get(domain, 0.0) + mix[domain]
				else:
					if not inbox.has(to):
						inbox[to] = {}
					inbox[to][def.out] = inbox[to].get(def.out, 0.0) + sent
					if def.out == "model":
						if not mixes.has(to):
							mixes[to] = {}
						for domain in mix:
							mixes[to][domain] = mixes[to].get(domain, 0.0) + mix[domain]
	return result

static func upkeep(c):
	var total = 0
	if c.pipeline.nodes.empty():
		return total
	var cfg = config()
	for n in c.pipeline.nodes:
		total += int(cfg.nodes[n.type].upkeep) * int(n.level)
	return total

# Daily tick. ratio is the share of compute demand the company can supply.
# Returns the compute actually used. Unpaid upkeep stops training, never debt.
static func advance_day(c, ratio):
	if c.pipeline.nodes.empty() or not c.finance.spend("research", upkeep(c)):
		return 0.0
	var f = flow(c)
	c.pipeline.power = float(c.pipeline.power) + f.power * ratio
	for domain in f.skills:
		c.pipeline.skills[domain] = float(c.pipeline.skills.get(domain, 0.0)) + f.skills[domain] * ratio
	return f.compute * ratio

# Rebuilds saved state, or returns null if it is invalid.
static func load_state(data):
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("nodes")) != TYPE_ARRAY \
			or typeof(data.get("links")) != TYPE_ARRAY:
		return null
	var cfg = config()
	var state = defaults()
	var seen = {}
	for n in data.nodes:
		if typeof(n) != TYPE_DICTIONARY or not cfg.nodes.has(n.get("type")):
			return null
		for key in ["id", "level", "x", "y"]:
			if not typeof(n.get(key)) in [TYPE_INT, TYPE_REAL]:
				return null
		var id = int(n.id)
		if id < 1 or seen.has(id) or n.level < 1 or n.level > cfg.max_level:
			return null
		seen[id] = true
		state.nodes.append({"id": id, "type": n.type, "level": int(n.level), "x": float(n.x), "y": float(n.y)})
		state.next_id = int(max(state.next_id, id + 1))
	if state.nodes.size() > int(cfg.max_nodes):
		return null
	var holder = {"pipeline": state}
	for l in data.links:
		if typeof(l) != TYPE_ARRAY or l.size() != 2:
			return null
		for end in l:
			if not typeof(end) in [TYPE_INT, TYPE_REAL]:
				return null
		if not _can_link_state(holder.pipeline, int(l[0]), int(l[1]), cfg):
			return null
		state.links.append([int(l[0]), int(l[1])])
	var power = data.get("power")
	if not typeof(power) in [TYPE_INT, TYPE_REAL] or power < 0 or power > 1000000000000:
		return null
	state.power = float(power)
	var skills = data.get("skills", {})
	if typeof(skills) != TYPE_DICTIONARY:
		return null
	for domain in skills:
		if not typeof(skills[domain]) in [TYPE_INT, TYPE_REAL] or skills[domain] < 0 or skills[domain] > power + 1:
			return null
		state.skills[domain] = float(skills[domain])
	return state

static func _can_link_state(state, from, to, cfg):
	var types = {}
	for n in state.nodes:
		types[n.id] = n.type
	if not types.has(from):
		return false
	var out = cfg.nodes[types[from]].out
	if to == CORE:
		return out == "model"
	return types.has(to) and cfg.nodes[types[to]].role != cfg.nodes[types[from]].role and out in cfg.nodes[types[to]]["in"]
