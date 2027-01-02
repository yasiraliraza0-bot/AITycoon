extends Control
# Game screen: renders company state and sends commands. No game rules here.

const UI = preload("res://Scripts/UI/UI.gd")
const Pages = preload("res://Scripts/UI/Pages.gd")
const TimeManager = preload("res://Scripts/Managers/TimeManager.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const ImageViewer = preload("res://Scripts/UI/ImageViewer.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Facility = preload("res://Scripts/Facility/Facility.gd")
const Business = preload("res://Scripts/Business/Business.gd")
const Law = preload("res://Scripts/Law/Law.gd")
const Board = preload("res://Scripts/Board/Board.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Training = preload("res://Scripts/Products/Training.gd")
const Products = preload("res://Scripts/Products/Products.gd")
const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")
const Marketing = preload("res://Scripts/Marketing/Marketing.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const IconButton = preload("res://Scripts/UI/IconButton.gd")
const DockButton = preload("res://Scripts/UI/DockButton.gd")
const TabButton = preload("res://Scripts/UI/TabButton.gd")
const Vignette = preload("res://Scripts/UI/Vignette.gd")
const OfficeView = preload("res://Scripts/UI/OfficeView.gd")
const ProductionView = preload("res://Scripts/UI/ProductionView.gd")
const DataCenterView = preload("res://Scripts/UI/DataCenterView.gd")
const PAGES = ["Dashboard", "Office", "Research", "Products", "Market", "Investors", "Law", "Ventures", "News", "Employees", "Finance", "Marketing", "Infrastructure"]
const SPEEDS = [0, 1, 2, 5]
const SPEED_ICONS = ["pause", "play", "fast", "faster"]
# Dock groups: id, icon, caption, pages shown as tabs, tooltip.
const GROUPS = [
	["office", "office", "Office", ["Office", "Employees", "Dashboard"], "Office, staff and overview"],
	["research", "flask", "Research", ["Research", "News"], "Research and industry news"],
	["studio", "production", "Studio", ["Products"], "Model studio: train your AI and build products"],
	["infra", "servers", "Servers", ["Infrastructure"], "Data centers and hardware"],
	["business", "finance", "Business", ["Finance", "Marketing", "Market", "Investors", "Law", "Ventures"], "Money, market, investors, law and ventures"]]
const TOP_HEIGHT = 68
const SIDE_WIDTH = 96
const FACILITY_COMMANDS = ["upgrade", "build_plant", "add_edge", "remove_edge", "set_region",
	"sign_supply", "sign_power"]
const BUSINESS_COMMANDS = ["set_sale", "open_weights", "launch_venture", "close_venture", "set_rent"]
const LAW_COMMANDS = ["resolve_case", "buy_protection", "drop_protection", "set_moderation",
	"buy_permit", "lobby"]
const BOARD_COMMANDS = ["choose_charter", "raise_round", "sign_partnership", "grant_options",
	"counter_with_options", "buy_back"]
const RIVAL_COMMANDS = ["counter_offer", "let_go", "poach_researcher", "acquire", "chip_deal",
	"cheat_benchmarks", "shadow_drop", "set_rate_limit"]
const TRAINING_COMMANDS = ["set_training_mix", "set_training_option", "resolve_incident", "red_team", "set_telemetry"]
const PRODUCT_COMMANDS = ["create", "set_budget", "start_development", "launch",
	"start_update", "fix_reliability", "assign_dev", "unassign_dev", "set_model_capability", "set_model_size", "set_model_graph",
	"set_model_quantization", "set_model_context", "set_model_training", "buy_data", "set_price"]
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
const CONFIRM_COMMANDS = ["decommission_server", "cloud_cancel_contract", "acquire", "let_go", "cheat_benchmarks", "raise_round", "sign_partnership",
	"buy_back", "choose_charter", "lobby", "drop_protection", "open_weights", "launch_venture", "close_venture", "upgrade", "build_plant"]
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
var group_buttons = []
var view_tabs = {}
var tier_label
var tree_view = {} # research tree pan and zoom, kept across page rebuilds
var inspector_scroll = 0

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
	_place(Vignette.new(), [0, 0, 1, 1], [0, 0, 0, 0])
	office_view = OfficeView.new()
	_place(office_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 10, -8, -8])
	office_view.connect("clicked", self, "show_page", ["Office"])

	dc_view = DataCenterView.new()
	_place(dc_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 10, -8, -8])
	dc_view.connect("manage", self, "open_datacenters")
	dc_view.connect("build", self, "build_first_site")
	dc_view.visible = false

	production_view = ProductionView.new()
	production_view.rect_clip_content = true
	_place(production_view, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 10, -10, -10])
	production_view.connect("changed", self, "refresh")
	production_view.connect("products", self, "show_page", ["Products"])
	production_view.visible = false

