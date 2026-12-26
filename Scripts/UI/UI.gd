extends Reference
# One appearance system shared by every screen and game page.

const THEME_IDS = ["midnight", "graphite", "forest", "ocean", "ember", "light", "violet"]
const THEME_NAMES = ["Midnight", "Graphite", "Forest", "Ocean", "Ember", "Light", "Classic Violet"]

static func palette():
	var themes = {
		"midnight": {
			"BG": Color("#111a22"), "BG_TOP": Color("#101923"), "BG_BOTTOM": Color("#1c2a35"),
			"PANEL": Color("#202d37"), "PANEL_LIGHT": Color("#2a3b47"), "CARD_BG": Color("#263641"),
			"LINE": Color("#415866"), "TEXT": Color("#e8f0f3"), "MUTED": Color("#9fb2bc"),
			"ACCENT": Color("#58d5c2"), "GOOD": Color("#71d6a1"), "BAD": Color("#ff7885"),
			"HEADING": Color("#f7fbfc"), "SUBTLE": Color("#b7c8cf"),
			"BUTTON": Color("#2a424d"), "BUTTON_HOVER": Color("#385b65"),
			"BUTTON_PRESSED": Color("#1b6e6b"), "BUTTON_DISABLED": Color("#29343b"),
			"TOPBAR": Color("#172833")
		},
		"graphite": {
			"BG": Color("#171b21"), "BG_TOP": Color("#171b21"), "BG_BOTTOM": Color("#252d36"),
			"PANEL": Color("#252d36"), "PANEL_LIGHT": Color("#303b46"), "CARD_BG": Color("#2b3540"),
			"LINE": Color("#4b5965"), "TEXT": Color("#edf0f2"), "MUTED": Color("#aab4bc"),
			"ACCENT": Color("#e1ad61"), "GOOD": Color("#80c99c"), "BAD": Color("#ef7c7c"),
			"HEADING": Color("#ffffff"), "SUBTLE": Color("#c4cbd0"),
			"BUTTON": Color("#39434d"), "BUTTON_HOVER": Color("#4b5863"),
			"BUTTON_PRESSED": Color("#685638"), "BUTTON_DISABLED": Color("#30363c"),
			"TOPBAR": Color("#202830")
		},
		"forest": {
			"BG": Color("#122019"), "BG_TOP": Color("#122019"), "BG_BOTTOM": Color("#20352a"),
			"PANEL": Color("#203329"), "PANEL_LIGHT": Color("#2b4436"), "CARD_BG": Color("#263d30"),
			"LINE": Color("#466653"), "TEXT": Color("#e8f1e9"), "MUTED": Color("#a9c0ae"),
			"ACCENT": Color("#9bd17d"), "GOOD": Color("#88d5a0"), "BAD": Color("#f1847e"),
			"HEADING": Color("#f7fff7"), "SUBTLE": Color("#c5d8c8"),
			"BUTTON": Color("#304b39"), "BUTTON_HOVER": Color("#406449"),
			"BUTTON_PRESSED": Color("#527b4d"), "BUTTON_DISABLED": Color("#2d3b32"),
			"TOPBAR": Color("#1a2b21")
		},
		"ocean": {
			"BG": Color("#101d2c"), "BG_TOP": Color("#101d2c"), "BG_BOTTOM": Color("#1c3550"),
			"PANEL": Color("#1b3044"), "PANEL_LIGHT": Color("#25415a"), "CARD_BG": Color("#21394f"),
			"LINE": Color("#3c607c"), "TEXT": Color("#e8f2fa"), "MUTED": Color("#a3bbce"),
			"ACCENT": Color("#69b9ff"), "GOOD": Color("#74d5ae"), "BAD": Color("#ff8797"),
			"HEADING": Color("#f6fbff"), "SUBTLE": Color("#c0d4e4"),
			"BUTTON": Color("#29465f"), "BUTTON_HOVER": Color("#356080"),
			"BUTTON_PRESSED": Color("#245c8b"), "BUTTON_DISABLED": Color("#273746"),
			"TOPBAR": Color("#172b40")
		},
		"ember": {
			"BG": Color("#241916"), "BG_TOP": Color("#241916"), "BG_BOTTOM": Color("#3d2820"),
			"PANEL": Color("#382821"), "PANEL_LIGHT": Color("#4a342a"), "CARD_BG": Color("#402e25"),
			"LINE": Color("#725044"), "TEXT": Color("#f5ece6"), "MUTED": Color("#c9afa1"),
			"ACCENT": Color("#f0a16c"), "GOOD": Color("#9bd09b"), "BAD": Color("#f27e76"),
			"HEADING": Color("#fff9f5"), "SUBTLE": Color("#ddc7ba"),
			"BUTTON": Color("#553a2c"), "BUTTON_HOVER": Color("#704b36"),
			"BUTTON_PRESSED": Color("#8a4f31"), "BUTTON_DISABLED": Color("#44332c"),
			"TOPBAR": Color("#30211c")
		},
		"light": {
			"BG": Color("#dce5e9"), "BG_TOP": Color("#eaf0f2"), "BG_BOTTOM": Color("#cedbe0"),
			"PANEL": Color("#ffffff"), "PANEL_LIGHT": Color("#f1f5f6"), "CARD_BG": Color("#f8fbfc"),
			"LINE": Color("#b9c8ce"), "TEXT": Color("#263943"), "MUTED": Color("#617985"),
			"ACCENT": Color("#197c9e"), "GOOD": Color("#238454"), "BAD": Color("#c34e58"),
			"HEADING": Color("#1d303a"), "SUBTLE": Color("#536c77"),
			"BUTTON": Color("#e6eef1"), "BUTTON_HOVER": Color("#d5e5ea"),
			"BUTTON_PRESSED": Color("#c4e1e8"), "BUTTON_DISABLED": Color("#e5e9eb"),
			"TOPBAR": Color("#203d4b")
		},
		"violet": {
			"BG": Color("#2a2052"), "BG_TOP": Color("#57469c"), "BG_BOTTOM": Color("#8b6cb8"),
			"PANEL": Color("#3b2e6e"), "PANEL_LIGHT": Color("#53429a"), "CARD_BG": Color("#443674"),
			"LINE": Color("#6656a8"), "TEXT": Color("#f6f3ff"), "MUTED": Color("#c3b8e8"),
			"ACCENT": Color("#a58bff"), "GOOD": Color("#6ee7ab"), "BAD": Color("#ff8a94"),
			"HEADING": Color("#ffffff"), "SUBTLE": Color("#d2c9eb"),
			"BUTTON": Color("#53429a"), "BUTTON_HOVER": Color("#6650b8"),
			"BUTTON_PRESSED": Color("#7a5ce0"), "BUTTON_DISABLED": Color("#342960"),
			"TOPBAR": Color("#7a5ce0")
		}
	}
	var selected = "midnight"
	var main_loop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var manager = main_loop.root.get_node_or_null("GameManager")
		if manager != null and manager.ui_theme in THEME_IDS:
			selected = manager.ui_theme
	return themes[selected]

