extends Control
# Game screen: renders company state and sends commands. No game rules here.

const UI = preload("res://Scripts/UI/UI.gd")
const Pages = preload("res://Scripts/UI/Pages.gd")
const TimeManager = preload("res://Scripts/Managers/TimeManager.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const ImageViewer = preload("res://Scripts/UI/ImageViewer.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Research = preload("res://Scripts/Research/Research.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const PAGES = ["Dashboard", "Office", "Research", "Products", "Market", "Employees", "Finance"]
const SPEEDS = [0, 1, 2, 5]

var clock = TimeManager.new()
var company
var sim
var page = "Dashboard"
var office_tab = "My office"
var staff_tab = "Directory"
var slot = 1
var tool_item = "desk"
var profile_id = -1
var confirm_fire = -1
var research_tab = "Tree"
var branch = "ml"
var tech_id = "ml_stats"
var confirm_cancel = ""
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
	for key in nav:
		nav[key].pressed = key == n
	message = ""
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
	if not Input.is_mouse_button_pressed(BUTTON_LEFT):
		refresh()

func _on_speed(speed):
	if company.insolvent and speed > 0:
		clock.set_speed(0)
		return
	for s in speed_buttons:
		speed_buttons[s].pressed = s == speed

func research(command, args):
	var rules = Research
	message = rules.callv(command, [company, sim.office] + args)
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

func toggle_consulting():
	company.consulting = not company.consulting
	refresh()

# Runs an Office or Staff rule and shows why it failed, if it did.
func run(command, args):
	var staff_commands = ["hire", "fire", "search", "give_raise", "assign"]
	var target = Staff if command in staff_commands else Office
	message = target.callv(command, [company, sim.office] + args)
	confirm_fire = -1
	refresh()

func set_view(property, value):
	set(property, value)
	message = ""
	confirm_fire = -1
	refresh()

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
