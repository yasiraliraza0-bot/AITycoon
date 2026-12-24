extends Reference
# Phase 5 marketing and public-relations rules. Company-owned, deterministic,
# and independent of scene nodes. Godot 3.5 compatible.

const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const CAMPAIGN_TYPES = {
	"online_ads": {"label": "Online advertising", "reach": 4200.0, "conversion": 0.0030, "reputation": 0.35},
	"social_media": {"label": "Social media", "reach": 5200.0, "conversion": 0.0022, "reputation": 0.30},
	"search_marketing": {"label": "Search marketing", "reach": 3000.0, "conversion": 0.0040, "reputation": 0.40},
	"enterprise_outreach": {"label": "Enterprise outreach", "reach": 900.0, "conversion": 0.0120, "reputation": 0.55},
	"research_announcement": {"label": "Research announcement", "reach": 1800.0, "conversion": 0.0035, "reputation": 0.70}
}
const MIN_BUDGET = 500
const MAX_BUDGET = 500000
const MAX_ACTIVE = 3
const MAX_DURATION = 60
const MAX_HISTORY = 100
const REP_KEYS = ["customer_trust", "technical_credibility", "public_perception", "enterprise_reputation", "innovation"]

static func defaults():
	return {
		"next_campaign_id": 1,
		"campaigns": [],
		"next_pr_id": 1,
		"pr_events": [],
		"reputation": {
			"customer_trust": 50.0,
			"technical_credibility": 50.0,
			"public_perception": 50.0,
			"enterprise_reputation": 50.0,
			"innovation": 50.0
		}
	}

static func normalize(data):
	var result = defaults()
	if typeof(data) != TYPE_DICTIONARY:
		return result
	for key in ["next_campaign_id", "next_pr_id"]:
		var value = data.get(key, 1)
		if typeof(value) in [TYPE_INT, TYPE_REAL] and value >= 1 and value <= 1000000:
			result[key] = int(value)
	if typeof(data.get("campaigns")) == TYPE_ARRAY:
		for item in data.campaigns:
			if _valid_campaign(item):
				result.campaigns.append(item.duplicate(true))
	_trim_campaigns(result.campaigns)
	if typeof(data.get("pr_events")) == TYPE_ARRAY:
		for item in data.pr_events:
			if _valid_pr(item):
				result.pr_events.append(item.duplicate(true))
	if typeof(data.get("reputation")) == TYPE_DICTIONARY:
		for key in REP_KEYS:
			var score = data.reputation.get(key, 50.0)
			if typeof(score) in [TYPE_INT, TYPE_REAL] and score >= 0 and score <= 100:
				result.reputation[key] = float(score)
	return result

static func _valid_campaign(item):
	if typeof(item) != TYPE_DICTIONARY:
		return false
	for key in ["id", "name", "type", "status"]:
		if typeof(item.get(key)) != TYPE_STRING:
			return false
	if item.id.empty() or not CAMPAIGN_TYPES.has(item.type) or not item.status in ["active", "completed", "cancelled"]:
		return false
	for key in ["budget", "duration", "start_day", "end_day", "reach", "customers"]:
		var value = item.get(key)
		if not typeof(value) in [TYPE_INT, TYPE_REAL] or value < 0 or value > 1000000000000:
			return false
	var effectiveness = item.get("effectiveness")
	var refunded = item.get("refunded")
	if not typeof(effectiveness) in [TYPE_INT, TYPE_REAL] or effectiveness < 0 or effectiveness > 1 or typeof(refunded) != TYPE_BOOL:
		return false
	if item.name.strip_edges().empty() or item.budget < MIN_BUDGET or item.budget > MAX_BUDGET:
		return false
	if item.duration != floor(item.duration) or item.start_day != floor(item.start_day) or item.end_day != floor(item.end_day):
		return false
	if item.has("charge_day") and (not typeof(item.charge_day) in [TYPE_INT, TYPE_REAL] or item.charge_day < 0 or item.charge_day != floor(item.charge_day)):
		return false
	return item.duration >= 1 and item.duration <= MAX_DURATION and item.end_day >= item.start_day and item.end_day - item.start_day + 1 == item.duration

static func _valid_pr_option(option):
	if typeof(option) != TYPE_DICTIONARY:
		return false
	if typeof(option.get("label")) != TYPE_STRING or str(option.label).strip_edges().empty():
		return false
	if option.has("cost"):
		var cost = option.cost
		if not typeof(cost) in [TYPE_INT, TYPE_REAL] or cost < 0 or cost > 1000000000 or cost != floor(cost):
			return false
	if option.has("reputation"):
		if typeof(option.reputation) != TYPE_DICTIONARY:
			return false
		for key in option.reputation:
			var delta = option.reputation[key]
			if not key in REP_KEYS or not typeof(delta) in [TYPE_INT, TYPE_REAL] or delta < -100 or delta > 100:
				return false
	return true