static func color(key):
	var colors = palette()
	return colors.get(key, colors["TEXT"])

static func font(size, bold = false):
	var f = DynamicFont.new()
	var poppins_path = "res://Assets/Fonts/Poppins-%s.ttf" % ("SemiBold" if bold else "Regular")
	var poppins = load(poppins_path)
	var fallback_path = "res://Assets/Fonts/DejaVuSans%s.ttf" % ("-Bold" if bold else "")
	var fallback = load(fallback_path)
	if poppins != null:
		f.font_data = poppins
		if fallback != null:
			f.add_fallback(fallback)
	elif fallback != null:
		f.font_data = fallback
	f.size = size
	f.use_filter = true
	f.use_mipmaps = true
	return f

static func box(color_value, border = null, padding = 14, radius = 10, shadow = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = color_value
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = Color(0.05, 0.02, 0.18, 0.28)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow / 2)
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
	var p = palette()
	var t = Theme.new()
	t.default_font = font(16)
	for kind in ["Label", "Button", "OptionButton", "CheckBox", "LineEdit", "SpinBox", "PopupMenu", "TextEdit"]:
		t.set_font("font", kind, font(16, kind == "Button" or kind == "OptionButton"))
	for kind in ["Label", "RichTextLabel"]:
		t.set_color("font_color", kind, p["TEXT"])
		t.set_color("font_color_disabled", kind, p["MUTED"])
	for kind in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", kind, p["TEXT"])
		t.set_color("font_color_hover", kind, p["HEADING"])
		t.set_color("font_color_pressed", kind, p["HEADING"])
		t.set_color("font_color_disabled", kind, p["MUTED"])
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(p["BUTTON"], p["LINE"], 12))
		t.set_stylebox("hover", kind, box(p["BUTTON_HOVER"], p["ACCENT"], 12))
		t.set_stylebox("pressed", kind, box(p["BUTTON_PRESSED"], p["ACCENT"], 12))
		t.set_stylebox("disabled", kind, box(p["BUTTON_DISABLED"], p["LINE"], 12))
		t.set_stylebox("focus", kind, box(Color(0, 0, 0, 0), p["ACCENT"], 12))
	t.set_stylebox("normal", "LineEdit", box(p["PANEL_LIGHT"], p["LINE"], 10))
	t.set_stylebox("focus", "LineEdit", box(p["PANEL_LIGHT"], p["ACCENT"], 10))
	t.set_color("font_color", "LineEdit", p["TEXT"])
	t.set_color("font_color", "SpinBox", p["TEXT"])
	t.set_color("caret_color", "LineEdit", p["ACCENT"])
	t.set_color("selection_color", "LineEdit", p["ACCENT"])
	t.set_color("font_color", "PopupMenu", p["TEXT"])
	t.set_color("font_color_hover", "PopupMenu", p["HEADING"])
	t.set_stylebox("panel", "PopupMenu", box(p["PANEL"], p["LINE"], 8))
	t.set_stylebox("hover", "PopupMenu", box(p["BUTTON_HOVER"], p["ACCENT"], 6))
	t.set_stylebox("panel", "PanelContainer", box(p["CARD_BG"], p["LINE"], 16))
	t.set_stylebox("panel", "Panel", box(p["PANEL"], p["LINE"], 12))
	t.set_color("font_color", "CheckBox", p["TEXT"])
	t.set_color("font_color", "ProgressBar", p["TEXT"])
	t.set_stylebox("bg", "ProgressBar", box(p["PANEL_LIGHT"], p["LINE"], 0))
	t.set_stylebox("fg", "ProgressBar", box(p["ACCENT"], null, 0))
	for kind in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", kind, box(p["LINE"], null, 4))
		t.set_stylebox("grabber_area", kind, box(p["ACCENT"], null, 4))
		t.set_stylebox("grabber_area_highlight", kind, box(p["ACCENT"].lightened(0.14), null, 4))
	return t

