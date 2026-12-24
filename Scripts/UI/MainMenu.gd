extends Control

const UI = preload("res://Scripts/UI/UI.gd")

var continue_button
var status
var settings
var theme_select
var theme_background

func _ready():
	var v = UI.screen(self, "AI Tycoon", "Build an AI company, starting in January 2014.")
	theme_background = get_node("ThemeBackground")
	v.add_child(UI.button("New game", self, "_on_new"))
	continue_button = UI.button("Continue", self, "_on_continue")
	continue_button.disabled = not GameManager.saves.has_save()
	v.add_child(continue_button)
	v.add_child(UI.button("Settings", self, "_on_settings"))
	v.add_child(UI.button("Quit", get_tree(), "quit"))
	settings = UI.vbox(v, 8)
	settings.visible = false
	_toggle("Fullscreen", OS.window_fullscreen, "_on_fullscreen")
	_toggle("Autosave every 30 days", GameManager.autosave, "_on_autosave")
	settings.add_child(UI.label("APPEARANCE THEME", 12, UI.color("SUBTLE"), true))
	theme_select = OptionButton.new()
	for i in UI.THEME_NAMES.size():
		theme_select.add_item(UI.THEME_NAMES[i])
		theme_select.set_item_metadata(i, UI.THEME_IDS[i])
		if UI.THEME_IDS[i] == GameManager.ui_theme:
			theme_select.select(i)
	theme_select.size_flags_horizontal = SIZE_EXPAND_FILL
	theme_select.connect("item_selected", self, "_on_theme_selected")
	settings.add_child(theme_select)
	settings.add_child(UI.note("Changes the background, panels, buttons, tabs, charts and icons across the entire game."))
	status = UI.note("")
	v.add_child(status)

func _toggle(text_value, on, method):
	var box = CheckBox.new()
	box.text = text_value
	box.pressed = on
	box.connect("toggled", self, method)
	settings.add_child(box)

func _on_new():
	GameManager.go_to("CompanyCreation")

func _on_continue():
	var company = GameManager.saves.load_company()
	if company == null:
		status.text = GameManager.saves.last_error
		return
	GameManager.company = company
	GameManager.go_to("Game")

func _on_settings():
	settings.visible = not settings.visible

func _on_fullscreen(on):
	OS.window_fullscreen = on
	GameManager.save_settings()

func _on_autosave(on):
	GameManager.autosave = on
	GameManager.save_settings()

func _on_theme_selected(index):
	if index < 0 or index >= UI.THEME_IDS.size():
		return
	if GameManager.set_ui_theme(UI.THEME_IDS[index]):
		get_tree().reload_current_scene()