static func _valid_pr(item):
	if typeof(item) != TYPE_DICTIONARY:
		return false
	for key in ["id", "title", "body"]:
		if typeof(item.get(key)) != TYPE_STRING or str(item[key]).strip_edges().empty():
			return false
	if typeof(item.get("resolution")) != TYPE_STRING:
		return false
	if not typeof(item.get("day")) in [TYPE_INT, TYPE_REAL] or item.day < 0 or item.day > 1000000000 or item.day != floor(item.day):
		return false
	if typeof(item.get("resolved")) != TYPE_BOOL or typeof(item.get("options")) != TYPE_ARRAY:
		return false
	if item.resolved and item.resolution.strip_edges().empty():
		return false
	if not item.resolved and not item.resolution.empty():
		return false
	if item.options.empty() or item.options.size() > 10:
		return false
	for option in item.options:
		if not _valid_pr_option(option):
			return false
	return true

# Strict validation for saved marketing state. Returns "" or the reason it was rejected.
static func validate_state(data):
	if typeof(data) != TYPE_DICTIONARY:
		return "marketing is not an object"
	for key in ["next_campaign_id", "next_pr_id"]:
		var value = data.get(key)
		if not typeof(value) in [TYPE_INT, TYPE_REAL] or value < 1 or value > 1000000 or value != floor(value):
			return "invalid " + key
	if typeof(data.get("campaigns")) != TYPE_ARRAY:
		return "campaigns is not an array"
	if data.campaigns.size() > 10000:
		return "campaign history is too large"
	var active_campaigns = 0
	var ids = {}
	for item in data.campaigns:
		if not _valid_campaign(item) or ids.has(item.id):
			return "invalid campaign"
		if item.status == "active":
			active_campaigns += 1
			if active_campaigns > MAX_ACTIVE:
				return "too many active campaigns"
		ids[item.id] = true
		if item.id.begins_with("mkt_") and int(item.id.substr(4)) >= int(data.next_campaign_id):
			return "next_campaign_id would repeat an ID"
	if typeof(data.get("pr_events")) != TYPE_ARRAY:
		return "pr_events is not an array"
	ids = {}
	for item in data.pr_events:
		if not _valid_pr(item) or ids.has(item.id):
			return "invalid PR event"
		ids[item.id] = true
		if item.id.begins_with("pr_") and int(item.id.substr(3)) >= int(data.next_pr_id):
			return "next_pr_id would repeat an ID"
	if typeof(data.get("reputation")) != TYPE_DICTIONARY:
		return "reputation is not an object"
	for key in REP_KEYS:
		var score = data.reputation.get(key)
		if not typeof(score) in [TYPE_INT, TYPE_REAL] or score < 0 or score > 100:
			return "invalid reputation"
	return ""

static func active_count(c):
	var count = 0
	for campaign in c.marketing.campaigns:
		if campaign.status == "active":
			count += 1
	return count

static func create_campaign(c, name, kind, budget, duration):
	if not CAMPAIGN_TYPES.has(kind):
		return "Choose a valid campaign type."
	if name.strip_edges().empty():
		return "Enter a campaign name."
	if not typeof(budget) in [TYPE_INT, TYPE_REAL] or budget < MIN_BUDGET or budget > MAX_BUDGET:
		return "Budget must be between $%d and $%d." % [MIN_BUDGET, MAX_BUDGET]
	if duration < 3 or duration > MAX_DURATION:
		return "Duration must be between 3 and %d days." % MAX_DURATION
	if active_count(c) >= MAX_ACTIVE:
		return "You can run at most %d campaigns at once." % MAX_ACTIVE
	if not c.finance.spend("operations", int(budget)):
		return "Not enough cash to fund this campaign."
	var id = int(c.marketing.next_campaign_id)
	c.marketing.next_campaign_id = id + 1
	c.marketing.campaigns.append({
		"id": "mkt_%d" % id, "name": name.strip_edges(), "type": kind,
		"budget": float(budget), "duration": int(duration),
		"start_day": c.day + 1, "end_day": c.day + int(duration), "charge_day": c.day,
		"status": "active", "reach": 0.0, "customers": 0,
		"effectiveness": _effectiveness(c, kind), "refunded": false
	})
	_trim_history(c)
	return "Campaign funded. It starts tomorrow."

