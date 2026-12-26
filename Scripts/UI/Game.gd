extends Control
# Game screen: renders company state and sends commands. No game rules here.

const UI = preload("res://Scripts/UI/UI.gd")
const Pages = preload("res://Scripts/UI/Pages.gd")
const TimeManager = preload("res://Scripts/Managers/TimeManager.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const ImageViewer = preload("res://Scripts/UI/ImageViewer.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const IconButton = preload("res://Scripts/UI/IconButton.gd")
const OfficeView = preload("res://Scripts/UI/OfficeView.gd")
const ProductionView = preload("res://Scripts/UI/ProductionView.gd")
const DataCenterView = preload("res://Scripts/UI/DataCenterView.gd")
const PAGES = ["Dashboard", "Office", "Research", "Products", "Market", "News", "Employees", "Finance", "Marketing", "Infrastructure"]
const SPEEDS = [0, 1, 2, 5]
const SPEED_ICONS = ["pause", "play", "fast", "faster"]
const TOOLS = [["Research", "flask"], ["News", "news"], ["Products", "product"],
	["Office", "office"], ["Employees", "people"], ["Finance", "finance"],
	["Dashboard", "dashboard"], ["Marketing", "marketing"], ["Market", "market"],
	["Infrastructure", "servers"]]
const TOP_HEIGHT = 54
const SIDE_WIDTH = 68 # left toolbar
const PRODUCT_COMMANDS = ["create", "set_budget", "start_development", "launch",
	"start_update", "fix_reliability", "assign_dev", "unassign_dev", "set_model_capability", "set_model_size", "set_model_graph",
	"set_model_quantization", "set_model_context", "set_model_training", "buy_data"]
const INFRA_COMMANDS = ["buy_component", "sell_component", "buy_server", "decommission_server",
	"buy_rack", "move_rack", "place_server", "install_component", "remove_component",
	"repair_server", "construct_datacenter", "expand_datacenter",
	"cloud_buy_contract", "cloud_cancel_contract"]

var clock = TimeManager.new()
var company
var sim
var page = "Dashboard"
var news_page = 0
var office_tab = "My office"
var staff_tab = "Directory"
var infra_tab = "Overview"
var infra_catalogue = "CPU"
var product_id = -1
var product_tab = "Portfolio"
var product_name = ""
var product_category = "language"
var product_budget = 150
var product_price = 30
var confirm_discontinue = -1
var confirm_action = ""
var research_tab = "Tree"
var branch = "ml"
var tech_id = "ml_stats"
var confirm_cancel = ""
const CONFIRM_COMMANDS = ["decommission_server", "cloud_cancel_contract"]
var slot = 1
var profile_id = -1
var confirm_fire = -1
var message = ""
var nav = {}
var speed_buttons = {}
var date_label
var cash_label
var status
var scroll
var content
var panel
var page_title
var office_view
var dc_view
var production_view
var production_button
var dc_button
var company_label
var customers_label
var research_label
var background
var top_bar
var theme_popup

func _ready():
	company = GameManager.company
	sim = GameManager.simulation
	if company == null:
		GameManager.go_to("MainMenu")
		return
	Office.furnish(company, sim.office)
	theme = UI.theme()
	add_child(clock)
	clock.connect("day_elapsed", self, "_on_day")
	clock.connect("speed_changed", self, "_on_speed")

	_build_background()
	_build_office()
	_build_panel()
	_build_top_bar()
	_build_toolbar()
	_on_speed(0)
	show_page(page)
	close_page()

# Places a control by its edges; negative offsets count from the far side.
func _place(node, anchors, offsets):
	add_child(node)
	for side_index in 4:
		node.set("anchor_" + ["left", "top", "right", "bottom"][side_index], anchors[side_index])
		node.set("margin_" + ["left", "top", "right", "bottom"][side_index], offsets[side_index])
	return node

func _build_background():
	background = UI.add_background(self)

func _build_office():
	office_view = OfficeView.new()
	_place(office_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 34, -12, -12])
	office_view.connect("clicked", self, "show_page", ["Office"])
	company_label = UI.label(company.name, 20, null, true)
	company_label.clip_text = true
	_place(company_label, [0, 0, 0, 0], [SIDE_WIDTH + 12, TOP_HEIGHT + 10, SIDE_WIDTH + 412, TOP_HEIGHT + 38])

	dc_view = DataCenterView.new()
	_place(dc_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 34, -12, -12])
	dc_view.connect("manage", self, "open_datacenters")
	dc_view.visible = false

	production_view = ProductionView.new()
	_place(production_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 8, -12, -12])
	production_view.connect("changed", self, "refresh")
	production_view.visible = false

