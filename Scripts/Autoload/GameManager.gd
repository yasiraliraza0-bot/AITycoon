extends Node
# Holds the session: current company, rules, saving and settings.

const Simulation = preload("res://Scripts/Simulation/Simulation.gd")
const SaveManager = preload("res://Scripts/Managers/SaveManager.gd")
const SETTINGS_PATH = "user://settings.cfg"

var simulation = Simulation.new()
var saves = SaveManager.new()
var company = null
var autosave = true

func _ready():
	var config = ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		autosave = bool(config.get_value("game", "autosave", true))
		OS.window_fullscreen = bool(config.get_value("game", "fullscreen", false))

func save_settings():
	var config = ConfigFile.new()
	config.set_value("game", "autosave", autosave)
	config.set_value("game", "fullscreen", OS.window_fullscreen)
	if config.save(SETTINGS_PATH) != OK:
		push_error("Could not save settings.")

func save_game():
	return company != null and saves.save(company)

func go_to(scene_name):
	var error = get_tree().change_scene("res://Scenes/Main/%s.tscn" % scene_name)
	if error != OK:
		push_error("Cannot open scene %s (error %d)" % [scene_name, error])

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
		save_game()
