extends Reference
# Office tiers: limits, costs and upgrade rules. Definitions are in Data/office_tiers.json.

static func current(c, cfg):
	return cfg.tiers[c.tier - 1]

static func rooms_built(c):
	return c.rooms.size() - c.rooms.count(null)

static func hired(c):
	var n = 0
	for e in c.employees:
		if e.id != 0:
			n += 1
	return n

static func image_path(tier):
	return "res://Assets/Offices/%s.webp" % tier.image

# Unmet requirements for the next tier; empty means it can be bought.
static func missing(c, cfg):
	var list = []
	if c.tier >= cfg.tiers.size():
		return ["This is the highest tier."]
	var next = cfg.tiers[c.tier]
	if hired(c) < int(next.need_staff):
		list.append("%d hired employees (you have %d)" % [next.need_staff, hired(c)])
	if c.reputation < int(next.need_reputation):
		list.append("Reputation %d (you have %d)" % [next.need_reputation, c.reputation])
	if c.finance.cash < int(next.cost):
		list.append("$%d in cash" % next.cost)
	return list

# Changes only the tier and cash; staff, rooms and research stay as they are.
static func upgrade(c, cfg):
	var needs = missing(c, cfg)
	if not needs.empty():
		return "Not yet: " + PoolStringArray(needs).join(", ") + "."
	if not c.finance.spend("equipment", int(cfg.tiers[c.tier].cost)):
		return "Not enough cash."
	c.tier += 1
	return ""

# Smallest tier that holds an older save's rooms and staff, so nothing is lost.
static func fitting(c, cfg):
	for i in cfg.tiers.size():
		var t = cfg.tiers[i]
		var fits = rooms_built(c) <= int(t.rooms) and hired(c) <= int(t.staff)
		for room in c.rooms:
			if room != null and (room.level > int(t.level) or not room.type in t.allows):
				fits = false
		if fits:
			return i + 1
	return cfg.tiers.size()