func toggle_production():
	var on = not production_view.visible or panel.visible
	close_page()
	_show_site(false)
	if on:
		production_view.setup(company, sim)
		office_view.visible = false
		company_label.visible = false
	production_view.visible = on
	production_button.pressed = on

func toggle_datacenters():
	var on = not dc_view.visible or panel.visible
	close_page()
	_show_site(on)

func _show_site(on):
	production_view.visible = false
	production_button.pressed = false
	dc_view.visible = on
	office_view.visible = not on
	company_label.visible = not on
	dc_button.pressed = on

func open_datacenters():
	infra_tab = "Data centers"
	show_page("Infrastructure")

func _build_panel():
	panel = PanelContainer.new()
	_place(panel, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 8, -12, -12])
	var box = UI.vbox(panel, 8)
	var head = UI.hbox(box, 8)
	page_title = UI.label("", 22, null, true)
	page_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(page_title)
	var close = IconButton.new()
	close.setup("close", UI.color("ACCENT"), 32, "Back to the office (Esc)")
	close.connect("pressed", self, "close_page")
	head.add_child(close)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.scroll_horizontal_enabled = false
	box.add_child(scroll)

func _stat(row, icon_name, caption, target):
	var chip = PanelContainer.new()
	chip.size_flags_horizontal = SIZE_EXPAND_FILL
	chip.add_stylebox_override("panel", UI.box(UI.color("PANEL_LIGHT"), null, 12, 12, 3))
	row.add_child(chip)
	var holder = UI.hbox(chip, 10)
	var icon = IconButton.new()
	icon.setup(icon_name, null, 34, "Open " + target)
	icon.connect("pressed", self, "show_page", [target])
	holder.add_child(icon)
	var text = UI.vbox(holder, -4)
	text.alignment = BoxContainer.ALIGN_CENTER
	text.add_child(UI.label(caption, 11, UI.color("MUTED")))
	var label = UI.label("", 18, null, true)
	text.add_child(label)
	return label

func _build_top_bar():
	top_bar = PanelContainer.new()
	var bar = top_bar
	var style = UI.box(UI.color("TOPBAR"), UI.color("LINE"), 10)
	style.set_corner_radius_all(0)
	bar.add_stylebox_override("panel", style)
	_place(bar, [0, 0, 1, 0], [0, 0, 0, TOP_HEIGHT])
	var row = UI.hbox(bar, 10)
	customers_label = _stat(row, "people", "Customers", "Products")
	cash_label = _stat(row, "finance", "Cash", "Finance")
	research_label = _stat(row, "flask", "Researched", "Research")
	date_label = UI.label("", 17, null, true)
	date_label.align = Label.ALIGN_CENTER
	date_label.valign = Label.VALIGN_CENTER
	date_label.rect_min_size.x = 190
	date_label.add_stylebox_override("normal", UI.box(Color(0, 0, 0, 0), UI.color("LINE"), 6))
	row.add_child(date_label)
	for i in SPEEDS.size():
		var s = SPEEDS[i]
		var b = IconButton.new()
		b.setup(SPEED_ICONS[i], null, 34, "Pause (Space)" if s == 0 else "%dx speed" % s)
		b.toggle_mode = true
		b.connect("pressed", clock, "set_speed", [s])
		speed_buttons[s] = b
		row.add_child(b)
	var appearance = IconButton.new()
	appearance.setup("palette", null, 34, "Change appearance theme")
	appearance.connect("pressed", self, "_open_theme_picker")
	row.add_child(appearance)
	theme_popup = PopupMenu.new()
	for i in UI.THEME_IDS.size():
		theme_popup.add_check_item(UI.THEME_NAMES[i], i)
	theme_popup.connect("id_pressed", self, "_on_theme_selected")
	add_child(theme_popup)

