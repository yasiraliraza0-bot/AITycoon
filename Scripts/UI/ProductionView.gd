extends Control
# Model studio: component palette, node canvas and live readouts. Sends commands to Pipeline.gd only.

signal changed
signal products

const UI = preload("res://Scripts/UI/UI.gd")
const Pipeline = preload("res://Scripts/Production/Pipeline.gd")
const PaletteItem = preload("res://Scripts/UI/PaletteItem.gd")
const KINDS = {"raw": 0, "clean": 1, "compute": 2, "model": 3}
const KIND_LABELS = {"raw": "Raw data", "clean": "Clean data", "compute": "Compute", "model": "Model"}
# Port colour and shape go together, so a match can be seen without relying on colour.
const KIND_COLORS = {"raw": Color("#f0a81e"), "clean": Color("#1fb6d4"), "compute": Color("#f2557a"), "model": Color("#2fbf7a")}
const KIND_SHAPES = {"raw": "circle", "clean": "square", "compute": "diamond", "model": "triangle"}
const CATEGORIES = [["Data", ["source", "cleaner"], "WARN"], ["Compute", ["gpu"], "BAD"],
	["Training", ["trainer"], "ACCENT"], ["Evaluation", ["evaluator"], "GOOD"]]
const SNAP = 20

var company
var tech
var skills_label
var bar # palette list
var cfg = Pipeline.config()
var graph
var readouts = {}
var message
var outputs = {} # node id -> Label showing today's output
var shapes = {}
var _fitted = false

func _ready():
	var box = UI.vbox(self, 10)
	box.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	var top = UI.hbox(box, 10)
	for entry in [["power", "AI power"], ["boost", "Product boost"], ["compute", "Compute used"], ["upkeep", "Daily upkeep"]]:
		var tile = PanelContainer.new()
		UI.skin(tile, "card")
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(tile)
		var v = UI.vbox(tile, -5)
		v.add_child(UI.ink(UI.label(entry[1], 11), "MUTED"))
		readouts[entry[0]] = UI.ink(UI.label("", 20, null, true), "HEADING")
		readouts[entry[0]].clip_text = true
		v.add_child(readouts[entry[0]])
	var open_products = UI.primary(UI.button("Products", self, "emit_signal", ["products"]))
	open_products.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(open_products)

	var body = UI.hbox(box, 10)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var side = PanelContainer.new()
	UI.skin(side, "panel")
	side.rect_min_size.x = 232
	body.add_child(side)
	var scroll = ScrollContainer.new()
	scroll.scroll_horizontal_enabled = false
	side.add_child(scroll)
	bar = UI.vbox(scroll, 5)

	var canvas = UI.vbox(body, 6)
	graph = GraphEdit.new()
	graph.size_flags_vertical = SIZE_EXPAND_FILL
	graph.right_disconnects = true
	graph.use_snap = true
	graph.snap_distance = SNAP
	graph.connect("connection_request", self, "_connect")
	graph.connect("disconnection_request", self, "_disconnect")
	graph.connect("_end_node_move", self, "_moved")
	graph.connect("draw", self, "_draw_dots")
	graph.connect("resized", self, "_fit")
	canvas.add_child(graph)
	graph.minimap_enabled = false
	graph.get_zoom_hbox().visible = false
	skills_label = UI.ink(UI.label("", 12), "SUBTLE")
	skills_label.clip_text = true
	canvas.add_child(skills_label)
	message = UI.ink(UI.label("Drag from a port on the right of a card to the same shape on another. Drag a wire off to remove it.", 12), "MUTED")
	message.clip_text = true
	canvas.add_child(message)
	_style_graph()

func _style_graph():
	graph.add_stylebox_override("bg", UI.named("canvas_board"))
	graph.add_color_override("grid_major", Color(0, 0, 0, 0))
	graph.add_color_override("grid_minor", Color(0, 0, 0, 0))

