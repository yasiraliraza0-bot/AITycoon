extends Reference
# Company charter, funding rounds, investor mood, board goals, and losing control.

const Staff = preload("res://Scripts/Employees/Staff.gd")
const Rivals = preload("res://Scripts/Rivals/Rivals.gd")
const Calendar = preload("res://Scripts/Simulation/Calendar.gd")

const WINTER = 35.0
const BOOM = 70.0
const HYPE_BONUS = 1.3
const GOAL_DAYS = 365
const RELEASE_GOAL_DAYS = 540
const DANGER = 20.0
const SAFE = 25.0
const WARNING_DAYS = 90
const GRANT = 3000
const PARTNER_EQUITY = 10.0
const PARTNER_UNITS = 60
const PARTNER_DAYS = 365
const OPTION_GRANT = 0.5
const OPTION_COUNTER = 1.0
const BUYBACK_STEP = 5.0
const BUYBACK_PREMIUM = 1.2
const LOG_LIMIT = 30

static func empty_state():
	return {"charter": "profit", "ownership": 100.0, "confidence": 70.0, "round": 0, "goal": {},
		"mood": 50.0, "post_money": 0, "partner_units": 0, "partner_until": 0, "warning_until": 0, "ousted": false,
		"granted": {}, "log": []}

static func state(c):
	if not c.board.has("charter"):
		c.board = empty_state()
	return c.board

static func _note(c, text):
	var s = state(c)
	s.log.append({"day": c.day, "text": text})
	while s.log.size() > LOG_LIMIT:
		s.log.pop_front()

static func monthly_revenue(c):
	var total = int(c.business.get("last_income", 0)) # ventures
	for p in c.products:
		if p.status == "released":
			total += p.revenue_last
	return total

static func released(c):
	var n = 0
	for p in c.products:
		if p.status == "released":
			n += 1
	return n

static func mood_label(c):
	var mood = state(c).mood
	return "AI winter" if mood < WINTER else ("Boom" if mood > BOOM else "Normal market")

static func mood_factor(c):
	return 0.6 + state(c).mood * 0.008

static func valuation(c):
	var best = 0.0
	for p in c.products:
		if p.status == "released":
			best = max(best, p.quality)
	var base = c.finance.cash + 24 * monthly_revenue(c) + 5000 * c.completed.size() + 1000 * best
	return int(base * mood_factor(c))

static func next_round(c, sim):
	var index = state(c).round
	return sim.investors.rounds[index] if index < sim.investors.rounds.size() else null

# Empty text means the round is open.
static func blocked_reason(c, sim):
	var s = state(c)
	var r = next_round(c, sim)
	if s.charter == "nonprofit":
		return "A non-profit cannot sell shares."
	if r == null:
		return "There are no more rounds."
	if s.round > 0 and s.confidence < 40.0:
		return "Investors will not add money while the board's confidence is below 40."
	if c.reputation < int(r.need_reputation):
		return "Needs reputation %d." % int(r.need_reputation)
	if released(c) < int(r.need_released):
		return "Needs a released product."
	if monthly_revenue(c) < int(r.need_revenue):
		return "Needs product revenue of $%d a month." % int(r.need_revenue)
	return ""

static func offer_amount(c, sim, hype):
	var r = next_round(c, sim)
	return int(r.base * mood_factor(c) * (HYPE_BONUS if hype else 1.0)) if r != null else 0

static func _set_goal(c, kind, hype):
	var goal = {"kind": kind, "hype": hype}
	if kind == "release":
		goal["target"] = released(c) + 1
		goal["deadline"] = c.day + RELEASE_GOAL_DAYS
	else:
		var target = max(1500.0, monthly_revenue(c) * 1.3)
		goal["target"] = int(target * (1.5 if hype else 1.0))
		goal["deadline"] = c.day + GOAL_DAYS
	state(c).goal = goal

static func goal_progress(c):
	var goal = state(c).goal
	if goal.empty():
		return 0
	return released(c) if goal.kind == "release" else monthly_revenue(c)

static func goal_text(goal):
	if goal.kind == "release":
		return "Have %d released product%s" % [goal.target, "" if goal.target == 1 else "s"]
	return "Reach $%d of product revenue a month" % goal.target

static func _check_goal(c):
	var s = state(c)
	if s.goal.empty():
		return
	var goal = s.goal
	if goal_progress(c) >= goal.target:
		s.confidence = min(100.0, s.confidence + 20.0)
		_note(c, "Board goal met: %s." % goal_text(goal))
		_set_goal(c, "revenue", false)
	elif c.day >= goal.deadline:
		s.confidence = max(0.0, s.confidence - (35.0 if goal.hype else 25.0))
		if goal.hype:
			s.mood = max(0.0, s.mood - 10.0)
			_note(c, "You missed the promises behind the hype. Investors are cooling on AI.")
		else:
			_note(c, "Board goal missed: %s." % goal_text(goal))
		_set_goal(c, "revenue", false)

