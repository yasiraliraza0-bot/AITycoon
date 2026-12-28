extends Reference
# One appearance system shared by every screen and game page.

const THEME_IDS = ["midnight", "graphite", "forest", "ocean", "ember", "light", "violet"]
const THEME_NAMES = ["Midnight", "Graphite", "Forest", "Ocean", "Ember", "Light", "Classic Violet"]

static func palette():
	var themes = {
		"midnight": {
			"BG": Color("#131925"),
			"BG_TOP": Color("#182133"),
			"BG_BOTTOM": Color("#10151f"),
			"PANEL": Color("#1c2535"),
			"PANEL_LIGHT": Color("#141c29"),
			"CARD_BG": Color("#263147"),
			"LINE": Color("#3a4a69"),
			"TEXT": Color("#e9eefb"),
			"MUTED": Color("#93a3c0"),
			"ACCENT": Color("#4d8dff"),
			"GOOD": Color("#3ecf8e"),
			"BAD": Color("#ff6b72"),
			"HEADING": Color("#ffffff"),
			"SUBTLE": Color("#bac6de"),
			"BUTTON": Color("#34425f"),
			"BUTTON_HOVER": Color("#405276"),
			"BUTTON_PRESSED": Color("#2f5fb8"),
			"BUTTON_DISABLED": Color("#212a3b"),
			"TOPBAR": Color("#1c2535")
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
			"BG": Color("#dbe4f2"),
			"BG_TOP": Color("#e8effa"),
			"BG_BOTTOM": Color("#cfdaec"),
			"PANEL": Color("#f3f6fc"),
			"PANEL_LIGHT": Color("#e4ebf7"),
			"CARD_BG": Color("#ffffff"),
			"LINE": Color("#c3d0e5"),
			"TEXT": Color("#22304a"),
			"MUTED": Color("#64748f"),
			"ACCENT": Color("#2f6bff"),
			"GOOD": Color("#12885a"),
			"BAD": Color("#d63b48"),
			"HEADING": Color("#16223a"),
			"SUBTLE": Color("#4b5a76"),
			"BUTTON": Color("#e9eefa"),
			"BUTTON_HOVER": Color("#dce6fb"),
			"BUTTON_PRESSED": Color("#cbdbff"),
			"BUTTON_DISABLED": Color("#e7ebf2"),
			"TOPBAR": Color("#ffffff")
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
	var colors = themes[selected]
	# Shared semantic colours derived for every theme.
	var light = selected == "light"
	colors["WARN"] = Color("#b97400") if light else Color("#f5b942")
	var accent = colors["ACCENT"]
	var bright = accent.r * 0.3 + accent.g * 0.59 + accent.b * 0.11 > 0.62
	colors["ON_ACCENT"] = Color("#14181f") if bright else Color.white
	colors["SHADOW"] = Color(0.10, 0.16, 0.30, 0.16) if light else Color(0, 0, 0, 0.34)
	return colors

static func color(key):
	var colors = palette()
	return colors.get(key, colors["TEXT"])

# Fonts and the theme are built once and reused.
static func _cache():
	# Held by the GameManager node, so resources are freed before the engine shuts down.
	var main_loop = Engine.get_main_loop()
	var manager = main_loop.root.get_node_or_null("GameManager") if main_loop is SceneTree else null
	if manager == null:
		return {"fonts": {}, "themes": {}}
	if not manager.has_meta("ui_cache"):
		manager.set_meta("ui_cache", {"fonts": {}, "themes": {}})
	return manager.get_meta("ui_cache")

static func font(size, bold = false):
	var cache = _cache()
	var key = "%d%s" % [size, "b" if bold else ""]
	if cache.fonts.has(key):
		return cache.fonts[key]
	var f = DynamicFont.new()
	var poppins = load("res://Assets/Fonts/Poppins-%s.ttf" % ("SemiBold" if bold else "Regular"))
	var fallback = load("res://Assets/Fonts/DejaVuSans%s.ttf" % ("-Bold" if bold else ""))
	if poppins != null:
		f.font_data = poppins
		if fallback != null:
			f.add_fallback(fallback)
	elif fallback != null:
		f.font_data = fallback
	f.size = size
	f.use_filter = true
	f.use_mipmaps = true
	cache.fonts[key] = f
	return f

static func alpha(c, a):
	return Color(c.r, c.g, c.b, a)

static func box(color_value, border = null, padding = 14, radius = 10, shadow = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = color_value
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = color("SHADOW")
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow / 3)
	if border != null:
		s.border_color = border
		s.set_border_width_all(1)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding * 0.6
	s.content_margin_bottom = padding * 0.6
	return s

# A key-like button face with a darker lip underneath. Pressing sinks it.
static func tactile(face, lip_height = 3, pad = 14, radius = 11, down = false):
	var s = StyleBoxFlat.new()
	s.bg_color = face
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	var lip = 1 if down and lip_height > 0 else lip_height
	s.border_width_bottom = lip
	s.border_color = face.darkened(0.22)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = 7 + (lip_height - lip)
	s.content_margin_bottom = 7 + lip
	return s

static func _ring(colour, radius = 11, width = 2):
	var s = box(Color(0, 0, 0, 0), null, 0, radius)
	s.draw_center = false
	s.border_color = colour
	s.set_border_width_all(width)
	return s

static func _button_set(t, kind, styles):
	for state in styles:
		t.set_stylebox(state, kind, styles[state])

# The single Theme resource. Named variants live under the "Tycoon" type.
static func theme():
	var p = palette()
	var key = str(p.hash())
	var cache = _cache()
	if cache.themes.has(key):
		return cache.themes[key]
	var t = Theme.new()
	cache.themes[key] = t
	t.default_font = font(15)
	for kind in ["Label", "CheckBox", "LineEdit", "SpinBox", "PopupMenu", "TextEdit"]:
		t.set_font("font", kind, font(15))
	for kind in ["Button", "OptionButton"]:
		t.set_font("font", kind, font(14, true))
	for kind in ["Label", "RichTextLabel"]:
		t.set_color("font_color", kind, p.TEXT)
		t.set_color("font_color_disabled", kind, p.MUTED)
	for kind in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", kind, p.TEXT)
		t.set_color("font_color_hover", kind, p.HEADING)
		t.set_color("font_color_pressed", kind, p.HEADING)
		t.set_color("font_color_disabled", kind, alpha(p.MUTED, 0.75))
	var secondary = {"normal": tactile(p.BUTTON), "hover": tactile(p.BUTTON_HOVER),
		"pressed": tactile(p.BUTTON_PRESSED, 3, 14, 11, true), "disabled": tactile(p.BUTTON_DISABLED, 0),
		"focus": _ring(p.ACCENT)}
	_button_set(t, "Button", secondary)
	_button_set(t, "OptionButton", secondary)
	var variants = {
		"primary": [tactile(p.ACCENT), tactile(p.ACCENT.lightened(0.12)), tactile(p.ACCENT.darkened(0.08), 3, 14, 11, true), tactile(p.BUTTON_DISABLED, 0)],
		"danger": [tactile(p.BAD), tactile(p.BAD.lightened(0.1)), tactile(p.BAD.darkened(0.08), 3, 14, 11, true), tactile(p.BUTTON_DISABLED, 0)],
		"tab": [box(Color(0, 0, 0, 0), null, 14, 18), box(alpha(p.ACCENT, 0.14), null, 14, 18), box(p.ACCENT, null, 14, 18), box(Color(0, 0, 0, 0), null, 14, 18)],
		"dock": [box(Color(0, 0, 0, 0), null, 4, 14), box(alpha(p.ACCENT, 0.12), null, 4, 14), box(alpha(p.ACCENT, 0.2), null, 4, 14), box(Color(0, 0, 0, 0), null, 4, 14)]}
	for name in variants:
		var states = ["normal", "hover", "pressed", "disabled"]
		for i in 4:
			t.set_stylebox(name + "_" + states[i], "Tycoon", variants[name][i])
		t.set_stylebox(name + "_focus", "Tycoon", _ring(alpha(p.ACCENT, 0.6), 18 if name == "tab" else 11))
	# Elevation: canvas (background), soft panel, raised card, and a sunken well.
	t.set_stylebox("panel", "Tycoon", box(p.PANEL, null, 16, 18, 12))
	t.set_stylebox("card", "Tycoon", box(p.CARD_BG, null, 16, 14, 7))
	t.set_stylebox("well", "Tycoon", box(p.PANEL_LIGHT, null, 6, 16))
	t.set_stylebox("float", "Tycoon", box(alpha(p.CARD_BG, 0.94), alpha(p.ACCENT, 0.45), 22, 18, 18))
	var toast = box(p.CARD_BG, null, 16, 16, 8)
	t.set_stylebox("toast", "Tycoon", toast)
	t.set_stylebox("canvas_board", "Tycoon", box(p.PANEL_LIGHT, null, 0, 14))
	t.set_stylebox("progress_warn", "Tycoon", box(p.WARN, null, 0, 7))
	t.set_stylebox("panel", "PanelContainer", t.get_stylebox("card", "Tycoon"))
	t.set_stylebox("panel", "Panel", t.get_stylebox("panel", "Tycoon"))
	t.set_stylebox("normal", "LineEdit", box(p.PANEL_LIGHT, p.LINE, 12, 10))
	t.set_stylebox("focus", "LineEdit", _ring(p.ACCENT, 10))
	t.set_color("font_color", "LineEdit", p.TEXT)
	t.set_color("font_color", "SpinBox", p.TEXT)
	t.set_color("caret_color", "LineEdit", p.ACCENT)
	t.set_color("selection_color", "LineEdit", alpha(p.ACCENT, 0.5))
	t.set_color("font_color", "PopupMenu", p.TEXT)
	t.set_color("font_color_hover", "PopupMenu", p.HEADING)
	t.set_stylebox("panel", "PopupMenu", box(p.CARD_BG, p.LINE, 8, 12, 10))
	t.set_stylebox("hover", "PopupMenu", box(alpha(p.ACCENT, 0.18), null, 6, 8))
	t.set_stylebox("panel", "TooltipPanel", box(p.HEADING, null, 10, 8, 6))
	t.set_color("font_color", "TooltipLabel", p.CARD_BG)
	t.set_font("font", "TooltipLabel", font(13))
	t.set_color("font_color", "ProgressBar", p.TEXT)
	t.set_stylebox("bg", "ProgressBar", box(p.PANEL_LIGHT, null, 0, 7))
	t.set_stylebox("fg", "ProgressBar", box(p.ACCENT, null, 0, 7))
	for kind in ["VScrollBar", "HScrollBar"]:
		var track = box(Color(0, 0, 0, 0), null, 4, 4)
		t.set_stylebox("scroll", kind, track)
		t.set_stylebox("grabber", kind, box(alpha(p.MUTED, 0.35), null, 4, 4))
		t.set_stylebox("grabber_highlight", kind, box(alpha(p.MUTED, 0.6), null, 4, 4))
		t.set_stylebox("grabber_pressed", kind, box(p.ACCENT, null, 4, 4))
	for kind in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", kind, box(p.LINE, null, 4, 4))
		t.set_stylebox("grabber_area", kind, box(p.ACCENT, null, 4, 4))
		t.set_stylebox("grabber_area_highlight", kind, box(p.ACCENT.lightened(0.14), null, 4, 4))
	return t

# A plain rounded rectangle for custom drawing.
static func rounded(colour, radius, border = null, width = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(radius)
	if border != null:
		s.border_color = border
		s.set_border_width_all(width)
	return s

# A node card with a coloured header band.
static func node_frame(header, selected):
	var s = box(color("CARD_BG"), null, 12, 12, 10 if selected else 6)
	s.border_color = header
	s.border_width_top = 30
	for side in ["left", "right", "bottom"]:
		s.set("border_width_" + side, 2 if selected else 0)
	s.content_margin_top = 36
	s.content_margin_bottom = 10
	return s

static func named(style_name):
	return theme().get_stylebox(style_name, "Tycoon")

# Gives a control a named variant that is re-applied whenever the theme changes.
static func skin(node, role):
	node.set_meta("skin", role)
	_apply_skin(node)
	return node

# Same for a label colour, by palette key.
static func ink(node, key):
	node.set_meta("ink", key)
	node.add_color_override("font_color", color(key))
	return node

static func _apply_skin(node):
	var t = theme()
	var role = node.get_meta("skin")
	if role in ["panel", "card", "well", "float"]:
		node.add_stylebox_override("panel", t.get_stylebox(role, "Tycoon"))
		return
	var p = palette()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		node.add_stylebox_override(state, t.get_stylebox(role + "_" + state, "Tycoon"))
	var on = p.ON_ACCENT if role in ["primary", "tab"] else (Color.white if role == "danger" else p.HEADING)
	var off = p.ON_ACCENT if role == "primary" else (Color.white if role == "danger" else p.SUBTLE)
	node.add_color_override("font_color", off)
	node.add_color_override("font_color_hover", off if role in ["primary", "danger"] else p.HEADING)
	node.add_color_override("font_color_pressed", on)
	node.add_color_override("font_color_disabled", alpha(p.MUTED, 0.75))

static func restyle(node):
	if node.has_meta("skin"):
		_apply_skin(node)
	if node.has_meta("ink"):
		node.add_color_override("font_color", color(node.get_meta("ink")))
	if node is CanvasItem:
		node.update()
	for child in node.get_children():
		restyle(child)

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
	restyle(root)
	var background = root.get_node_or_null("ThemeBackground")
	update_background(background)

static func screen(root, title, subtitle):
	root.theme = theme()
	add_background(root)
	var center = CenterContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(center)
	var panel = PanelContainer.new()
	skin(panel, "panel")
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
	b.rect_min_size = Vector2(0, 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
	var v = vbox(panel, 8)
	var heading = label(title, 15, color("HEADING"), true)
	heading.clip_text = true
	v.add_child(heading)
	return v

# A small coloured pill for status, cost or effect.
static func badge(parent, text_value, key = "ACCENT", wrap = false):
	var l = label(text_value, 13, color(key), true)
	var s = box(alpha(color(key), 0.15), null, 10, 9)
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	l.add_stylebox_override("normal", s)
	if wrap:
		l.autowrap = true
		l.rect_min_size.x = 120
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		l.size_flags_horizontal = 0
	parent.add_child(l)
	return l

static func primary(b):
	return skin(b, "primary")

static func danger(b):
	return skin(b, "danger")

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
		h.add_child(skin(toggle(n, game, "set_view", [property, n], game.get(property) == n), "tab"))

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
