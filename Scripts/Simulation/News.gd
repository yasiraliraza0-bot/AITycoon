extends Reference
# Industry news and scheduled world effects (GDD section 14).
# Every event is derived from the day counter, so nothing new is saved:
# loading any older save and advancing time replays exactly the same news.

const CATEGORIES = ["research", "hardware", "industry", "funding", "market", "regulation"]
const EFFECT_KINDS = ["consulting_demand", "research_cost"]
const DATA_PATH = "res://Data/Events/industry_news.json"
const MAX_DAY = 100000
const MIN_MULTIPLIER = 0.25
const MAX_MULTIPLIER = 4.0

var events = []

func _init(path = DATA_PATH):
	events = _load(path)

# Events already published at 'day', newest first.
func published(day):
	var result = []
	for e in events:
		if e.day <= day:
			result.append(e)
	result.invert()
	return result

# The newest published events, newest first.
func latest(day, count, offset = 0):
	var p = published(day)
	var start = max(0, offset)
	var n = min(max(0, count), max(0, p.size() - start))
	if n <= 0:
		return []
	return p.slice(start, start + n - 1) # Godot 3 slice end is inclusive

# One row per effect kind. The multiplier is the actual combined value.
# next_change is the first expiry, when the combined value may change.
func active_effect_groups(day):
	var groups = {}
	for e in events:
		var effect = e.effect
		if effect == null or e.day > day or day >= e.day + effect.days:
			continue
		var expiry = e.day + effect.days - 1
		if not groups.has(effect.kind):
			groups[effect.kind] = {
				"kind": effect.kind, "multiplier": 1.0,
				"next_change": expiry, "sources": []
			}
		var group = groups[effect.kind]
		group.multiplier *= effect.multiplier
		group.next_change = min(group.next_change, expiry)
		group.sources.append(e.headline)
	var result = []
	for kind in groups:
		var group = groups[kind]
		group.multiplier = clamp(group.multiplier, MIN_MULTIPLIER, MAX_MULTIPLIER)
		result.append(group)
	return result

# Effects active on 'day', for the News page.
func active_effects(day):
	var result = []
	for e in events:
		var effect = e.effect
		if effect != null and e.day <= day and day < e.day + effect.days:
			result.append({"kind": effect.kind, "multiplier": effect.multiplier,
				"until": e.day + effect.days - 1, "source": e.headline})
	return result

# Overlapping windows of the same kind multiply, within sane bounds.
func consulting_multiplier(day):
	return _multiplier(day, "consulting_demand")

func research_multiplier(day):
	return _multiplier(day, "research_cost")

func _multiplier(day, kind):
	var m = 1.0
	for e in events:
		var effect = e.effect
		if effect != null and effect.kind == kind and e.day <= day and day < e.day + effect.days:
			m *= effect.multiplier
	return clamp(m, MIN_MULTIPLIER, MAX_MULTIPLIER)

func _load(path):
	var file = File.new()
	if file.open(path, File.READ) != OK:
		push_error("News: cannot open " + path)
		return []
	var parsed = JSON.parse(file.get_as_text())
	file.close()
	if parsed.error != OK:
		push_error("News: %s line %d: %s" % [path, parsed.error_line, parsed.error_string])
		return []
	var raw = parsed.result
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("events")) != TYPE_ARRAY:
		push_error("News: %s must hold an 'events' array" % path)
		return []
	var result = []
	for i in raw.events.size():
		var e = _validated(raw.events[i], i, path)
		if e != null:
			result.append(e)
	result.sort_custom(self, "_by_day")
	return result

func _by_day(a, b):
	return a.day < b.day

# Invalid entries are reported and skipped, never crash the day tick.
func _validated(raw, index, path):
	var where = "News: event %d in %s" % [index, path]
	if typeof(raw) != TYPE_DICTIONARY:
		push_error(where + " is not an object")
		return null
	for key in ["day", "headline", "text", "category"]:
		if not raw.has(key):
			push_error(where + " lacks " + key)
			return null
	var day = raw.day
	if not typeof(day) in [TYPE_INT, TYPE_REAL] or day < 0 or day > MAX_DAY or day != floor(day):
		push_error(where + " has a bad day")
		return null
	if typeof(raw.headline) != TYPE_STRING or raw.headline.empty() \
			or typeof(raw.text) != TYPE_STRING or raw.text.empty() \
			or typeof(raw.category) != TYPE_STRING or not raw.category in CATEGORIES:
		push_error(where + " has bad text fields")
		return null
	var effect = null
	if raw.has("effect") and raw.effect != null:
		effect = _validated_effect(raw.effect, where)
		if effect == null:
			return null
	return {"day": int(day), "headline": raw.headline, "text": raw.text,
		"category": raw.category, "effect": effect}

func _validated_effect(raw, where):
	if typeof(raw) != TYPE_DICTIONARY:
		push_error(where + " has an invalid effect")
		return null
	for key in ["kind", "multiplier", "days"]:
		if not raw.has(key):
			push_error(where + " effect lacks " + key)
			return null
	var days = raw.days
	if typeof(raw.kind) != TYPE_STRING or not raw.kind in EFFECT_KINDS \
			or not typeof(raw.multiplier) in [TYPE_INT, TYPE_REAL] \
			or raw.multiplier < MIN_MULTIPLIER or raw.multiplier > MAX_MULTIPLIER \
			or not typeof(days) in [TYPE_INT, TYPE_REAL] or days < 1 or days > 3650 or days != floor(days):
		push_error(where + " effect has bad values")
		return null
	return {"kind": raw.kind, "multiplier": float(raw.multiplier), "days": int(days)}