func toggle_production():
	var on = not production_view.visible or panel.visible
	close_page()
	_show_site(false)
	if on:
		production_view.setup(company, sim)
		office_view.visible = false
	production_view.visible = on
	_sync_dock()

func toggle_datacenters():
	var on = not dc_view.visible or panel.visible
	close_page()
	_show_site(on)

func _show_site(on):
	production_view.visible = false
	dc_view.visible = on
	office_view.visible = not on
	_sync_dock()

func build_first_site(model_id):
	run("construct_datacenter", [model_id])
	_show_status(message, UI.color("TEXT"))

func _group_of(page_name):
	for i in GROUPS.size():
		if page_name in GROUPS[i][3]:
			return i
	return 0

func _sync_dock():
	var active = 0
	if panel.visible:
		active = _group_of(page)
	elif production_view.visible:
		active = 2
	elif dc_view.visible:
		active = 3
	for i in group_buttons.size():
		group_buttons[i].pressed = i == active
		group_buttons[i].apply_theme()

func _on_group(index):
	match GROUPS[index][0]:
		"studio":
			toggle_production()
		"infra":
			toggle_datacenters()
		"office":
			# First click goes home; a click while home opens the office page.
			if not panel.visible and office_view.visible:
				show_page("Office")
			else:
				close_page()
				_show_site(false)
		_:
			if panel.visible and _group_of(page) == index:
				close_page()
			else:
				show_page(GROUPS[index][3][0])
	_sync_dock()

func open_datacenters():
	infra_tab = "Data centers"
	show_page("Infrastructure")

func _build_panel():
	panel = PanelContainer.new()
	UI.skin(panel, "panel")
	_place(panel, [0, 0, 1, 1], [SIDE_WIDTH + 8, TOP_HEIGHT + 10, -10, -10])
	var box = UI.vbox(panel, 10)
	var head = UI.hbox(box, 4)
	page_title = UI.ink(UI.label("", 22, null, true), "HEADING")
	page_title.rect_min_size.x = 130
	head.add_child(page_title)
	for group in GROUPS:
		for n in group[3]:
			var tab = TabButton.new()
			tab.setup(n)
			tab.connect("pressed", self, "show_page", [n])
			head.add_child(tab)
			nav[n] = tab
		if group[0] in ["studio", "infra"]:
			var view = TabButton.new()
			view.setup("Production board" if group[0] == "studio" else "Data center view")
			view.connect("pressed", self, "toggle_production" if group[0] == "studio" else "toggle_datacenters")
			head.add_child(view)
			view_tabs[group[0]] = view
	var spacer = Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close = IconButton.new()
	close.setup("close", null, 34, "Back to the office (Esc)")
	close.connect("pressed", self, "close_page")
	head.add_child(close)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.scroll_horizontal_enabled = false
	box.add_child(scroll)

# A borderless counter: icon, number and what it counts.
func _counter(row, icon_name, caption, target):
	var holder = UI.hbox(row, 6)
	var icon = IconButton.new()
	icon.setup(icon_name, null, 30, "Open " + target)
	icon.plain_key = "ACCENT"
	icon.connect("pressed", self, "show_page", [target])
	holder.add_child(icon)
	var text = UI.vbox(holder, -5)
	text.alignment = BoxContainer.ALIGN_CENTER
	var value = UI.ink(UI.label("", 16, null, true), "HEADING")
	value.rect_min_size.x = 44
	text.add_child(value)
	text.add_child(UI.ink(UI.label(caption, 11), "MUTED"))
	return value