# Dot grid drawn above the background and below the cards; follows scrolling.
func _draw_dots():
	var dot = UI.alpha(UI.color("MUTED"), 0.32)
	var step = SNAP * graph.zoom
	var start = -Vector2(fposmod(graph.scroll_offset.x, step), fposmod(graph.scroll_offset.y, step))
	var x = start.x
	while x < graph.rect_size.x:
		var y = start.y
		while y < graph.rect_size.y:
			if x > 4 and y > 4 and x < graph.rect_size.x - 4 and y < graph.rect_size.y - 4:
				graph.draw_rect(Rect2(x - 1, y - 1, 2, 2), dot)
			y += step
		x += step

func setup(c, sim):
	company = c
	tech = sim.office.tech
	rebuild()
	if not _fitted:
		call_deferred("_fit")

# On first opening, zoom out just enough to show the whole chain.
func _fit():
	if _fitted or company == null or graph.rect_size.x < 300:
		return
	_fitted = true
	var right = 1150.0
	for n in company.pipeline.nodes:
		right = max(right, n.x + 210.0)
	graph.zoom = clamp((graph.rect_size.x - 30) / right, 0.75, 1.0)
	graph.set_deferred("scroll_offset", Vector2(-20, -20))

func apply_theme():
	_style_graph()
	if company != null and visible:
		rebuild()

# A white port icon; the graph tints it with the slot colour.
func _shape(name):
	if not shapes.has(name):
		var image = Image.new()
		image.create(14, 14, false, Image.FORMAT_RGBA8)
		image.lock()
		for x in 14:
			for y in 14:
				var hits = 0
				for sx in 3:
					for sy in 3:
						var p = Vector2(x + (sx + 0.5) / 3.0, y + (sy + 0.5) / 3.0) - Vector2(7, 7)
						var inside = false
						match name:
							"circle":
								inside = p.length() <= 6.0
							"square":
								inside = abs(p.x) <= 5.0 and abs(p.y) <= 5.0
							"diamond":
								inside = abs(p.x) + abs(p.y) <= 7.0
							"triangle":
								inside = p.x >= -5.0 and abs(p.y) <= (6.5 - p.x) * 0.58
						if inside:
							hits += 1
				image.set_pixel(x, y, Color(1, 1, 1, hits / 9.0))
		image.unlock()
		var texture = ImageTexture.new()
		texture.create_from_image(image, Texture.FLAG_FILTER)
		shapes[name] = texture
	return shapes[name]

func _category(role):
	for entry in CATEGORIES:
		if role in entry[1]:
			return entry
	return CATEGORIES[0]

# The palette, grouped by the job a component does.
func _shop():
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()
	for entry in CATEGORIES:
		var heading = UI.label(entry[0], 13, UI.color(entry[2]), true)
		bar.add_child(heading)
		for type in cfg.nodes:
			var def = cfg.nodes[type]
			if not def.role in entry[1]:
				continue
			var locked = Pipeline.locked_reason(company, tech, type)
			var item = PaletteItem.new()
			item.setup(def.label.replace(" intelligence", " AI"), entry[2], UI.money(def.cost), locked != "")
			item.connect("pressed", self, "_add", [type])
			item.disabled = locked != "" or company.insolvent
			if locked != "":
				item.hint_tooltip = "%s Unlocks from %d." % [locked, tech.techs[def.requires].release_year]
			else:
				item.hint_tooltip = "%s %s a day." % [def.note, UI.money(def.upkeep)]
			bar.add_child(item)

