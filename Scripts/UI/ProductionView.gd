extends Control
# Node board for the production pipeline. Sends commands to Pipeline.gd only.

signal changed

const UI = preload("res://Scripts/UI/UI.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")
const KINDS = {"raw": 0, "clean": 1, "compute": 2, "model": 3}
const KIND_LABELS = {"raw": "Raw data", "clean": "Clean data", "compute": "Compute", "model": "Model"}
const KIND_COLORS = {"raw": Color("#f0b41e"), "clean": Color("#4cd3e8"), "compute": Color("#ff6f91"), "model": Color("#6ee7ab")}

var company
var tech
var skills_label
var bar
var cfg = Pipeline.config()
var graph
var summary
var message
var outputs = {} # node id -> Label showing today's output

func _ready():
	var box = UI.vbox(self, 8)
	box.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	summary = UI.label("", 16, null, true)
	box.add_child(summary)
	skills_label = UI.label("", 12, Color("#cfc3ff"))
	skills_label.autowrap = true
	box.add_child(skills_label)
	bar = UI.grid(box, 5)
	message = UI.label("Drag from a dot on the right of a node to a matching dot on the left of another. Drag a wire off to remove it.", 12, UI.color("MUTED"))
	message.clip_text = true
	box.add_child(message)
	graph = GraphEdit.new()
	graph.size_flags_vertical = SIZE_EXPAND_FILL
	graph.right_disconnects = true
	graph.add_stylebox_override("bg", UI.box(UI.color("BG"), UI.color("LINE"), 0))
	graph.connect("connection_request", self, "_connect")
	graph.connect("disconnection_request", self, "_disconnect")
	graph.connect("_end_node_move", self, "_moved")
	box.add_child(graph)
	graph.minimap_enabled = false
	graph.get_zoom_hbox().visible = false

func setup(c, sim):
	company = c
	tech = sim.office.tech
	rebuild()

# Buy buttons; locked ones say what to research.
func _shop():
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()
	for type in cfg.nodes:
		var def = cfg.nodes[type]
		var locked = Pipeline.locked_reason(company, tech, type)
		var price = UI.money(def.cost) if locked == "" else "Locked, %d" % tech.techs[def.requires].release_year
		var b = UI.button("%s%s  %s" % ["+ " if locked == "" else "", def.label.replace(" intelligence", " AI"), price], self, "_add", [type])
		b.disabled = locked != "" or company.insolvent
		b.hint_tooltip = locked if locked != "" else "%s %s a day." % [def.note, UI.money(def.upkeep)]
		b.add_font_override("font", UI.font(11, true))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.clip_text = true
		bar.add_child(b)

func rebuild():
	_shop()
	graph.clear_connections()
	for child in graph.get_children():
		if child is GraphNode:
			graph.remove_child(child)
			child.queue_free()
	outputs = {}
	var core = _node(Pipeline.CORE, "Your AI model", Vector2(940, 120))
	_row(core, "Trained model", "model", "")
	for n in company.pipeline.nodes:
		var def = cfg.nodes[n.type]
		var id = int(n.id)
		var node = _node(id, "%s  L%d" % [def.label, int(n.level)], Vector2(n.x, n.y))
		var inputs = def["in"]
		for i in max(1, inputs.size()):
			_row(node, KIND_LABELS[inputs[i]] if i < inputs.size() else "", inputs[i] if i < inputs.size() else "",
					def.out if i == 0 else "")
		outputs[id] = UI.label("", 11, UI.color("MUTED"))
		node.add_child(outputs[id])
		var actions = VBoxContainer.new()
		node.add_child(actions)
		if int(n.level) < int(cfg.max_level):
			actions.add_child(UI.button("Upgrade " + UI.money(Pipeline.upgrade_cost(company, id)), self, "_upgrade", [id]))
		actions.add_child(UI.button("Sell", self, "_sell", [id]))
	for l in company.pipeline.links:
		var to = int(l[1])
		var port = 0
		if to != Pipeline.CORE:
			var kind = cfg.nodes[Pipeline.find(company, l[0]).type].out
			port = cfg.nodes[Pipeline.find(company, to).type]["in"].find(kind)
		graph.connect_node("n%d" % int(l[0]), 0, "n%d" % to, port)
	update_numbers()
	graph.set_deferred("scroll_offset", Vector2())

