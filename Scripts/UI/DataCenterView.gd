extends Control
# Full-bleed picture of the company's data centers, one at a time.

signal manage
signal build(model_id)

const UI = preload("res://Scripts/UI/UI.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

var company
var hw
var index = 0
var picture
var title
var previous
var next
var card_holder
var card
var build_button
var manage_button

func _ready():
	picture = TextureRect.new()
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	title = UI.ink(UI.label("", 19, null, true), "HEADING")
	title.align = Label.ALIGN_CENTER
	title.anchor_right = 1.0
	title.margin_top = 8
	add_child(title)
	card_holder = CenterContainer.new()
	card_holder.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_holder)
	var row = UI.hbox(self, 10)
	row.alignment = BoxContainer.ALIGN_CENTER
	row.anchor_top = 1.0
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.margin_top = -56
	row.margin_bottom = -10
	previous = UI.button("Previous", self, "step", [-1])
	row.add_child(previous)
	manage_button = UI.button("Build or expand", self, "emit_signal", ["manage"])
	row.add_child(manage_button)
	next = UI.button("Next", self, "step", [1])
	row.add_child(next)
	_refresh()

func setup(c, hardware):
	company = c
	hw = hardware
	_refresh()

func apply_theme():
	_refresh()

func step(by):
	index += by
	_refresh()

# The first site anyone can build.
func _starter():
	for model in hw.data_centers:
		if hw.data_centers[model].get("requires", "") == "":
			return model
	return hw.data_centers.keys()[0]

# A translucent blueprint of what tier 1 gives, with the button that builds it.
func _blueprint():
	if card != null:
		card_holder.remove_child(card)
		card.queue_free()
		card = null
	if company.data_centers.size() > 0:
		return
	var model = _starter()
	var def = hw.data_centers[model]
	var level = def.levels[0]
	card = PanelContainer.new()
	UI.skin(card, "float")
	card.rect_min_size.x = 420
	card_holder.add_child(card)
	var v = UI.vbox(card, 10)
	UI.badge(v, "Tier 1 blueprint")
	v.add_child(UI.label(def.label, 22, UI.color("HEADING"), true))
	var note = UI.note(def.note)
	note.rect_min_size.x = 370
	v.add_child(note)
	var stats = UI.grid(v, 3)
	for entry in [["Capacity", "%d racks" % int(level.racks)], ["Power", "%d kW" % int(level.power_w / 1000)],
			["Cooling", "%d kW" % int(level.cooling_w / 1000)], ["Build cost", UI.money(level.cost)],
			["Upkeep a day", UI.money(level.upkeep)], ["Reliability", "%.1f%%" % (level.reliability * 100.0)]]:
		var cell = UI.vbox(stats, -4)
		cell.rect_min_size.x = 120
		cell.add_child(UI.label(entry[0], 11, UI.color("MUTED")))
		cell.add_child(UI.label(entry[1], 17, UI.color("HEADING"), true))
	var reason = ""
	if not Infrastructure.available(def, company.day):
		reason = "%s is not available yet." % def.label
	elif company.finance.cash < int(level.cost):
		reason = "You need %s in cash." % UI.money(level.cost)
	elif company.insolvent:
		reason = "The company is out of cash."
	build_button = UI.primary(UI.button("Build Tier 1 for " + UI.money(level.cost), self, "emit_signal", ["build", model]))
	build_button.disabled = reason != ""
	v.add_child(build_button)
	if reason != "":
		v.add_child(UI.label(reason, 12, UI.color("BAD")))

func _refresh():
	if company == null or picture == null:
		return
	var count = company.data_centers.size()
	previous.visible = count > 1
	next.visible = count > 1
	manage_button.text = "Build or expand" if count > 0 else "Manage servers"
	var image = "cage"
	if count == 0:
		title.text = ""
		picture.modulate = Color(1, 1, 1, 0.45)
	else:
		index = posmod(index, count)
		var dc = company.data_centers[index]
		var def = hw.data_centers[dc.model]
		image = def.images[int(dc.level)]
		title.text = "%s #%d, level %d" % [def.label, int(dc.id), int(dc.level) + 1]
		picture.modulate = Color.white
	var path = "res://Assets/DataCenters/main/%s.webp" % image
	picture.texture = load(path) if ResourceLoader.exists(path) else null
	_blueprint()