func rebuild():
	_shop()
	graph.clear_connections()
	for child in graph.get_children():
		if child is GraphNode:
			graph.remove_child(child)
			child.queue_free()
	outputs = {}
	var core = _node(Pipeline.CORE, "Your AI model", Vector2(940, 120), "GOOD")
	_row(core, "Trained model", "model", "")
	for n in company.pipeline.nodes:
		var def = cfg.nodes[n.type]
		var id = int(n.id)
		var node = _node(id, "%s  L%d" % [def.label.replace(" intelligence", " AI"), int(n.level)], Vector2(n.x, n.y), _category(def.role)[2])
		var inputs = def["in"]
		for i in max(1, inputs.size()):
			_row(node, KIND_LABELS[inputs[i]] if i < inputs.size() else "", inputs[i] if i < inputs.size() else "",
					def.out if i == 0 else "")
		outputs[id] = UI.label("", 12, UI.color("SUBTLE"))
		node.add_child(outputs[id])
		var actions = UI.hbox(node, 6)
		if int(n.level) < int(cfg.max_level):
			var upgrade = UI.primary(UI.button("Upgrade " + UI.money(Pipeline.upgrade_cost(company, id)), self, "_upgrade", [id]))
			upgrade.add_font_override("font", UI.font(12, true))
			upgrade.size_flags_horizontal = SIZE_EXPAND_FILL
			actions.add_child(upgrade)
		var sell = UI.button("Sell", self, "_sell", [id])
		sell.add_font_override("font", UI.font(12, true))
		actions.add_child(sell)
	for l in company.pipeline.links:
		var to = int(l[1])
		var port = 0
		if to != Pipeline.CORE:
			var kind = cfg.nodes[Pipeline.find(company, l[0]).type].out
			port = cfg.nodes[Pipeline.find(company, to).type]["in"].find(kind)
		graph.connect_node("n%d" % int(l[0]), 0, "n%d" % to, port)
	update_numbers()
	graph.set_deferred("scroll_offset", Vector2(-20, -20))

# A card with a coloured header band.
func _node(id, title, at, colour_key):
	var node = GraphNode.new()
	node.name = "n%d" % id
	node.title = title
	node.offset = at
	node.rect_min_size.x = 190
	node.add_stylebox_override("frame", UI.node_frame(UI.color(colour_key), false))
	node.add_stylebox_override("selectedframe", UI.node_frame(UI.color(colour_key), true))
	var header = UI.color(colour_key)
	var pale = header.r * 0.3 + header.g * 0.59 + header.b * 0.11 > 0.62
	node.add_color_override("title_color", Color("#14181f") if pale else Color.white)
	node.add_font_override("title_font", UI.font(13, true))
	node.add_constant_override("title_offset", 22)
	node.add_constant_override("separation", 4)
	node.add_constant_override("port_offset", 0)
	graph.add_child(node)
	return node

# One row of a card: an input port on the left and/or an output port on the right.
func _row(node, text, left, right):
	var label = UI.label(text if text != "" else KIND_LABELS.get(right, ""), 12, UI.color("TEXT"))
	node.add_child(label)
	var core = int(node.name.substr(1)) == Pipeline.CORE
	var slot = node.get_child_count() - 1
	if core:
		node.set_slot(slot, true, KINDS.model, KIND_COLORS.model, false, 0, Color.white, _shape("triangle"), null)
		return
	node.set_slot(slot, left != "", KINDS.get(left, 0), KIND_COLORS.get(left, Color.white),
			right != "", KINDS.get(right, 0), KIND_COLORS.get(right, Color.white),
			_shape(KIND_SHAPES[left]) if left != "" else null, _shape(KIND_SHAPES[right]) if right != "" else null)

# Numbers only, so a day passing never interrupts dragging.
func update_numbers():
	var f = Pipeline.flow(company)
	for id in outputs:
		outputs[id].text = "Output %.1f a day" % f.out.get(id, 0.0)
	readouts.power.text = "%d  (+%.1f a day)" % [int(company.pipeline.power), f.power]
	readouts.boost.text = "%d%%" % int(Pipeline.bonus(company) * 100)
	readouts.compute.text = str(int(ceil(f.compute)))
	readouts.upkeep.text = UI.money(Pipeline.upkeep(company))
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
	var at = [Vector2(20, 20), Vector2(260, 20), Vector2(260, 260), Vector2(500, 120), Vector2(720, 120)][column]
	var same = 0
	for n in company.pipeline.nodes:
		if cfg.nodes[n.type].role == cfg.nodes[type].role:
			same += 1
	at += Vector2(same * 20, same * 40)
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