func _node(id, title, at):
	var node = GraphNode.new()
	node.name = "n%d" % id
	node.title = title
	node.offset = at
	node.rect_min_size.x = 176
	node.add_stylebox_override("frame", _frame(UI.color("BUTTON"), UI.color("LINE")))
	node.add_stylebox_override("selectedframe", _frame(UI.color("BUTTON_HOVER"), UI.color("ACCENT")))
	node.add_color_override("title_color", Color.white)
	node.add_font_override("title_font", UI.font(14, true))
	node.add_constant_override("title_offset", 26)
	graph.add_child(node)
	return node

func _frame(color, border):
	var style = UI.box(color, border, 14)
	style.content_margin_top = 34
	style.content_margin_bottom = 10
	return style

# One row of a node: an input dot on the left and/or an output dot on the right.
func _row(node, text, left, right):
	var label = UI.label(text if text != "" else KIND_LABELS.get(right, ""), 12)
	node.add_child(label)
	node.set_slot(node.get_child_count() - 1,
			left != "", KINDS.get(left, 0), KIND_COLORS.get(left, Color.white),
			right != "" and int(node.name.substr(1)) != Pipeline.CORE, KINDS.get(right, 0), KIND_COLORS.get(right, Color.white))
	if int(node.name.substr(1)) == Pipeline.CORE:
		node.set_slot(node.get_child_count() - 1, true, KINDS.model, KIND_COLORS.model, false, 0, Color.white)

# Numbers only, so a day passing never interrupts dragging.
func update_numbers():
	var f = Pipeline.flow(company)
	for id in outputs:
		outputs[id].text = "Output %.1f a day" % f.out.get(id, 0.0)
	summary.text = "AI power %d  (+%.1f a day)   Product boost %d%%   Compute %d   Upkeep %s a day" % [
		int(company.pipeline.power), f.power, int(Pipeline.bonus(company) * 100), int(ceil(f.compute)), UI.money(Pipeline.upkeep(company))]
	var parts = []
	for type in cfg.nodes:
		var def = cfg.nodes[type]
		if def.has("domain") and company.pipeline.skills.get(def.domain, 0.0) > 0:
			parts.append("%s %d" % [def.label, int(company.pipeline.skills[def.domain])])
	skills_label.text = PoolStringArray(parts).join("    ") if not parts.empty() else "Research AI fields to unlock their intelligence trainers."

func _done(error):
	message.text = error if error != "" else "Done."
	rebuild()
	emit_signal("changed")

func _add(type):
	if company.insolvent:
		return
	var column = Pipeline.ORDER.find(cfg.nodes[type].role)
	# A column per step, so a new chain reads left to right; repeats are nudged.
	var at = [Vector2(20, 20), Vector2(250, 20), Vector2(250, 260), Vector2(480, 120), Vector2(710, 120)][column]
	var same = 0
	for n in company.pipeline.nodes:
		if cfg.nodes[n.type].role == cfg.nodes[type].role:
			same += 1
	at += Vector2(same * 24, same * 40)
	_done(Pipeline.add(company, tech, type, at.x, at.y))

func _upgrade(id):
	if not company.insolvent:
		_done(Pipeline.upgrade(company, id))

func _sell(id):
	if not company.insolvent:
		_done(Pipeline.sell(company, id))

func _connect(from, _from_port, to, _to_port):
	_done(Pipeline.link(company, int(from.substr(1)), int(to.substr(1))))

func _disconnect(from, _from_port, to, _to_port):
	_done(Pipeline.unlink(company, int(from.substr(1)), int(to.substr(1))))

func _moved():
	for n in company.pipeline.nodes:
		var node = graph.get_node_or_null("n%d" % int(n.id))
		if node != null:
			n.x = node.offset.x
			n.y = node.offset.y
