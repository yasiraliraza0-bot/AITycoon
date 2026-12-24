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
const PAGES = ["Dashboard", "Office", "Research", "Products", "Market", "News", "Employees", "Finance", "Marketing", "Infrastructure"]
const SPEEDS = [0, 1, 2, 5]
const PRODUCT_COMMANDS = ["create", "set_budget", "start_development", "launch",
	"start_update", "fix_reliability", "assign_dev", "unassign_dev"]
const INFRA_COMMANDS = ["buy_component", "sell_component", "buy_server", "decommission_server",
	"buy_rack", "move_rack", "place_server", "install_component", "remove_component",
	"repair_server", "construct_datacenter", "expand_datacenter", "set_cloud_payg",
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
var tool_item = "desk"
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

func _ready():
	company = GameManager.company
	sim = GameManager.simulation
	if company == null:
		GameManager.go_to("MainMenu")
		return
	theme = UI.theme()
	add_child(clock)
	clock.connect("day_elapsed", self, "_on_day")
	clock.connect("speed_changed", self, "_on_speed")

	var root = UI.hbox(self, 0)
	root.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	var side = PanelContainer.new()
	side.rect_min_size.x = 200
	root.add_child(side)
	var side_box = UI.vbox(side, 6)
	side_box.add_child(UI.label("AI Tycoon", 22, null, true))
	for n in PAGES:
		nav[n] = UI.button(n, self, "show_page", [n])
		nav[n].toggle_mode = true
		side_box.add_child(nav[n])
	var spacer = Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	side_box.add_child(spacer)
	side_box.add_child(UI.button("Save game", self, "_on_save"))
	side_box.add_child(UI.button("Main menu", self, "_on_menu"))

	var margin = MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	for m in ["left", "right", "top", "bottom"]:
		margin.add_constant_override("margin_" + m, 18)
	root.add_child(margin)
	var main = UI.vbox(margin, 14)

	var top = UI.hbox(main, 8)
	var title = UI.vbox(top, 2)
	var name_label = UI.label(company.name, 24, null, true)
	name_label.clip_text = true
	title.add_child(name_label)
	date_label = UI.label("", 0, UI.MUTED)
	title.add_child(date_label)
	cash_label = UI.label("", 24, UI.GOOD, true)
	top.add_child(cash_label)
	for s in SPEEDS:
		var b = UI.button("Pause" if s == 0 else "%dx" % s, clock, "set_speed", [s])
		b.toggle_mode = true
		b.rect_min_size.x = 56
		speed_buttons[s] = b
		top.add_child(b)

	status = UI.label("", 0, UI.MUTED)
	main.add_child(status)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.scroll_horizontal_enabled = false
	main.add_child(scroll)
	_on_speed(0)
	show_page(page)

func show_page(n):
	page = n
	product_id = -1
	confirm_discontinue = -1
	for key in nav:
		nav[key].pressed = key == n
	message = ""
	confirm_action = ""
	refresh()
	scroll.set_deferred("scroll_vertical", 0)

# Rebuilt only on a day tick or a command, never per frame.
func refresh():
	var offset = scroll.scroll_vertical
	status.text = message
	status.add_color_override("font_color", UI.MUTED)
	date_label.text = Calendar.text(company.day)
	cash_label.text = UI.money(company.finance.cash)
	if company.insolvent:
		status.text = "Out of cash. Your company cannot pay its bills. Start a new game from the main menu."
		status.add_color_override("font_color", UI.BAD)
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
		date_label.text = Calendar.text(company.day)
		cash_label.text = UI.money(company.finance.cash)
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
	if command in ["start", "pause", "resume", "cancel", "assign", "unassign", "boost", "rent_cloud"]:
		research(command, args)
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
	message = Research.callv(command, [company, sim.office] + args)
	confirm_cancel = ""
	refresh()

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

func set_tool(key):
	set_view("tool_item", key)

func select_room(index):
	set_view("slot", index)

func click_tile(index, tile):
	if company.insolvent:
		return
	match tool_item:
		"remove":
			run("remove", [index, tile])
		"upgrade":
			run("upgrade_desk", [index, tile])
		_:
			run("place", [index, tile, tool_item])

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
	status.text = message

func _on_menu():
	clock.set_speed(0)
	if GameManager.save_game():
		GameManager.go_to("MainMenu")
	else:
		status.text = GameManager.saves.last_error

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.scancode == KEY_SPACE:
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
