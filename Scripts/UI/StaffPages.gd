extends Reference

const UI = preload("res://Scripts/UI/UI.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")

static func build(root, game):
	UI.tabs(root, game, "staff_tab", ["Directory", "Recruit", "Departments"])
	var c = game.company
	var cfg = game.sim.office
	var seats = Staff.seating(c, cfg)
	match game.staff_tab:
		"Directory":
			var person = Staff.find(c.employees, game.profile_id)
			if person != null:
				_profile(root, game, person, seats)
			var v = UI.card(root, "Team")
			for e in c.employees:
				var h = UI.hbox(v)
				var text = "%s, %s" % [e.name, "Founder" if e.id == 0 else cfg.roles[e.role].label]
				h.add_child(UI.clipped(text))
				if e.id != 0:
					h.add_child(UI.label("Morale %d, productivity %d%%" % [int(e.morale), int(100 * Staff.productivity(c, cfg, e, seats))], 0, UI.color("MUTED")))
				h.add_child(UI.button("Profile", game, "show_profile", [e.id]))
			if not c.former.empty():
				var past = UI.card(root, "Former employees")
				for e in c.former:
					UI.line(past, e.name, "%s, %s" % [cfg.roles[e.role].label, e.status])
		"Recruit":
			var head = UI.card(root, "Candidates")
			head.add_child(UI.note("Free desks: %d. Hiring fee is %d days of salary. New candidates arrive every 30 days." % [int(max(0, Office.seats(c, cfg).size() - Staff.staff(c).size())), Staff.HIRING_DAYS]))
			head.add_child(UI.command("Search again for " + UI.money(Staff.SEARCH_COST), game, "search", []))
			for e in c.candidates:
				var v = UI.card(root, "%s, %s" % [e.name, cfg.roles[e.role].label])
				v.add_child(UI.note("%s %d, teamwork %d, %d years. Salary %s a day. %s" % [cfg.roles[e.role].skill, e.skill, e.teamwork, e.experience / 365, UI.money(e.salary_per_day), _effect_text(e.role)]))
				v.add_child(UI.command("Hire for " + UI.money(e.salary_per_day * Staff.HIRING_DAYS), game, "hire", [e.id]))
		"Departments":
			var fx = Staff.effects(c, cfg)
			var v = UI.card(root, "What your team does today")
			v.add_child(UI.note("Researchers work only on projects they are assigned to, on the Research page."))
			UI.line(v, "Consulting bonus (developers and sales)", "+%d%%" % int(round(100 * (fx.development + fx.sales))))
			UI.line(v, "Operations and upkeep savings", "%d%%" % int(round(100 * (1.0 - (1.0 - fx.savings) * max(0.5, 1.0 - 0.25 * fx.infrastructure)))))
			UI.line(v, "Reputation from marketing every 30 days", "+%d" % int(fx.awareness + 0.5))
			UI.line(v, "Morale support from administrators", "+%d" % int(round(fx.support)))
			for key in cfg.departments:
				var card = UI.card(root, cfg.departments[key].label)
				var names = []
				for e in Staff.staff(c):
					if e.department == key:
						names.append(e.name)
				card.add_child(UI.note(PoolStringArray(names).join(", ") if not names.empty() else "No one assigned."))

static func _effect_text(role):
	return {"research_scientist": "Research specialist: theory, networks, safety.", "nlp_researcher": "Research specialist: language.",
		"cv_engineer": "Research specialist: vision and robotics.", "ai_researcher": "Speeds up research.", "ml_engineer": "Speeds up research and adds consulting income.",
		"developer": "Adds consulting income.", "data_scientist": "Speeds up research.",
		"infrastructure": "Cuts operating costs and boosts server racks.", "marketing": "Builds reputation.",
		"sales": "Adds consulting income.", "finance": "Cuts operations and upkeep costs.",
		"admin": "Raises team morale."}[role]

static func _profile(root, game, e, seats):
	var c = game.company
	var cfg = game.sim.office
	var v = UI.card(root, "Profile")
	v.add_child(UI.label(e.name, 22, null, true))
	if e.id == 0:
		v.add_child(UI.note("Founder. Provides the base research speed and draws %s a day. The founder needs no desk and cannot be dismissed." % UI.money(e.salary_per_day)))
		return
	UI.line(v, "Employee ID", str(e.id))
	UI.line(v, "Role", cfg.roles[e.role].label)
	UI.line(v, "Status", e.status.capitalize())
	UI.line(v, "Salary", UI.money(e.salary_per_day) + " a day")
	UI.line(v, "Experience", "%d years, %d days" % [e.experience / 365, e.experience % 365])
	UI.line(v, cfg.roles[e.role].skill, str(e.skill))
	UI.line(v, "Teamwork", str(e.teamwork))
	UI.line(v, "Morale", str(int(e.morale)))
	UI.line(v, "Productivity", "%d%%" % int(100 * Staff.productivity(c, cfg, e, seats)))
	v.add_child(UI.note(_effect_text(e.role) + " Below 25 morale for 30 days, they resign."))
	v.add_child(UI.label("Department (outside their profession, output halves)", 0, UI.color("MUTED")))
	var grid = UI.grid(v, 5)
	for key in cfg.departments:
		grid.add_child(UI.toggle(cfg.departments[key].label, game, "run", ["assign", [e.id, key]], e.department == key))
	var h = UI.hbox(v)
	h.add_child(UI.command("Give a 10% raise", game, "give_raise", [e.id]))
	var sure = game.confirm_fire == e.id
	h.add_child(UI.button("Confirm dismissal" if sure else "Dismiss (severance %s)" % UI.money(e.salary_per_day * Staff.SEVERANCE_DAYS), game, "dismiss", [e.id]))
