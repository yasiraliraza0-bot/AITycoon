extends TextureRect
# The current office tier's picture on the game screen. Click it to open the floor plan.

signal clicked

const Tiers = preload("res://Scripts/Office/Tiers.gd")

var _path = ""

func _init():
	expand = true
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hint_tooltip = "Office details and upgrades"

# Cut-out versions of the tier pictures, so the background shows around the building.
static func image_path(tier):
	return "res://Assets/Offices/main/%s.webp" % tier.image

func setup(c, cfg):
	var path = image_path(Tiers.current(c, cfg))
	if path == _path:
		return
	_path = path
	texture = load(path) if ResourceLoader.exists(path) else null
	if texture == null:
		push_error("Office picture missing: " + path)

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
		emit_signal("clicked")
