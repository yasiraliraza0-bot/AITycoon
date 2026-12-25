extends Reference
# Office rules. Commands return "" on success or a message for the player.

const Tiers = preload("res://Scripts/Office/Tiers.gd")

static func starting_rooms(cfg):
	var rooms = []
	for i in int(cfg.slots):
		rooms.append(null)
	rooms[0] = _room(cfg, "reception")
	rooms[1] = _room(cfg, "workspace")
	rooms[1].items[0] = "desk"
	rooms[1].items[1] = "desk"
	return rooms

static func _room(cfg, type):
	var items = []
	for i in int(cfg.tiles_by_level[0]):
		items.append("")
	return {"type": type, "level": 1, "items": items}

# Builds the rooms the tier allows and one desk per possible hire, at no extra
# charge: the move-in price covers it. Existing rooms and items are kept.
static func furnish(c, cfg):
	var tier = Tiers.current(c, cfg)
	for type in tier.allows:
		var have = false
		for room in c.rooms:
			if room != null and room.type == type:
				have = true
		var slot = c.rooms.find(null)
		if not have and slot >= 0 and Tiers.rooms_built(c) < int(tier.rooms):
			c.rooms[slot] = _room(cfg, type)
	for room in c.rooms:
		if room == null:
			continue
		room.level = int(max(room.level, tier.level))
		while room.items.size() < int(cfg.tiles_by_level[room.level - 1]):
			room.items.append("")
	var missing = int(tier.staff) - seats(c, cfg).size()
	for room in c.rooms:
		if room == null or not room.type in cfg.items.desk.rooms:
			continue
		for tile in room.items.size():
			if missing > 0 and room.items[tile] == "":
				room.items[tile] = "desk"
				missing -= 1

static func count(c, item, limit = 1000):
	var n = 0
	for room in c.rooms:
		if room != null:
			n += room.items.count(item)
	return int(min(n, limit))

static func level_of(c, type):
	var best = 0
	for room in c.rooms:
		if room != null and room.type == type:
			best = int(max(best, room.level))
	return best

static func seats(c, cfg):
	var list = []
	for slot in c.rooms.size():
		var room = c.rooms[slot]
		if room == null:
			continue
		for tile in room.items.size():
			var item = room.items[tile]
			if item != "" and cfg.items[item].get("seat", false):
				list.append({"slot": slot, "tile": tile, "room": room.type, "workstation": item == "workstation"})
	return list

# Extra rent above the two starting rooms.
static func extra_rent(c, cfg):
	var rent = 0
	for room in c.rooms:
		if room != null:
			rent += int(cfg.rooms[room.type].rent) * int(room.level)
	return int(max(0, rent - int(cfg.rooms.reception.rent) - int(cfg.rooms.workspace.rent)))

static func upkeep(c, cfg):
	var total = 0
	for room in c.rooms:
		if room == null:
			continue
		for item in room.items:
			if item != "":
				total += int(cfg.items[item].upkeep)
	for key in c.upgrades:
		total += int(cfg.upgrades[key].upkeep)
	return total

static func build(c, cfg, slot, type):
	if c.rooms[slot] != null:
		return "That space is already used."
	var tier = Tiers.current(c, cfg)
	if Tiers.rooms_built(c) >= int(tier.rooms):
		return "No more space in this office. Move to a bigger one."
	if not type in tier.allows:
		return "That room needs a bigger office."
	if not c.finance.spend("equipment", int(cfg.rooms[type].cost)):
		return "Not enough cash."
	c.rooms[slot] = _room(cfg, type)
	return ""

static func expand_cost(c, cfg, slot):
	var room = c.rooms[slot]
	return int(cfg.rooms[room.type].cost) * int(room.level) * 3 / 4

static func expand(c, cfg, slot):
	var room = c.rooms[slot]
	if room == null or room.level >= int(cfg.max_level):
		return "This room cannot be expanded."
	if room.level >= int(Tiers.current(c, cfg).level):
		return "Expanding further needs a bigger office."
	if not c.finance.spend("equipment", expand_cost(c, cfg, slot)):
		return "Not enough cash."
	room.level += 1
	while room.items.size() < int(cfg.tiles_by_level[room.level - 1]):
		room.items.append("")
	return ""

static func place(c, cfg, slot, tile, item):
	var room = c.rooms[slot]
	if room == null or room.items[tile] != "":
		return "Choose an empty tile."
	if not room.type in cfg.items[item].rooms:
		return "%s cannot go in the %s." % [cfg.items[item].label, cfg.rooms[room.type].label.to_lower()]
	if not c.finance.spend("equipment", int(cfg.items[item].cost)):
		return "Not enough cash."
	room.items[tile] = item
	return ""

# Removing refunds nothing and never leaves staff without a seat.
static func remove(c, cfg, slot, tile):
	var item = c.rooms[slot].items[tile]
	if item == "":
		return "That tile is empty."
	if cfg.items[item].get("seat", false) and seats(c, cfg).size() <= c.employees.size() - 1:
		return "Every seat is in use. Add another desk first."
	c.rooms[slot].items[tile] = ""
	return ""

static func upgrade_desk(c, cfg, slot, tile):
	if c.rooms[slot].items[tile] != "desk":
		return "Only a basic desk can be upgraded."
	if not c.finance.spend("equipment", int(cfg.items.workstation.cost) - int(cfg.items.desk.cost)):
		return "Not enough cash."
	c.rooms[slot].items[tile] = "workstation"
	return ""

static func buy_upgrade(c, cfg, key):
	if key in c.upgrades:
		return "Already installed."
	if not c.finance.spend("equipment", int(cfg.upgrades[key].cost)):
		return "Not enough cash."
	c.upgrades.append(key)
	return ""

static func repair_cost(c, cfg):
	var rooms = c.rooms.size() - c.rooms.count(null)
	return int(ceil(100.0 - c.condition)) * rooms * int(cfg.repair_cost_per_point_per_room)

static func repair(c, cfg):
	if c.condition >= 100:
		return "The office is already in perfect condition."
	if not c.finance.spend("maintenance", repair_cost(c, cfg)):
		return "Not enough cash."
	c.condition = 100.0
	return ""