func _gap(row):
	var spacer = Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)

func _build_top_bar():
	top_bar = PanelContainer.new()
	UI.skin(top_bar, "panel")
	_place(top_bar, [0, 0, 1, 0], [10, 8, -10, TOP_HEIGHT])
	var row = UI.hbox(top_bar, 16)
	var who = UI.vbox(row, -4)
	who.alignment = BoxContainer.ALIGN_CENTER
	who.size_flags_horizontal = 0
	who.rect_min_size.x = 200
	company_label = UI.ink(UI.label(company.name, 17, null, true), "HEADING")
	company_label.clip_text = true
	who.add_child(company_label)
	tier_label = UI.ink(UI.label("", 12), "MUTED")
	tier_label.clip_text = true
	who.add_child(tier_label)
	customers_label = _counter(row, "people", "customers", "Products")
	research_label = _counter(row, "flask", "technologies", "Research")
	_gap(row)
	var money = UI.vbox(row, -7)
	money.alignment = BoxContainer.ALIGN_CENTER
	money.size_flags_horizontal = 0
	money.rect_min_size.x = 210
	var cash_caption = UI.ink(UI.label("Cash", 11), "MUTED")
	cash_caption.align = Label.ALIGN_CENTER
	money.add_child(cash_caption)
	cash_label = UI.ink(UI.label("", 26, null, true), "GOOD")
	cash_label.align = Label.ALIGN_CENTER
	money.add_child(cash_label)
	_gap(row)
	date_label = UI.ink(UI.label("", 15, null, true), "HEADING")
	date_label.align = Label.ALIGN_RIGHT
	date_label.valign = Label.VALIGN_CENTER
	date_label.rect_min_size.x = 150
	row.add_child(date_label)
	var well = PanelContainer.new()
	UI.skin(well, "well")
	well.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(well)
	var speeds = UI.hbox(well, 2)
	for i in SPEEDS.size():
		var s = SPEEDS[i]
		var b = IconButton.new()
		b.setup(SPEED_ICONS[i], null, 32, "Pause (Space)" if s == 0 else "%dx speed" % s)
		b.toggle_mode = true
		b.connect("pressed", clock, "set_speed", [s])
		speed_buttons[s] = b
		speeds.add_child(b)
	var appearance = IconButton.new()
	appearance.setup("palette", null, 34, "Change appearance theme")
	appearance.size_flags_vertical = SIZE_SHRINK_CENTER
	appearance.connect("pressed", self, "_open_theme_picker")
	row.add_child(appearance)
	theme_popup = PopupMenu.new()
	for i in UI.THEME_IDS.size():
		theme_popup.add_check_item(UI.THEME_NAMES[i], i)
	theme_popup.connect("id_pressed", self, "_on_theme_selected")
	add_child(theme_popup)

func _style_status():
	status.add_stylebox_override("normal", UI.named("toast"))

func _build_toolbar():
	status = UI.label("")
	status.align = Label.ALIGN_CENTER
	status.clip_text = true
	_style_status()
	_place(status, [0, 1, 1, 1], [SIDE_WIDTH + 180, -56, -180, -18])
	var dock = Panel.new()
	UI.skin(dock, "panel")
	_place(dock, [0, 0, 0, 1], [10, TOP_HEIGHT + 10, SIDE_WIDTH - 2, -10])
	var row = VBoxContainer.new()
	row.add_constant_override("separation", 4)
	_place(row, [0, 0, 0, 1], [16, TOP_HEIGHT + 18, SIDE_WIDTH - 8, -18])
	for i in GROUPS.size():
		var b = DockButton.new()
		b.setup(GROUPS[i][1], GROUPS[i][2], GROUPS[i][4])
		b.connect("pressed", self, "_on_group", [i])
		row.add_child(b)
		group_buttons.append(b)
	production_button = group_buttons[2]
	dc_button = group_buttons[3]
	var spacer = Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_child(spacer)
	for entry in [["save", "Save game", "_on_save"], ["menu", "Save and return to the main menu", "_on_menu"]]:
		var b = IconButton.new()
		b.setup(entry[0], null, 40, entry[1])
		b.size_flags_horizontal = SIZE_SHRINK_CENTER
		b.connect("pressed", self, entry[2])
		row.add_child(b)

