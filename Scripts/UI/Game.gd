extends Control
# Game screen: renders company state and sends commands. No game rules here.

const UI = preload("res://Scripts/UI/UI.gd")
const Pages = preload("res://Scripts/UI/Pages.gd")
const TimeManager = preload("res://Scripts/Managers/TimeManager.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")
const PAGES = ["Dashboard", "Office", "Research", "Products", "Market", "Employees", "Finance"]
const SPEEDS = [0, 1, 2, 5]

var clock = TimeManager.new()
var company
var sim
var page = "Dashboard"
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
	refresh()
	scroll.scroll_vertical = 0

# Rebuilt only on a day tick or a command, never per frame.
func refresh():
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

func _on_day():
	sim.advance_day(company)
	if company.insolvent:
		clock.set_speed(0)
	if GameManager.autosave and company.day % 30 == 0:
		_on_save()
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

func _on_save():
	status.text = "Game saved." if GameManager.save_game() else GameManager.saves.last_error

func _on_menu():
	clock.set_speed(0)
	if GameManager.save_game():
		GameManager.go_to("MainMenu")
	else:
		status.text = GameManager.saves.last_error

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.scancode == KEY_SPACE:
		clock.set_speed(0 if clock.speed > 0 else 1)