static func cancel_campaign(c, campaign_id):
	for campaign in c.marketing.campaigns:
		if campaign.id != campaign_id or campaign.status != "active":
			continue
		var days_used = clamp(c.day - int(campaign.start_day) + 1, 0, int(campaign.duration))
		var unused = max(0, int(campaign.duration) - days_used)
		var refund = int(floor(float(campaign.budget) * float(unused) / float(campaign.duration)))
		if refund > 0 and not campaign.refunded:
			var charge_day = int(campaign.get("charge_day", int(campaign.start_day) - 1))
			var charge_date = Calendar.date_of(charge_day)
			var current_date = Calendar.date_of(int(c.day))
			var same_finance_month = charge_date.year == current_date.year and charge_date.month == current_date.month
			if not c.finance.refund("operations", refund, same_finance_month):
				return "Refund could not be recorded safely."
			campaign.refunded = true
		campaign.status = "cancelled"
		return "Campaign cancelled. Refund: $%d." % refund
	return "That campaign is no longer active."

static func advance_day(c):
	for campaign in c.marketing.campaigns:
		if campaign.status != "active" or c.day < campaign.start_day or c.day > campaign.end_day:
			continue
		var config = CAMPAIGN_TYPES[campaign.type]
		var reach = float(config.reach) * float(campaign.budget) / max(1.0, float(campaign.duration) * 500.0)
		reach = clamp(reach, 0.0, 20000.0)
		campaign.reach += reach
		var quality = _average_reputation(c.marketing)
		var gained = int(round(reach * float(config.conversion) * float(campaign.effectiveness) * (quality / 50.0)))
		gained = clamp(gained, 0, 500)
		campaign.customers += gained
		_deliver(c, gained)
		if c.day >= campaign.end_day:
			campaign.status = "completed"
			var rep_delta = clamp((campaign.effectiveness - 0.5) * float(config.reputation), -1.0, 1.5)
			_change_reputation(c.marketing, "public_perception", rep_delta)
			if gained > 0:
				_change_reputation(c.marketing, "customer_trust", min(0.5, float(gained) / 100.0))
	_trim_history(c)

# Customers go to released products, split evenly. Without one there is nobody to sign up.
# Keep a bounded campaign ledger while never removing active campaigns.
static func _trim_history(c):
	_trim_campaigns(c.marketing.campaigns)

static func _trim_campaigns(campaigns):
	while campaigns.size() > MAX_HISTORY + MAX_ACTIVE:
		var removed = false
		for i in range(campaigns.size()):
			if campaigns[i].status != "active":
				campaigns.remove(i)
				removed = true
				break
		if not removed:
			break

static func _deliver(c, gained):
	var live = []
	for p in c.products:
		if p.status == "released":
			live.append(p)
	if live.empty() or gained <= 0:
		return
	for i in live.size():
		live[i].customers += gained / live.size() + (1 if i < gained % live.size() else 0)

static func _effectiveness(c, kind):
	var skill = 0.0
	for employee in c.employees:
		if employee.role in ["marketing", "sales"]:
			skill += float(employee.skill) / 100.0
	return clamp(0.55 + min(0.25, skill * 0.08) + (_average_reputation(c.marketing) - 50.0) / 250.0, 0.2, 1.0)

static func _average_reputation(marketing):
	var total = 0.0
	for key in REP_KEYS:
		total += float(marketing.reputation.get(key, 50.0))
	return total / float(REP_KEYS.size())

static func _change_reputation(marketing, key, delta):
	marketing.reputation[key] = clamp(float(marketing.reputation.get(key, 50.0)) + delta, 0.0, 100.0)

static func add_pr_event(c, title, body, options):
	var id = int(c.marketing.next_pr_id)
	c.marketing.next_pr_id = id + 1
	var event = {"id": "pr_%d" % id, "day": c.day, "title": title, "body": body, "options": options, "resolved": false, "resolution": ""}
	c.marketing.pr_events.append(event)
	if c.marketing.pr_events.size() > 50:
		c.marketing.pr_events.pop_front()

static func resolve_pr(c, event_id, option_index):
	for event in c.marketing.pr_events:
		if event.id != event_id or event.resolved:
			continue
		if option_index < 0 or option_index >= event.options.size():
			return "Invalid PR decision."
		var option = event.options[option_index]
		if typeof(option) != TYPE_DICTIONARY:
			return "Invalid PR option."
		var cost = int(option.get("cost", 0))
		if cost > 0 and not c.finance.spend("operations", cost):
			return "Not enough cash for that response."
		event.resolved = true
		event.resolution = str(option.get("label", "Resolved"))
		if typeof(option.get("reputation")) == TYPE_DICTIONARY:
			for key in option.reputation:
				if key in REP_KEYS:
					_change_reputation(c.marketing, key, float(option.reputation[key]))
		return "PR response recorded: " + event.resolution
	return "This PR event was already resolved or no longer exists."
