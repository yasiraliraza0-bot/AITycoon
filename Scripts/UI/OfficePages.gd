extends Reference

const UI = preload("res://Scripts/UI/UI.gd")
const Office = preload("res://Scripts/Office/Office.gd")
const Staff = preload("res://Scripts/Employees/Staff.gd")
const Tiers = preload("res://Scripts/Office/Tiers.gd")
const FloorView = preload("res://Scripts/UI/FloorView.gd")

static func build(root, game):
	UI.tabs(root, game, "office_tab", ["My office", "Next tier", "Floor", "Overview", "Upgrades"])
	var c = game.company
	var cfg = game.sim.office
	match game.office_tab:
		"My office":
			_tier(root, game, c, cfg, c.tier - 1)
		"Next tier":
			if c.tier < cfg.tiers.size():
				_tier(root, game, c, cfg, c.tier)
			else:
				UI.card(root, "Office progression").add_child(UI.note("You own the largest headquarters."))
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
		var tier = Tiers.current(c, cfg)
		v.add_child(UI.note("%d of %d room spaces used in the %s." % [Tiers.rooms_built(c), tier.rooms, tier.name]))
		var grid = UI.grid(v, 2)
		for type in cfg.rooms:
			var r = cfg.rooms[type]
			var b = UI.command("%s, %s (+%s rent)" % [r.label, UI.money(r.cost), UI.money(r.rent)], game, "build", [game.slot, type])
			b.hint_tooltip = r.note
			if not type in tier.allows or Tiers.rooms_built(c) >= int(tier.rooms):
				b.disabled = true
				b.hint_tooltip = "Needs a bigger office."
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
	if room.level < int(Tiers.current(c, cfg).level):
		v.add_child(UI.command("Expand to level %d for %s (more tiles, more rent)" % [room.level + 1, UI.money(Office.expand_cost(c, cfg, game.slot))], game, "expand", [game.slot]))

static func _tier(root, game, c, cfg, index):
	var t = cfg.tiers[index]
	var owned = index == c.tier - 1
	var v = UI.card(root, "Tier %d of %d" % [index + 1, cfg.tiers.size()])
	v.add_child(UI.label(t.name, 22, null, true))
	v.add_child(UI.note(t.about))
	var path = Tiers.image_path(t)
	var texture = load(path) if ResourceLoader.exists(path) else null
	if texture == null:
		v.add_child(UI.note("Picture unavailable: %s. Open the project once in the Godot editor to import it." % path))
	else:
		var picture = TextureRect.new()
		picture.texture = texture
		picture.expand = true
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.rect_min_size = Vector2(0, 340)
		v.add_child(picture)
		v.add_child(UI.button("Zoom in", game, "zoom_office", [texture]))
	var info = UI.card(root, "What this office gives")
	UI.line(info, "Hired employees", "%d of %d" % [Tiers.hired(c), t.staff] if owned else "up to %d" % t.staff)
	UI.line(info, "Desks placed (workspace)", str(Office.seats(c, cfg).size()) if owned else "up to %d room spaces, level %d" % [t.rooms, t.level])
	UI.line(info, "Rent and upkeep, before room and difficulty changes", "+%s and +%s a day" % [UI.money(t.rent), UI.money(t.upkeep)])
	UI.line(info, "Staff productivity", "+%d%%" % t.bonus)
	var names = []
	for type in t.allows:
		names.append(cfg.rooms[type].label)
	info.add_child(UI.note("Rooms: " + PoolStringArray(names).join(", ") + "."))
	info.add_child(UI.note("The picture shows the tier. Your own rooms and desks are on the Floor tab."))
	if not owned:
		var up = UI.card(root, "Move here for " + UI.money(t.cost))
		var needs = Tiers.missing(c, cfg)
		UI.line(up, "Requires", "%d hired employees, reputation %d" % [t.need_staff, t.need_reputation])
		if not needs.empty():
			up.add_child(UI.note("Still needed: " + PoolStringArray(needs).join(", ") + "."))
		var button = UI.button("Upgrade office", game, "upgrade_office")
		button.disabled = not needs.empty() or c.insolvent
		up.add_child(button)
