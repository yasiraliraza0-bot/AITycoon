extends Reference
# Deterministic, editable computation graph for every product model.
# Connections are directed from output ports (right) to input ports (left).

const NODE_TYPES = ["input", "tokenizer", "embedding", "attention", "mlp",
		"normalization", "memory", "vision_encoder", "tool_router", "output"]
const NODE_LABELS = {
	"input": "Input", "tokenizer": "Tokenizer", "embedding": "Embeddings",
	"attention": "Attention", "mlp": "MLP block", "normalization": "Normalization",
	"memory": "Long-term memory", "vision_encoder": "Vision encoder",
	"tool_router": "Tool router", "output": "Output"
}
const MAX_NODES = 24
const MAX_CONNECTIONS = 48

static func default_graph():
	var nodes = [
		{"id": "input", "type": "input", "x": 18.0, "y": 104.0},
		{"id": "tokenizer", "type": "tokenizer", "x": 180.0, "y": 36.0},
		{"id": "embedding", "type": "embedding", "x": 180.0, "y": 176.0},
		{"id": "attention", "type": "attention", "x": 342.0, "y": 36.0},
		{"id": "mlp", "type": "mlp", "x": 342.0, "y": 176.0},
		{"id": "normalization", "type": "normalization", "x": 504.0, "y": 104.0},
		{"id": "output", "type": "output", "x": 666.0, "y": 104.0}
	]
	var connections = [
		{"from": "input", "to": "tokenizer"},
		{"from": "input", "to": "embedding"},
		{"from": "tokenizer", "to": "attention"},
		{"from": "embedding", "to": "mlp"},
		{"from": "attention", "to": "normalization"},
		{"from": "mlp", "to": "normalization"},
		{"from": "normalization", "to": "output"}
	]
	return {"nodes": nodes, "connections": connections, "next_id": 1}

static func validate_graph(graph):
	if typeof(graph) != TYPE_DICTIONARY:
		return false
	var nodes = graph.get("nodes", null)
	var connections = graph.get("connections", null)
	if typeof(nodes) != TYPE_ARRAY or typeof(connections) != TYPE_ARRAY:
		return false
	if nodes.size() < 2 or nodes.size() > MAX_NODES or connections.size() > MAX_CONNECTIONS:
		return false
	var next_id = graph.get("next_id", 1)
	if not (typeof(next_id) in [TYPE_INT, TYPE_REAL]) or next_id < 1 or next_id > 1000000 or next_id != floor(next_id):
		return false
	var ids = {}
	var inputs = 0
	var outputs = 0
	for node in nodes:
		if typeof(node) != TYPE_DICTIONARY:
			return false
		var id = node.get("id", null)
		var kind = node.get("type", null)
		if typeof(id) != TYPE_STRING or id.empty() or ids.has(id):
			return false
		if typeof(kind) != TYPE_STRING or not kind in NODE_TYPES:
			return false
		for key in ["x", "y"]:
			var pos = node.get(key, null)
			if not (typeof(pos) in [TYPE_INT, TYPE_REAL]) or pos < 0 or pos > 3000:
				return false
		ids[id] = kind
		if kind == "input":
			inputs += 1
		elif kind == "output":
			outputs += 1
	if inputs != 1 or outputs != 1:
		return false
	var edges = {}
	for edge in connections:
		if typeof(edge) != TYPE_DICTIONARY:
			return false
		var from_id = edge.get("from", "")
		var to_id = edge.get("to", "")
		if typeof(from_id) != TYPE_STRING or typeof(to_id) != TYPE_STRING:
			return false
		if not ids.has(from_id) or not ids.has(to_id) or from_id == to_id:
			return false
		if ids[from_id] == "output" or ids[to_id] == "input":
			return false
		var edge_key = from_id + "->" + to_id
		if edges.has(edge_key):
			return false
		edges[edge_key] = true
	if _has_cycle(nodes, connections):
		return false
	return true

static func _has_cycle(nodes, connections):
	var visiting = {}
	var visited = {}
	for node in nodes:
		if _visit_cycle(node.id, connections, visiting, visited):
			return true
	return false

static func _visit_cycle(id, connections, visiting, visited):
	if visited.has(id):
		return false
	if visiting.has(id):
		return true
	visiting[id] = true
	for edge in connections:
		if edge.from == id and _visit_cycle(edge.to, connections, visiting, visited):
			return true
	visiting.erase(id)
	visited[id] = true
	return false

static func node_by_id(graph, id):
	for node in graph.nodes:
		if node.id == id:
			return node
	return null

