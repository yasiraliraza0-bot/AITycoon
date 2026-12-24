extends Control

const UI = preload("res://Scripts/UI/UI.gd")
const KEYS = ["easy", "normal", "hard"]

var company_input
var founder_input
var difficulty
var difficulty_note
var status
var confirm

func _ready():
	var v = UI.screen(self, "Found your company", "You start with $100,000 in January 2014.")
	company_input = _field(v, "Company name")
	founder_input = _field(v, "Founder name")
	v.add_child(UI.label("Difficulty"))
	difficulty = OptionButton.new()
	for key in KEYS:
		difficulty.add_item(GameManager.simulation.data.difficulties[key].label)
	difficulty.connect("item_selected", self, "_on_difficulty")
	v.add_child(difficulty)
	difficulty_note = UI.note("")
	v.add_child(difficulty_note)
	difficulty.select(1)
	_on_difficulty(1)
	status = UI.label("", 0, UI.color("BAD"))
	v.add_child(status)
	v.add_child(UI.button("Start company", self, "_on_start"))
	v.add_child(UI.button("Back", GameManager, "go_to", ["MainMenu"]))
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Starting a new company replaces your saved game."
	confirm.connect("confirmed", self, "_create")
	add_child(confirm)
	company_input.grab_focus()

func _field(parent, title):
	parent.add_child(UI.label(title))
	var input = LineEdit.new()
	input.max_length = 32
	input.connect("text_entered", self, "_on_entered")
	parent.add_child(input)
	return input

func _on_entered(_text):
	_on_start()

func _on_difficulty(index):
	difficulty_note.text = GameManager.simulation.data.difficulties[KEYS[index]].note

func _on_start():
	if company_input.text.strip_edges().empty() or founder_input.text.strip_edges().empty():
		status.text = "Enter a company name and a founder name."
	elif GameManager.saves.has_save():
		confirm.popup_centered()
	else:
		_create()

func _create():
	GameManager.company = GameManager.simulation.new_company(
		company_input.text, founder_input.text, KEYS[difficulty.selected])
	if not GameManager.save_game():
		status.text = GameManager.saves.last_error
		return
	GameManager.go_to("Game")
