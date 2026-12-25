extends Control
# Interactive model network editor. Drag from a right port to a left port to wire blocks.

signal graph_changed(graph)

const UI = preload("res://Scripts/UI/UI.gd")
const Architecture = preload("res://Scripts/Products/ModelArchitecture.gd")
const NODE_SIZE = Vector2(144, 72)
const TOOLBAR_HEIGHT = 42.0

var graph = {}
var selected_node = ""
var connect_from = ""
var wire_dragging = false
var drag_node = ""
var drag_changed = false
var drag_offset = Vector2()
var mouse_position = Vector2()
var read_only = false
var status_label
var type_picker

func setup(value):
	graph = value.duplicate(true) if typeof(value) == TYPE_DICTIONARY else Architecture.default_graph()
	_update_size()
	update()

func set_read_only(value):
	read_only = value
	if type_picker != null:
		type_picker.disabled = value
		for child in get_children():
			_set_disabled(child, value)

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_size()
	var toolbar = HBoxContainer.new()
	toolbar.rect_position = Vector2(0, 0)
	toolbar.rect_size = Vector2(980, TOOLBAR_HEIGHT)
	toolbar.add_constant_override("separation", 8)
	add_child(toolbar)
	type_picker = OptionButton.new()
	for item in [
		["Tokenizer", "tokenizer"], ["Embeddings", "embedding"], ["Attention", "attention"],
		["MLP block", "mlp"], ["Normalization", "normalization"], ["Long-term memory", "memory"],
		["Vision encoder", "vision_encoder"], ["Tool router", "tool_router"]
	]:
		type_picker.add_item(item[0])
		type_picker.set_item_metadata(type_picker.get_item_count() - 1, item[1])
	toolbar.add_child(type_picker)
	var add_button = Button.new()
	add_button.text = "＋ Add block"
	add_button.connect("pressed", self, "_on_add")
	toolbar.add_child(add_button)
	var remove_button = Button.new()
	remove_button.text = "Remove selected"
	remove_button.connect("pressed", self, "_on_remove")
	toolbar.add_child(remove_button)
	status_label = Label.new()
	status_label.size_flags_horizontal = SIZE_EXPAND_FILL
	toolbar.add_child(status_label)
	set_read_only(read_only)
	_update_status()
	update()

func _set_disabled(node, value):
	if node is Button:
		node.disabled = value
	for child in node.get_children():
		_set_disabled(child, value)

func _on_add():
	if read_only:
		return
	var kind = type_picker.get_item_metadata(type_picker.selected)
	var result = Architecture.add_node(graph, kind)
	if result.error != "":
		_set_status(result.error)
		return
	graph = result.graph
	selected_node = result.id
	_changed()

func _on_remove():
	if read_only or selected_node == "":
		return
	var result = Architecture.remove_node(graph, selected_node)
	if result.error != "":
		_set_status(result.error)
		return
	graph = result.graph
	selected_node = ""
	_changed()

func _node_rect(node):
	return Rect2(Vector2(float(node.x), float(node.y)) + Vector2(0, TOOLBAR_HEIGHT + 4), NODE_SIZE)

func _find_port(position, output):
	for node in graph.nodes:
		var rect = _node_rect(node)
		var point = rect.position + Vector2(NODE_SIZE.x if output else 0, NODE_SIZE.y * 0.5)
		if point.distance_to(position) <= 13:
			return node.id
	return ""

func _draw():
	draw_rect(Rect2(Vector2(0, TOOLBAR_HEIGHT), Vector2(rect_size.x, max(0, rect_size.y - TOOLBAR_HEIGHT))), UI.color("BG"))
	var grid_color = UI.color("LINE")
	grid_color.a = 0.28
	for x in range(16, int(rect_size.x), 32):
		draw_line(Vector2(x, TOOLBAR_HEIGHT), Vector2(x, rect_size.y), grid_color, 1.0)
	for y in range(int(TOOLBAR_HEIGHT + 16), int(rect_size.y), 32):
		draw_line(Vector2(0, y), Vector2(rect_size.x, y), grid_color, 1.0)
	for edge in graph.get("connections", []):
		var source = null
		var target = null
		for node in graph.nodes:
			if node.id == edge.from:
				source = node
			if node.id == edge.to:
				target = node
		if source == null or target == null:
			continue
		var a = _node_rect(source).position + Vector2(NODE_SIZE.x, NODE_SIZE.y * 0.5)
		var b = _node_rect(target).position + Vector2(0, NODE_SIZE.y * 0.5)
		_draw_wire(a, b, UI.color("ACCENT"))
	if connect_from != "":
		var source = Architecture.node_by_id(graph, connect_from)
		if source != null:
			var a = _node_rect(source).position + Vector2(NODE_SIZE.x, NODE_SIZE.y * 0.5)
			_draw_wire(a, mouse_position, UI.color("GOOD"))
	for node in graph.nodes:
		var rect = _node_rect(node)
		var selected = node.id == selected_node
		var fill = UI.color("PANEL_LIGHT") if selected else UI.color("CARD_BG")
		draw_rect(rect, fill)
		var node_accent = UI.color("GOOD") if node.type in ["input", "embedding", "memory"] else UI.color("ACCENT")
		draw_rect(Rect2(rect.position, Vector2(NODE_SIZE.x, 5)), node_accent)
		draw_rect(rect, UI.color("ACCENT") if selected else UI.color("LINE"), false, 2.0)
		var title = Architecture.NODE_LABELS.get(node.type, node.type)
		draw_string(UI.font(12, true), rect.position + Vector2(9, 25), title, UI.color("TEXT"), NODE_SIZE.x - 18)
		draw_string(UI.font(10), rect.position + Vector2(9, 47), str(node.id), UI.color("MUTED"), NODE_SIZE.x - 18)
		if node.type != "input":
			draw_circle(rect.position + Vector2(0, NODE_SIZE.y * 0.5), 6, UI.color("ACCENT"))
		if node.type != "output":
			draw_circle(rect.position + Vector2(NODE_SIZE.x, NODE_SIZE.y * 0.5), 6, UI.color("ACCENT"))
	var report = Architecture.metrics(graph)
	var summary = "%d blocks  ·  %d wires  ·  compute ×%.2f" % [report.node_count, report.connection_count, report.compute_factor]
	draw_string(UI.font(11), Vector2(10, rect_size.y - 8), summary, UI.color("MUTED"))