static func monthly(c, sim):
	var s = state(c)
	if s.ousted:
		return
	var year = str(Calendar.date_of(c.day).year)
	var usual = float(sim.investors.mood.get(year, 55))
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|mood" % [c.name, c.founder, c.day])
	var before = mood_label(c)
	s.mood = clamp(s.mood + (usual - s.mood) * 0.25 + rng.randf_range(-6.0, 6.0), 0.0, 100.0)
	if mood_label(c) != before:
		_note(c, "Market mood changed: %s." % mood_label(c))
	if s.partner_units > 0 and c.day >= s.partner_until:
		s.partner_units = 0
		_note(c, "The cloud partnership ended.")
	if s.charter == "nonprofit":
		var grant = int(GRANT * mood_factor(c))
		c.finance.earn(grant, "investment")
		return
	if s.round == 0:
		return
	s.confidence += clamp(60.0 - s.confidence, -1.0, 1.0)
	var reputation = c.marketing.reputation
	if reputation.public_perception < 30.0 or reputation.technical_credibility < 30.0:
		s.confidence = max(0.0, s.confidence - 3.0)
	_check_goal(c)
	_check_control(c)

# Below half the shares, a board that has lost faith can remove the founder.
static func _check_control(c):
	var s = state(c)
	if s.ownership >= 50.0 or s.confidence >= SAFE:
		if s.warning_until > 0:
			_note(c, "The board has dropped its plan to remove you.")
		s.warning_until = 0
		return
	if s.warning_until == 0:
		if s.confidence < DANGER:
			s.warning_until = c.day + WARNING_DAYS
			_note(c, "The board is considering removing you. You have %d days." % WARNING_DAYS)
	elif c.day >= s.warning_until:
		s.ousted = true
		c.insolvent = true # ends the game
		_note(c, "The board removed you from your own company.")

# --- commands: "" on success or a message for the player ---------------------

static func choose_charter(c, _sim, kind):
	var s = state(c)
	if not kind in ["profit", "nonprofit"] or kind == s.charter:
		return "That is already the company's form."
	var reputation = c.marketing.reputation
	if kind == "nonprofit":
		if s.round > 0 or s.partner_units > 0:
			return "Investors already own shares; it is too late to become a non-profit."
		reputation.public_perception = min(100.0, reputation.public_perception + 8.0)
		_note(c, "You are now a non-profit: grants instead of investors.")
	else:
		reputation.public_perception = max(0.0, reputation.public_perception - 10.0)
		_note(c, "You became a for-profit company. Some people are unhappy.")
	s.charter = kind
	return ""

static func raise_round(c, sim, hype):
	var reason = blocked_reason(c, sim)
	if reason != "":
		return reason
	var s = state(c)
	var r = next_round(c, sim)
	var amount = offer_amount(c, sim, hype)
	c.finance.earn(amount, "investment")
	s.ownership *= 1.0 - r.equity / 100.0
	s.post_money = int(amount * 100.0 / r.equity) # what investors say the company is worth
	s.round += 1
	_note(c, "Closed the %s: $%d for %d%% of the company." % [r.name, amount, int(r.equity)])
	_set_goal(c, "release" if s.round == 1 and released(c) == 0 else "revenue", bool(hype))
	return ""

static func sign_partnership(c, _sim):
	var s = state(c)
	if s.charter != "profit":
		return "A non-profit cannot trade shares."
	if s.partner_units > 0:
		return "A partnership is already running."
	if s.round == 0 and released(c) == 0:
		return "Cloud giants want to see a product or a funding round first."
	s.ownership *= 1.0 - PARTNER_EQUITY / 100.0
	s.partner_units = PARTNER_UNITS
	s.partner_until = c.day + PARTNER_DAYS
	_note(c, "A cloud giant takes %d%% and gives %d compute units for a year." % [int(PARTNER_EQUITY), PARTNER_UNITS])
	return ""

static func grant_options(c, _sim, employee_id):
	var s = state(c)
	var e = Staff.find(c.employees, employee_id)
	if e == null or employee_id == 0 or s.charter != "profit":
		return "Share options are not available for this person."
	if s.granted.has(str(employee_id)) and c.day - s.granted[str(employee_id)] < GOAL_DAYS:
		return "%s already got options this year." % e.name
	if s.ownership < 10.0:
		return "You have too few shares left to give away."
	s.ownership -= OPTION_GRANT
	s.granted[str(employee_id)] = c.day
	e.morale = min(100.0, e.morale + 20.0)
	_note(c, "%s received share options." % e.name)
	return ""

# Keep someone a rival wants by giving shares instead of cash.
static func counter_with_options(c, _sim, offer_id):
	var s = state(c)
	if s.charter != "profit" or s.ownership < 10.0:
		return "You cannot offer share options."
	for offer in Rivals.state(c).offers:
		if offer.id == offer_id:
			var e = Staff.find(c.employees, offer.employee)
			if e == null:
				break
			s.ownership -= OPTION_COUNTER
			e.morale = min(100.0, e.morale + 10.0)
			Rivals.state(c).offers.erase(offer)
			_note(c, "%s stayed for share options." % e.name)
			return ""
	return "That offer is no longer open."

# Investors never sell back for less than they paid, so a round cannot be undone at a profit.
static func buyback_price(c):
	return int(max(valuation(c), state(c).post_money) * BUYBACK_PREMIUM * BUYBACK_STEP / 100.0)

static func buy_back(c, _sim):
	var s = state(c)
	if s.ownership >= 100.0:
		return "You already own everything."
	if not c.finance.spend("buyback", buyback_price(c)):
		return "Buying back shares costs $%d." % buyback_price(c)
	s.ownership = min(100.0, s.ownership + BUYBACK_STEP)
	_note(c, "You bought back shares and now own %d%%." % int(s.ownership))
	_check_control(c)
	return ""
