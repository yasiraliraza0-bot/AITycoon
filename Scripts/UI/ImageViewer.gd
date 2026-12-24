extends Control
# Full-screen picture viewer: wheel or buttons to zoom, drag to move, Esc to close.

const UI = preload("res://Scripts/UI/UI.gd")

var texture
var zoom = 1.0
var offset = Vector2()

func _ready():
	set_anchors_and_margins_preset(Control.PRESET_WIDE)
	rect_clip_content = true
	var bar = UI.hbox(self, 8)
	bar.rect_position = Vector2(16, 16)
	bar.add_child(UI.button("Close", self, "queue_free"))
	bar.add_child(UI.button("Zoom in", self, "zoom_by", [1.25]))
	bar.add_child(UI.button("Zoom out", self, "zoom_by", [0.8]))

func image_rect():
	var size = texture.get_size()
	var fit = min(rect_size.x / size.x, rect_size.y / size.y)
	size *= fit * zoom
	return Rect2((rect_size - size) / 2 + offset, size)

func zoom_by(factor):
	var old = zoom
	zoom = clamp(zoom * factor, 1.0, 4.0)
	offset *= zoom / old
	_pan(Vector2())

func _pan(delta):
	offset += delta
	var limit = (image_rect().size - rect_size) / 2
	offset.x = clamp(offset.x, -max(0, limit.x), max(0, limit.x))
	offset.y = clamp(offset.y, -max(0, limit.y), max(0, limit.y))
	update()

func _draw():
	draw_rect(Rect2(Vector2(), rect_size), UI.color("BG"))
	draw_texture_rect(texture, image_rect(), false)

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == BUTTON_WHEEL_UP:
			zoom_by(1.25)
		elif event.button_index == BUTTON_WHEEL_DOWN:
			zoom_by(0.8)
	elif event is InputEventMouseMotion and event.button_mask & BUTTON_MASK_LEFT:
		_pan(event.relative)

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		queue_free()
		get_tree().set_input_as_handled()