func _draw_wire(a, b, color):
	var control_a = a + Vector2(max(32, (b.x - a.x) * 0.5), 0)
	var control_b = b - Vector2(max(32, (b.x - a.x) * 0.5), 0)
	var previous = a
	for i in range(1, 17):
		var t = float(i) / 16.0
		var inv = 1.0 - t
		var point = inv * inv * inv * a + 3.0 * inv * inv * t * control_a 				+ 3.0 * inv * t * t * control_b + t * t * t * b
		draw_line(previous, point, color, 2.5)
		previous = point
	var direction = (b - control_b).normalized()
	var side = Vector2(-direction.y, direction.x)
	draw_colored_polygon(PoolVector2Array([b, b - direction * 10.0 + side * 5.0,
			b - direction * 10.0 - side * 5.0]), color)

func _gui_input(event):
	if read_only:
		return
	if event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
		if event.pressed:
			if event.position.y < TOOLBAR_HEIGHT:
				return
			mouse_position = event.position
			var output_id = _find_port(event.position, true)
			var input_id = _find_port(event.position, false)
			if output_id != "":
				connect_from = output_id
				wire_dragging = true
				accept_event()
				update()
				return
			if input_id != "" and connect_from != "" and not wire_dragging:
				var result = Architecture.connect_nodes(graph, connect_from, input_id)
				connect_from = ""
				accept_event()
				if result.error == "":
					graph = result.graph
					_changed()
				else:
					_set_status(result.error)
				return
			if connect_from != "" and not wire_dragging:
				connect_from = ""
			for node in graph.nodes:
				var rect = _node_rect(node)
				if rect.has_point(event.position):
					selected_node = node.id
					drag_node = node.id
					drag_changed = false
					drag_offset = event.position - rect.position
					accept_event()
					update()
					return
			selected_node = ""
			update()
		else:
			if wire_dragging:
				var input_id = _find_port(event.position, false)
				var source_id = connect_from
				connect_from = ""
				wire_dragging = false
				accept_event()
				if input_id != "":
					var result = Architecture.connect_nodes(graph, source_id, input_id)
					if result.error == "":
						graph = result.graph
						_changed()
					else:
						_set_status(result.error)
				else:
					update()
			elif drag_node != "":
				var should_emit = drag_changed
				drag_node = ""
				drag_changed = false
				accept_event()
				if should_emit:
					_changed()
				else:
					update()
	elif event is InputEventMouseMotion:
		mouse_position = event.position
		if drag_node != "":
			for node in graph.nodes:
				if node.id == drag_node:
					node.x = clamp(event.position.x - drag_offset.x, 0.0, max(0.0, rect_size.x - NODE_SIZE.x))
					node.y = clamp(event.position.y - drag_offset.y - TOOLBAR_HEIGHT - 4, 0.0, 2800.0)
					drag_changed = true
					break
		update()

func _update_size():
	var max_y = 0.0
	for node in graph.get("nodes", []):
		max_y = max(max_y, float(node.get("y", 0.0)))
	rect_min_size = Vector2(980, max(360.0, max_y + TOOLBAR_HEIGHT + NODE_SIZE.y + 24.0))

func _changed():
	_update_size()
	_update_status()
	update()
	emit_signal("graph_changed", graph.duplicate(true))

func _set_status(message):
	if status_label != null:
		status_label.text = message

func _update_status():
	if status_label == null:
		return
	var report = Architecture.metrics(graph)
	status_label.text = "Connected network" if report.connected else "Connect every block from Input through to Output."

# Components the company has not researched cannot be added.
func lock(kinds):
	for i in type_picker.get_item_count():
		if type_picker.get_item_metadata(i) in kinds:
			type_picker.set_item_disabled(i, true)
			type_picker.set_item_text(i, type_picker.get_item_text(i) + " (research)")
	for i in type_picker.get_item_count():
		if not type_picker.is_item_disabled(i):
			type_picker.select(i)
			break