func _tool(row, icon_name, tip, method, args = []):
	var b = IconButton.new()
	b.setup(icon_name, UI.color("ACCENT"), 40, tip)
	b.connect("pressed", self, method, args)
	row.add_child(b)
	return b

func _build_toolbar():
	status = UI.label("")
	status.align = Label.ALIGN_CENTER
	status.clip_text = true
	status.add_stylebox_override("normal", UI.box(UI.color("PANEL"), UI.color("LINE"), 10))
	_place(status, [0, 1, 1, 1], [SIDE_WIDTH + 180, -52, -180, -18])
	var dock = Panel.new()
	dock.add_stylebox_override("panel", UI.box(UI.color("PANEL"), UI.color("LINE"), 0, 16, 4))
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dock, [0, 0, 0, 1], [6, TOP_HEIGHT + 8, SIDE_WIDTH - 6, -8])
	var row = VBoxContainer.new()
	row.alignment = BoxContainer.ALIGN_CENTER
	row.add_constant_override("separation", 4)
	_place(row, [0, 0, 0, 1], [12, TOP_HEIGHT + 10, SIDE_WIDTH - 12, -10])
	for entry in TOOLS:
		nav[entry[0]] = _tool(row, entry[1], entry[0], "_on_nav", [entry[0]])
		nav[entry[0]].toggle_mode = true
	production_button = _tool(row, "production", "Production: train your AI", "toggle_production")
	production_button.toggle_mode = true
	dc_button = _tool(row, "datacenter", "Data centers", "toggle_datacenters")
	dc_button.toggle_mode = true
	_tool(row, "save", "Save game", "_on_save")
	_tool(row, "menu", "Save and return to the main menu", "_on_menu")

func _on_nav(n):
	if panel.visible and page == n:
		close_page()
	else:
		show_page(n)

func close_page():
	panel.visible = false
	for key in nav:
		nav[key].pressed = false

func show_page(n):
	page = n
	panel.visible = true
	page_title.text = n
	product_id = -1
	confirm_discontinue = -1
	for key in nav:
		nav[key].pressed = key == n
	message = ""
	confirm_action = ""
	refresh()
	scroll.set_deferred("scroll_vertical", 0)


func _open_theme_picker():
	for i in UI.THEME_IDS.size():
		theme_popup.set_item_checked(i, UI.THEME_IDS[i] == GameManager.ui_theme)
	theme_popup.popup(Rect2(get_global_mouse_position(), Vector2(2, 2)))

func _on_theme_selected(index):
	if index < 0 or index >= UI.THEME_IDS.size():
		return
	if GameManager.set_ui_theme(UI.THEME_IDS[index]):
		_apply_theme()

func _apply_theme():
	UI.apply_theme(self)
	if page_title != null:
		page_title.add_color_override("font_color", UI.color("HEADING"))
	if top_bar != null:
		var style = UI.box(UI.color("TOPBAR"), UI.color("LINE"), 10)
		style.set_corner_radius_all(0)
		top_bar.add_stylebox_override("panel", style)
	if date_label != null:
		date_label.add_color_override("font_color", Color.white)
		date_label.add_stylebox_override("normal", UI.box(Color(0, 0, 0, 0), UI.color("LINE"), 6))
	for hud_label in [customers_label, cash_label, research_label]:
		if hud_label != null:
			hud_label.add_color_override("font_color", Color.white)
	if company_label != null:
		company_label.add_color_override("font_color", UI.color("HEADING"))
	if status != null:
		status.add_stylebox_override("normal", UI.box(UI.color("PANEL"), UI.color("LINE"), 10))
	_refresh_theme_nodes(self)
	refresh()

func _refresh_theme_nodes(node):
	if node is IconButton:
		node.apply_theme()
	elif node is CanvasItem:
		node.update()
	for child in node.get_children():
		_refresh_theme_nodes(child)

func _customers():
	var total = 0
	for p in company.products:
		total += int(p.customers)
	return total