static func add_node(graph, kind):
	if not validate_graph(graph) or not kind in NODE_TYPES or kind in ["input", "output"]:
		return {"error": "Choose a valid model component."}
	if graph.nodes.size() >= MAX_NODES:
		return {"error": "This model has reached the component limit."}
	var result = graph.duplicate(true)
	var index = result.nodes.size() - 2
	var next_id = int(result.get("next_id", 1))
	var id = "block_%d" % next_id
	while node_by_id(result, id) != null:
		next_id += 1
		id = "block_%d" % next_id
	result.next_id = next_id + 1
	result.nodes.append({"id": id, "type": kind,
			"x": 18.0 + float(index % 4) * 162.0,
			"y": 280.0 + float(int(index / 4)) * 120.0})
	return {"graph": result, "id": id, "error": ""}

static func remove_node(graph, id):
	if not validate_graph(graph):
		return {"error": "The model graph is invalid."}
	var node = node_by_id(graph, id)
	if node == null or node.type in ["input", "output"]:
		return {"error": "Input and output blocks cannot be removed."}
	var result = graph.duplicate(true)
	var kept = []
	for item in result.nodes:
		if item.id != id:
			kept.append(item)
	result.nodes = kept
	var edges = []
	for edge in result.connections:
		if edge.from != id and edge.to != id:
			edges.append(edge)
	result.connections = edges
	return {"graph": result, "error": ""}

static func connect_nodes(graph, from_id, to_id):
	if not validate_graph(graph):
		return {"error": "The model graph is invalid."}
	var source = node_by_id(graph, from_id)
	var target = node_by_id(graph, to_id)
	if source == null or target == null:
		return {"error": "Choose two existing components."}
	if source.type == "output" or target.type == "input":
		return {"error": "Connect from a right-side output to a left-side input."}
	if from_id == to_id:
		return {"error": "A component cannot connect to itself."}
	for edge in graph.connections:
		if edge.from == from_id and edge.to == to_id:
			return {"error": "Those components are already connected."}
	if _reachable(graph, to_id, from_id):
		return {"error": "That wire would create a feedback loop."}
	if graph.connections.size() >= MAX_CONNECTIONS:
		return {"error": "This model has reached the wire limit."}
	var result = graph.duplicate(true)
	result.connections.append({"from": from_id, "to": to_id})
	return {"graph": result, "error": ""}

static func _reachable(graph, start, target):
	var queue = [start]
	var seen = {}
	while not queue.empty():
		var current = queue.pop_front()
		if current == target:
			return true
		if seen.has(current):
			continue
		seen[current] = true
		for edge in graph.connections:
			if edge.from == current:
				queue.append(edge.to)
	return false

static func is_buildable(graph):
	if not validate_graph(graph):
		return false
	var input_id = ""
	var output_id = ""
	for node in graph.nodes:
		if node.type == "input":
			input_id = node.id
		elif node.type == "output":
			output_id = node.id
	if not _reachable(graph, input_id, output_id):
		return false
	for node in graph.nodes:
		if not _reachable(graph, input_id, node.id) or not _reachable(graph, node.id, output_id):
			return false
	return true

static func metrics(graph):
	var counts = {}
	for kind in NODE_TYPES:
		counts[kind] = 0
	if typeof(graph) == TYPE_DICTIONARY and typeof(graph.get("nodes")) == TYPE_ARRAY:
		for node in graph.nodes:
			if typeof(node) == TYPE_DICTIONARY and counts.has(node.get("type", "")):
				counts[node.type] += 1
	var nodes = graph.nodes.size() if typeof(graph) == TYPE_DICTIONARY and typeof(graph.get("nodes")) == TYPE_ARRAY else 0
	var types_used = 0
	for kind in NODE_TYPES:
		if counts[kind] > 0:
			types_used += 1
	var compute = 1.0 + max(0, nodes - 7) * 0.07 + max(0, counts.attention - 1) * 0.08 \
			+ counts.vision_encoder * 0.10 + counts.memory * 0.05 + counts.tool_router * 0.04
	var bonuses = {"coding": counts.mlp * 2 + counts.tool_router * 3,
		"debugging": counts.normalization * 2, "reasoning": counts.attention * 3,
		"mathematics": counts.mlp * 2, "language": counts.tokenizer * 2 + counts.attention,
		"knowledge": counts.embedding * 2 + counts.memory * 4,
		"creativity": counts.attention + counts.vision_encoder * 2,
		"vision": counts.vision_encoder * 5,
		"instruction_following": counts.tool_router * 3 + counts.output}
	return {"node_count": nodes, "connection_count": graph.connections.size() if typeof(graph) == TYPE_DICTIONARY and typeof(graph.get("connections")) == TYPE_ARRAY else 0,
			"compute_factor": compute, "quality_bonus": min(8.0, max(0, types_used - 5) * 0.8 + (1.0 if is_buildable(graph) else -2.0)),
			"capability_bonus": bonuses, "connected": is_buildable(graph)}
