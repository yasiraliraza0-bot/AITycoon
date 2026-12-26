extends Control
# Full-screen picture of the company's data centers, one at a time.

signal manage

const UI = preload("res://Scripts/UI/UI.gd")

var company
var hw
var index = 0
var picture
var title
var previous
var next

func _ready():
	var box = UI.vbox(self, 8)
	box.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	title = UI.label("", 19, null, true)
	title.align = Label.ALIGN_CENTER
	box.add_child(title)
	picture = TextureRect.new()
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(picture)
	var row = UI.hbox(box, 10)
	row.alignment = BoxContainer.ALIGN_CENTER
	previous = UI.button("Previous", self, "step", [-1])
	row.add_child(previous)
	row.add_child(UI.button("Build or expand", self, "emit_signal", ["manage"]))
	next = UI.button("Next", self, "step", [1])
	row.add_child(next)
	_refresh()

func setup(c, hardware):
	company = c
	hw = hardware
	_refresh()

func step(by):
	index += by
	_refresh()

func _refresh():
	if company == null or picture == null:
		return
	var count = company.data_centers.size()
	previous.visible = count > 1
	next.visible = count > 1
	var image = "cage"
	if count == 0:
		title.text = "You have no data center yet"
		picture.modulate = Color(1, 1, 1, 0.35)
	else:
		index = posmod(index, count)
		var dc = company.data_centers[index]
		var def = hw.data_centers[dc.model]
		image = def.images[int(dc.level)]
		title.text = "%s #%d, level %d" % [def.label, int(dc.id), int(dc.level) + 1]
		picture.modulate = Color.white
	var path = "res://Assets/DataCenters/main/%s.webp" % image
	picture.texture = load(path) if ResourceLoader.exists(path) else null