func _show_status(text, color):
	status.text = text
	status.add_color_override("font_color", color)
	status.visible = text != ""

# Top bar, status, navigation badges and the office picture.
func _update_hud():
	date_label.text = Calendar.text(company.day)
	cash_label.text = UI.money(company.finance.cash)
	customers_label.text = str(_customers())
	research_label.text = str(company.completed.size())
	nav["Marketing"].badge = _pr_waiting()
	nav["Products"].badge = _launch_waiting()
	office_view.setup(company, sim.office)
	dc_view.setup(company, sim.hardware)
	if production_view.visible:
		production_view.update_numbers()

func _pr_waiting():
	for event in company.marketing.pr_events:
		if not event.resolved:
			return true
	return false

func _launch_waiting():
	for p in company.products:
		if p.status == "ready":
			return true
	return false

# Rebuilt only on a day tick or a command, never per frame.
func refresh():
	var offset = scroll.scroll_vertical
	_show_status(message, UI.color("TEXT"))
	if company.insolvent:
		_show_status("Out of cash. Your company cannot pay its bills. Start a new game from the main menu.", UI.color("BAD"))
	_update_hud()
	if content != null:
		scroll.remove_child(content)
		content.queue_free()
	content = UI.vbox(scroll, 14)
	Pages.build(page, content, self)
	scroll.set_deferred("scroll_vertical", offset)

func _on_day():
	sim.advance_day(company)
	if company.insolvent:
		clock.set_speed(0)
	if GameManager.autosave and company.day % 30 == 0:
		_on_save()
	# Do not rebuild under the pointer in the middle of a click.
	if Input.is_mouse_button_pressed(BUTTON_LEFT) or _editing():
		_update_hud()
	else:
		refresh()

func _on_speed(speed):
	if company.insolvent and speed > 0:
		clock.set_speed(0)
		return
	for s in speed_buttons:
		speed_buttons[s].pressed = s == speed

func toggle_research():
	company.research_active = not company.research_active
	refresh()

func toggle_consulting():
	company.consulting = not company.consulting
	refresh()

# Runs an Office, Staff, Product or Infrastructure rule and shows why it failed, if it did.
func run(command, args):
	if command == "discontinue_product":
		var stop_id = int(args[0]) if not args.empty() else -1
		if confirm_discontinue == stop_id:
			message = Products.discontinue(company, sim, stop_id)
			confirm_discontinue = -1
		else:
			confirm_discontinue = stop_id
			message = "Press again to confirm discontinuing this product."
		confirm_fire = -1
		refresh()
		return
	if command in CONFIRM_COMMANDS:
		var key = "%s %s" % [command, str(args)]
		if confirm_action != key:
			confirm_action = key
			message = "Press the same button again to confirm."
			refresh()
			return
	confirm_action = ""
	if command == "set_cloud_payg":
		var requested_units = int(args[0]) if not args.empty() else company.cloud_payg_units
		message = Research.rent_cloud(company, sim.office, requested_units - company.cloud_payg_units, sim)
		confirm_fire = -1
		confirm_discontinue = -1
		refresh()
		return
	# Fields edited on the page are read when the command is clicked, not when
	# the button was built.
	var call_args = args
	if command == "create" and call_args.empty():
		call_args = [product_name, product_category]
	elif command == "set_budget" and call_args.size() == 1:
		call_args = [call_args[0], product_budget]
	elif command == "launch" and call_args.size() == 1:
		call_args = [call_args[0], product_price]
	var staff_commands = ["hire", "fire", "search", "give_raise", "assign"]
	var target = Office
	var prefix = [company, sim.office]
	if command in staff_commands:
		target = Staff
	elif command in PRODUCT_COMMANDS:
		target = Products
		prefix = [company, sim]
	elif command in INFRA_COMMANDS:
		target = Infrastructure
		prefix = [company, sim.hardware]
	# Call through a variable: the parser rejects callv() on a class name directly.
	message = target.callv(command, prefix + call_args)
	if command == "create" and message == "":
		product_name = ""
	confirm_fire = -1
	confirm_discontinue = -1
	refresh()


