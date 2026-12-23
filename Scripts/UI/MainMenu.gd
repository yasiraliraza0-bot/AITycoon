extends Control

const UI = preload("res://Scripts/UI/UI.gd")

var continue_button
var status
var settings

func _ready():
	var v = UI.screen(self, "AI Tycoon", "Build an AI company, starting in January 2014.")
	v.add_child(UI.button("New game", self, "_on_new"))
	continue_button = UI.button("Continue", self, "_on_continue")
	continue_button.disabled = not GameManager.saves.has_save()
	v.add_child(continue_button)
	v.add_child(UI.button("Settings", self, "_on_settings"))
	v.add_child(UI.button("Quit", get_tree(), "quit"))
	settings = UI.vbox(v, 6)
	settings.visible = false
	_toggle("Fullscreen", OS.window_fullscreen, "_on_fullscreen")
	_toggle("Autosave every 30 days", GameManager.autosave, "_on_autosave")
	status = UI.note("")
	v.add_child(status)

func _toggle(text, on, method):
	var box = CheckBox.new()
	box.text = text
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
