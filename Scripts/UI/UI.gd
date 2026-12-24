extends Reference
# Shared theme and widget helpers.

const BG = Color("#2a2052")
const PANEL = Color("#3b2e6e")
const LINE = Color("#6656a8")
const TEXT = Color("#f6f3ff")
const MUTED = Color("#c3b8e8")
const ACCENT = Color("#a58bff")
const GOOD = Color("#6ee7ab")
const BAD = Color("#ff8a94")
const HEADING = Color("#ffffff")
const SUBTLE = Color("#d2c9eb")
const CARD_BG = Color("#443674")

static func font(size, bold = false):
	var f = DynamicFont.new()
	f.font_data = load("res://Assets/Fonts/DejaVuSans%s.ttf" % ("-Bold" if bold else ""))
	f.size = size
	f.use_filter = true
	f.use_mipmaps = true
	f.font_data = load("res://Assets/Fonts/DejaVuSans-Bold.ttf") if bold else load("res://Assets/Fonts/DejaVuSans.ttf")
	return f

static func box(color, border = null, padding = 14):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(10)
	if border != null:
		s.border_color = border
		s.set_border_width_all(1)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding * 0.6
	s.content_margin_bottom = padding * 0.6
	return s

static func theme():
	var t = Theme.new()
	t.default_font = font(16)
	t.set_font("font", "Label", font(16))
	t.set_font("font", "Button", font(15, true))
	t.set_font("font", "OptionButton", font(15, true))
	t.set_font("font", "LineEdit", font(15))
	t.set_font("font", "SpinBox", font(15))
	t.set_color("font_color", "Label", TEXT)
	for kind in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_color_hover", kind, Color.white)
		t.set_color("font_color_pressed", kind, Color.white)
		t.set_color("font_color_disabled", kind, Color("#8a80b0"))
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(Color("#53429a"), LINE))
		t.set_stylebox("hover", kind, box(Color("#6650b8"), ACCENT))
		t.set_stylebox("pressed", kind, box(Color("#7a5ce0"), ACCENT))
		t.set_stylebox("disabled", kind, box(Color("#342960"), LINE))
		t.set_stylebox("focus", kind, box(Color(0, 0, 0, 0), ACCENT))
	t.set_stylebox("normal", "LineEdit", box(BG, LINE))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), ACCENT))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(CARD_BG, Color("#7967b4"), 18))
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_color", "SpinBox", TEXT)
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_stylebox("bg", "ProgressBar", box(BG, LINE, 0))
	t.set_stylebox("fg", "ProgressBar", box(ACCENT, null, 0))
	return t

static func label(text, size = 0, color = null, bold = false):
	var l = Label.new()
	l.text = text
	l.add_color_override("font_color", HEADING)
	if size > 0:
		l.add_font_override("font", font(size, bold))
	if color != null:
		l.add_color_override("font_color", color)
	return l

static func note(text):
	var l = label(text, 14, SUBTLE)
	l.autowrap = true
	l.rect_min_size.x = 240
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text, target, method, args = []):
	var b = Button.new()
	b.text = text
	b.rect_min_size = Vector2(0, 40)
	b.add_font_override("font", font(15, true))
	b.connect("pressed", target, method, args)
	return b

static func vbox(parent, gap = 10):
	var v = VBoxContainer.new()
	v.add_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

static func hbox(parent, gap = 10):
	var h = HBoxContainer.new()
	h.add_constant_override("separation", gap)
	parent.add_child(h)
	return h

static func card(parent, title):
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v = vbox(panel)
	v.add_child(label(title.to_upper(), 13, SUBTLE, true))
	return v

# Centered card on the window background, used by the menu screens.
static func screen(root, title, subtitle):
	root.theme = theme()
	var center = CenterContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(center)
	var panel = PanelContainer.new()
	panel.rect_min_size.x = 440
	center.add_child(panel)
	var v = vbox(panel, 12)
	v.add_child(label(title, 34, null, true))
	v.add_child(note(subtitle))
	return v

static func money(value):
	var digits = str(int(abs(value)))
	var i = digits.length() - 3
	while i > 0:
		digits = digits.insert(i, ",")
		i -= 3
	return ("-$" if value < 0 else "$") + digits

static func grid(parent, columns):
	var g = GridContainer.new()
	g.columns = columns
	g.add_constant_override("hseparation", 8)
	g.add_constant_override("vseparation", 8)
	parent.add_child(g)
	return g

static func toggle(text, target, method, args, on):
	var b = button(text, target, method, args)
	b.toggle_mode = true
	b.pressed = on
	return b

# A button that runs a game command through Game.run().
static func command(text, game, name, args, disabled = false):
	var b = button(text, game, "run", [name, args])
	b.disabled = disabled or game.company.insolvent
	return b

static func tabs(parent, game, property, names):
	var h = hbox(parent, 8)
	for n in names:
		h.add_child(toggle(n, game, "set_view", [property, n], game.get(property) == n))

static func stat(row, title, value):
	card(row, title).add_child(label(value, 24, null, true))

static func clipped(text):
	var l = label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	return l

static func line(parent, left, right, color = null):
	var h = hbox(parent)
	h.add_child(clipped(left))
	h.add_child(label(right, 0, color))
