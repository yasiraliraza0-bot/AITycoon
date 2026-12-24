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

static func font(size, bold = false):
	var f = DynamicFont.new()
	f.font_data = load("res://Assets/Fonts/Poppins-%s.ttf" % ("SemiBold" if bold else "Regular"))
	# DejaVu covers any symbol or script that Poppins lacks, such as typed names.
	f.add_fallback(load("res://Assets/Fonts/DejaVuSans%s.ttf" % ("-Bold" if bold else "")))
	f.size = size
	f.use_filter = true
	return f

static func box(color, border = null, padding = 14, radius = 10, shadow = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if border != null:
		s.border_color = border
		s.set_border_width_all(1)
	if shadow > 0:
		s.shadow_color = Color(0.05, 0.02, 0.18, 0.35)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow / 2)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding * 0.5
	s.content_margin_bottom = padding * 0.5
	return s

static func theme():
	var t = Theme.new()
	t.default_font = font(14)
	t.set_color("font_color", "Label", TEXT)
	for kind in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_color_hover", kind, Color.white)
		t.set_color("font_color_pressed", kind, Color.white)
		t.set_color("font_color_disabled", kind, Color("#8a80b0"))
	for kind in ["Button", "OptionButton"]:
		t.set_font("font", kind, font(14, true))
		t.set_stylebox("normal", kind, box(Color("#5a48a6"), null, 16, 10, 3))
		t.set_stylebox("hover", kind, box(Color("#6e59c4"), ACCENT, 16, 10, 4))
		t.set_stylebox("pressed", kind, box(Color("#8b6cf0"), Color("#cbbcff"), 16, 10, 2))
		t.set_stylebox("disabled", kind, box(Color("#3a2e68"), null, 16))
		t.set_stylebox("focus", kind, box(Color(0, 0, 0, 0), ACCENT))
	t.set_stylebox("normal", "LineEdit", box(BG, LINE))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), ACCENT))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(1, 1, 1, 0.09), 18, 14, 5))
	t.set_stylebox("panel", "TooltipPanel", box(Color("#1f173f"), LINE, 10, 8, 4))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "PopupMenu", box(Color("#342960"), LINE, 8, 8, 4))
	t.set_stylebox("hover", "PopupMenu", box(Color("#6e59c4"), null, 8, 6))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_stylebox("bg", "ProgressBar", box(BG, null, 0, 6))
	t.set_stylebox("fg", "ProgressBar", box(ACCENT, null, 0, 6))
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.05), null, 4, 4))
	t.set_stylebox("grabber", "VScrollBar", box(Color("#7a66c8"), null, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, null, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, null, 4, 4))
	return t

static func label(text, size = 0, color = null, bold = false):
	var l = Label.new()
	l.text = text
	if size > 0:
		l.add_font_override("font", font(size, bold))
	if color != null:
		l.add_color_override("font_color", color)
	return l

static func note(text):
	var l = label(text, 0, MUTED)
	l.autowrap = true
	l.rect_min_size.x = 240
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text, target, method, args = []):
	var b = Button.new()
	b.text = text
	b.rect_min_size = Vector2(0, 36)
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
	v.add_child(label(title, 14, MUTED, true))
	return v

# Centered card on the window background, used by the menu screens.
static func backdrop():
	var gradient = Gradient.new()
	gradient.colors = PoolColorArray([Color("#3f2f86"), Color("#8b6cb8")])
	var texture = GradientTexture.new()
	texture.gradient = gradient
	var background = TextureRect.new()
	background.texture = texture
	background.expand = true
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return background

static func screen(root, title, subtitle):
	root.theme = theme()
	var background = backdrop()
	background.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(background)
	var center = CenterContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(center)
	var panel = PanelContainer.new()
	panel.rect_min_size.x = 440
	center.add_child(panel)
	var v = vbox(panel, 12)
	v.add_child(label(title, 30, null, true))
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