static func background_texture():
	var gradient = Gradient.new()
	var p = palette()
	gradient.colors = PoolColorArray([p["BG_TOP"], p["BG_BOTTOM"]])
	var texture = GradientTexture.new()
	texture.gradient = gradient
	return texture

static func add_background(root):
	var background = TextureRect.new()
	background.name = "ThemeBackground"
	background.texture = background_texture()
	background.expand = true
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(background)
	root.move_child(background, 0)
	return background

static func update_background(background):
	if background != null:
		background.texture = background_texture()

static func apply_theme(root):
	root.theme = theme()
	var background = root.get_node_or_null("ThemeBackground")
	update_background(background)

static func screen(root, title, subtitle):
	root.theme = theme()
	add_background(root)
	var center = CenterContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(center)
	var panel = PanelContainer.new()
	panel.rect_min_size = Vector2(460, 0)
	center.add_child(panel)
	var v = vbox(panel, 14)
	v.add_child(label(title, 34, null, true))
	v.add_child(note(subtitle))
	return v

static func label(text_value, size = 0, color_value = null, bold = false):
	var l = Label.new()
	l.text = text_value
	l.add_color_override("font_color", color("HEADING"))
	if size > 0:
		l.add_font_override("font", font(size, bold))
	if color_value != null:
		l.add_color_override("font_color", color_value)
	return l

static func note(text_value):
	var l = label(text_value, 14, color("SUBTLE"))
	l.autowrap = true
	l.rect_min_size.x = 240
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text_value, target, method, args = []):
	var b = Button.new()
	b.text = text_value
	b.rect_min_size = Vector2(0, 42)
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
	v.add_child(label(title.to_upper(), 13, color("SUBTLE"), true))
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

static func toggle(text_value, target, method, args, on):
	var b = button(text_value, target, method, args)
	b.toggle_mode = true
	b.pressed = on
	return b

static func command(text_value, game, name, args, disabled = false):
	var b = button(text_value, game, "run", [name, args])
	b.disabled = disabled or game.company.insolvent
	return b

static func tabs(parent, game, property, names):
	var h = hbox(parent, 8)
	for n in names:
		h.add_child(toggle(n, game, "set_view", [property, n], game.get(property) == n))

static func stat(row, title, value):
	card(row, title).add_child(label(value, 24, null, true))

static func clipped(text_value):
	var l = label(text_value)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	return l

static func line(parent, left, right, color_value = null):
	var h = hbox(parent)
	h.add_child(clipped(left))
	h.add_child(label(right, 0, color_value))
