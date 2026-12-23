extends Reference

const UI = preload("res://Scripts/UI/UI.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const FloorView = preload("res://Scripts/UI/FloorView.gd")

static func build(root, game):
	UI.tabs(root, game, "office_tab", ["Overview", "Floor", "Upgrades"])
	var c = game.company
	var cfg = game.sim.office
	match game.office_tab:
		"Overview":
			var costs = game.sim.daily_costs(c)
			var row = UI.hbox(root, 14)
			UI.stat(row, "Seats in use", "%d of %d" % [Staff.staff(c).size(), Office.seats(c, cfg).size()])
			UI.stat(row, "Condition", "%d%%" % int(c.condition))
			UI.stat(row, "Rent a day", UI.money(costs.rent))
			UI.stat(row, "Upkeep a day", UI.money(costs.maintenance))
			var v = UI.card(root, "Maintenance")
			v.add_child(UI.note("Wear lowers staff productivity and morale. A full repair costs %s." % UI.money(Office.repair_cost(c, cfg))))
			v.add_child(UI.command("Repair office", game, "repair", [], c.condition >= 100))
			var rooms = UI.card(root, "Rooms")
			for room in c.rooms:
				if room != null:
					UI.line(rooms, "%s, level %d" % [cfg.rooms[room.type].label, room.level], cfg.rooms[room.type].note)
		"Floor":
			_floor(root, game, c, cfg)
		"Upgrades":
			for key in cfg.upgrades:
				var u = cfg.upgrades[key]
				var v = UI.card(root, u.label)
				v.add_child(UI.note("%s Upkeep %s a day." % [u.note, UI.money(u.upkeep)]))
				var owned = key in c.upgrades
				v.add_child(UI.command("Installed" if owned else "Install for " + UI.money(u.cost), game, "buy_upgrade", [key], owned))

static func _floor(root, game, c, cfg):
	var view = FloorView.new()
	root.add_child(view)
	view.setup(c, cfg, game.slot)
	view.connect("room_clicked", game, "select_room")
	view.connect("tile_clicked", game, "click_tile")
	var room = c.rooms[game.slot]
	if room == null:
		var v = UI.card(root, "Build a room in the selected space")
		var grid = UI.grid(v, 2)
		for type in cfg.rooms:
			var r = cfg.rooms[type]
			var b = UI.command("%s, %s (+%s rent)" % [r.label, UI.money(r.cost), UI.money(r.rent)], game, "build", [game.slot, type])
			b.hint_tooltip = r.note
			grid.add_child(b)
		return
	var v = UI.card(root, cfg.rooms[room.type].label + ": choose a tool, then click a tile")
	var grid = UI.grid(v, 3)
	for key in cfg.items:
		var item = cfg.items[key]
		if room.type in item.rooms:
			var b = UI.toggle("%s %s" % [item.label, UI.money(item.cost)], game, "set_tool", [key], game.tool_item == key)
			b.hint_tooltip = "%s Upkeep %s a day." % [item.note, UI.money(item.upkeep)]
			grid.add_child(b)
	grid.add_child(UI.toggle("Upgrade a desk", game, "set_tool", ["upgrade"], game.tool_item == "upgrade"))
	grid.add_child(UI.toggle("Remove (no refund)", game, "set_tool", ["remove"], game.tool_item == "remove"))
	if cfg.items.has(game.tool_item):
		v.add_child(UI.note(cfg.items[game.tool_item].note))
	if room.level < int(cfg.max_level):
		v.add_child(UI.command("Expand to level %d for %s (more tiles, more rent)" % [room.level + 1, UI.money(Office.expand_cost(c, cfg, game.slot))], game, "expand", [game.slot]))