func close_page():
	panel.visible = false
	for key in nav:
		nav[key].pressed = false
	_sync_dock()

func show_page(n):
	page = n
	panel.visible = true
	var group = _group_of(n)
	page_title.text = GROUPS[group][2]
	product_id = -1
	confirm_discontinue = -1
	for i in GROUPS.size():
		for other in GROUPS[i][3]:
			nav[other].visible = i == group
	for key in view_tabs:
		view_tabs[key].visible = key == GROUPS[group][0]
		view_tabs[key].pressed = false
	for key in nav:
		nav[key].pressed = key == n
	message = ""
	confirm_action = ""
	_sync_dock()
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
	_style_status()
	_refresh_theme_nodes(self)
	refresh()

func _refresh_theme_nodes(node):
	if node != self and node.has_method("apply_theme"):
		node.apply_theme()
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
	nav["Market"].badge = not Rivals.state(company).offers.empty()
	var board_warning = Board.state(company).warning_until > 0
	nav["Investors"].badge = board_warning
	nav["Law"].badge = not Law.state(company).cases.empty()
	group_buttons[4].badge = _pr_waiting() or not Rivals.state(company).offers.empty() or board_warning or nav["Law"].badge
	group_buttons[2].badge = _launch_waiting()
	UI.ink(cash_label, "BAD" if company.insolvent else "GOOD")
	tier_label.text = Tiers.current(company, sim.office).name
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
		if p.status == "ready" or Training.blocked(p):
			return true
	return false

# Rebuilt only on a day tick or a command, never per frame.
func refresh():
	var offset = scroll.scroll_vertical
	_show_status(message, UI.color("TEXT"))
	if company.insolvent:
		_show_status("The board removed you from your company. Start a new game from the main menu." if Board.state(company).ousted else "Out of cash. Your company cannot pay its bills. Start a new game from the main menu.", UI.color("BAD"))
	else:
		# Later messages replace earlier ones, so the most urgent comes last.
		var on_page = page if panel.visible else ""
		if on_page != "Law" and not Law.state(company).cases.empty():
			var case = Law.state(company).cases[0]
			_show_status("%s: %s. Open Business, then Law." % [sim.law.cases[case.kind].title, case.name], UI.color("BAD"))
		if on_page != "Market":
			for offer in Rivals.state(company).offers:
				var person = Staff.find(company.employees, offer.employee)
				if person != null:
					_show_status("%s wants to hire %s. Open Business, then Market." % [Rivals.definition(sim, offer.rival).name, person.name], UI.color("BAD"))
		if on_page != "Products":
			for p in company.products:
				if Training.blocked(p):
					_show_status("%s: training loss spike. Open Studio, then Products, to decide." % p.name, UI.color("BAD"))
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
	elif command in TRAINING_COMMANDS:
		target = Training
		prefix = [company, sim]
	elif command in RIVAL_COMMANDS:
		target = Rivals
		prefix = [company, sim]
	elif command in BOARD_COMMANDS:
		target = Board
		prefix = [company, sim]
	elif command in LAW_COMMANDS:
		target = Law
		prefix = [company, sim]
	elif command in BUSINESS_COMMANDS:
		target = Business
		prefix = [company, sim]
	elif command in FACILITY_COMMANDS:
		target = Facility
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

func _on_inspector_scroll(value):
	if value > 0 or scroll.visible:
		inspector_scroll = int(value)

func select_tech(id):
	inspector_scroll = 0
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

func apply_price(id, spin):
	spin.apply()
	run("set_price", [id, spin.value])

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