func research(command, args):
	var call_args = [company, sim.office] + args
	if command == "rent_cloud":
		call_args.append(sim)
	var rules = Research
	message = rules.callv(command, call_args)
	confirm_cancel = ""
	refresh()

func rename_research(id, input):
	research("rename", [id, input.text])

func select_tech(id):
	set_view("tech_id", id)

func select_branch(key):
	for id in sim.office.tech.order:
		if sim.office.tech.techs[id].category == key:
			tech_id = id
			break
	set_view("branch", key)

func cancel_research(id):
	if confirm_cancel == id:
		research("cancel", [id])
	else:
		confirm_cancel = id
		message = "Press again to cancel. Progress and money spent are lost."
		refresh()

func discontinue_product(id):
	run("discontinue_product", [id])

func apply_model_size(id, option):
	var value = option.get_item_text(option.selected).to_lower()
	run("set_model_size", [id, value])

func apply_model_capability(id, key, spin):
	spin.apply()
	run("set_model_capability", [id, key, spin.value])

func apply_model_graph(graph, id):
	run("set_model_graph", [id, graph])

func apply_budget(id, spin):
	spin.apply()
	run("set_budget", [id, spin.value])

# A rebuild would close an open list or steal focus from a text field.
func _editing():
	var focus = get_focus_owner()
	if focus is LineEdit:
		return true
	return _popup_open(content)

func _popup_open(node):
	if node is OptionButton and node.get_popup().visible:
		return true
	for child in node.get_children():
		if _popup_open(child):
			return true
	return false

func set_view(property, value):
	set(property, value)
	message = ""
	confirm_fire = -1
	confirm_discontinue = -1
	refresh()

# Live field edits only update stored draft values; the page is rebuilt when a
# command runs, so typing and spin-box focus are not interrupted.
func set_field(value, property):
	if property in ["product_budget", "product_price"]:
		set(property, int(round(value)))
	elif property == "product_name":
		product_name = str(value)

func _on_product_category(index, keys):
	if index >= 0 and index < keys.size():
		product_category = str(keys[index])
	refresh()

func show_product(id):
	product_id = int(id)
	confirm_discontinue = -1
	message = ""
	refresh()
	scroll.set_deferred("scroll_vertical", 0)

func show_profile(id):
	set_view("profile_id", id)
	scroll.set_deferred("scroll_vertical", 0)

func dismiss(id):
	if confirm_fire == id:
		run("fire", [id])
	else:
		confirm_fire = id
		message = "Press again to confirm the dismissal."
		refresh()

func upgrade_office():
	message = Tiers.upgrade(company, sim.office)
	if message == "":
		Office.furnish(company, sim.office)
		office_tab = "My office"
		message = "Welcome to your new office."
	refresh()
	scroll.set_deferred("scroll_vertical", 0)

func zoom_office(texture):
	var viewer = ImageViewer.new()
	viewer.texture = texture
	add_child(viewer)

func _on_save():
	message = "Game saved." if GameManager.save_game() else GameManager.saves.last_error
	_show_status(message, UI.color("TEXT"))

func _on_menu():
	clock.set_speed(0)
	if GameManager.save_game():
		GameManager.go_to("MainMenu")
	else:
		_show_status(GameManager.saves.last_error, UI.color("BAD"))

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.scancode == KEY_ESCAPE and panel.visible:
		close_page()
	elif event.pressed and not event.echo and event.scancode == KEY_SPACE:
		clock.set_speed(0 if clock.speed > 0 else 1)

func start_campaign(kind):
	var label = Marketing.CAMPAIGN_TYPES[kind].label
	message = Marketing.create_campaign(company, "%s %d" % [label, company.marketing.next_campaign_id], kind, 5000, 10)
	refresh()

func cancel_campaign(campaign_id):
	var key = "campaign " + campaign_id
	if confirm_action != key:
		confirm_action = key
		message = "Press cancel again to confirm."
		refresh()
		return
	confirm_action = ""
	message = Marketing.cancel_campaign(company, campaign_id)
	refresh()

func resolve_pr_event(event_id, option_index):
	message = Marketing.resolve_pr(company, event_id, option_index)
	refresh()
