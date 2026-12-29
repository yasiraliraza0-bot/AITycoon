extends Reference
# Training data choices and the risks of a training run. State lives in product.run.
# Every default is neutral: a small model on public datasets behaves as before.

const Infrastructure = preload("res://Scripts/Infrastructure/Infrastructure.gd")

const SOURCES = ["scraped", "licensed", "human", "synthetic"]
const SOURCE_LABELS = {"scraped": "Scraped web", "licensed": "Licensed data",
		"human": "Human feedback (RLHF)", "synthetic": "Synthetic data"}
const SOURCE_HELP = {"scraped": "Free and plentiful. More made-up answers, can be poisoned, and the public dislikes it.",
		"licensed": "Clean and legal. Best quality gain.",
		"human": "People rank answers. Cuts made-up answers the most.",
		"synthetic": "Cheap output from your own released model. Above 40% the model starts to collapse."}
const SIZE_SCALE = {"small": 1, "medium": 3, "large": 10, "massive": 30}
const COMPUTE_BILL = {"small": 0, "medium": 10000, "large": 60000, "massive": 250000}
const SOURCE_COST = {"scraped": 0, "licensed": 1500, "human": 2500, "synthetic": 200} # per 10%, times size
const CLEANING = ["None", "Basic", "Deep"]
const CLEANING_COST = [0, 1000, 3000]
const SAFETY = ["Off", "Standard", "Strict"]
const SAFETY_COST = [0, 2000, 6000]
const CHECKPOINTS = {"off": {"label": "Off", "speed": 1.0, "loss": 0.40},
		"regular": {"label": "Regular", "speed": 0.95, "loss": 0.10},
		"frequent": {"label": "Frequent", "speed": 0.88, "loss": 0.03}}
const RISK_PER_DAY = {"small": 0.0, "medium": 0.006, "large": 0.012, "massive": 0.02}
const BASE_HALLUCINATION = 12.0
const RED_TEAM_COST = 3000
const RED_TEAM_DAYS = 10

static func defaults():
	return {"mix": {"scraped": 0, "licensed": 0, "human": 0, "synthetic": 0}, "cleaning": 0,
		"safety": 0, "checkpoints": "off", "incident": "", "setback": 0, "generations": 0,
		"red_team": false, "telemetry": false, "days": 0, "log": []}

static func of(p):
	if not p.has("run"):
		p["run"] = defaults()
	return p.run

static func blocked(p):
	return p.has("run") and p.run.incident != ""

static func _size(p):
	return p.model.model_size if p.has("model") else "small"

static func public_share(run):
	var used = 0
	for source in SOURCES:
		used += int(run.mix[source])
	return 100 - used

# Change to release quality from data, cleaning and safety work (the "alignment tax").
static func quality_modifier(run):
	var synthetic = float(run.mix.synthetic)
	var value = run.mix.scraped * 0.08 + run.mix.licensed * 0.12 + run.mix.human * 0.06
	value += min(synthetic, 40.0) * 0.1 - max(0.0, synthetic - 40.0) * 0.3 * (1 + run.generations)
	return value + run.cleaning * 1.5 - run.safety * 1.5

# Percent of answers that are made up.
static func hallucination(run):
	var synthetic = float(run.mix.synthetic)
	var value = BASE_HALLUCINATION + run.mix.scraped * 0.06 - run.mix.licensed * 0.02 - run.mix.human * 0.12
	value += max(0.0, synthetic - 40.0) * 0.05 * (1 + run.generations)
	value -= run.cleaning + run.safety * 3 + (5 if run.red_team else 0)
	return clamp(value + run.setback, 1.0, 40.0)

# Everything paid before the first day of training.
static func upfront_cost(p):
	var run = of(p)
	var scale = SIZE_SCALE[_size(p)]
	var total = COMPUTE_BILL[_size(p)] + (CLEANING_COST[run.cleaning] + SAFETY_COST[run.safety]) * scale
	for source in SOURCES:
		total += int(run.mix[source] / 10) * SOURCE_COST[source] * scale
	return total

# Chance per day of a loss spike or hardware failure. Unreliable owned servers add to it.
static func daily_risk(c, sim, p):
	var run = of(p)
	var risk = RISK_PER_DAY[_size(p)]
	if risk <= 0.0:
		return 0.0
	risk *= 1.0 + 2.0 * run.mix.scraped / 100.0 * [1.0, 0.5, 0.0][run.cleaning]
	# Only hosted servers count; spares in the cupboard cannot fail a run.
	var hosted = Infrastructure.summary(c, sim.hardware, 0.0)
	if hosted.servers_hosted > 0:
		risk *= 1.0 + 3.0 * clamp(1.0 - hosted.reliability, 0.0, 0.5)
	return risk

static func _note(c, run, text):
	run.log.append({"day": c.day, "text": text})
	while run.log.size() > 6:
		run.log.pop_front()

# Called after a paid day of first-time training. Seeded, so reloading cannot change it.
static func training_day(c, sim, p):
	var run = of(p)
	run.days += 1
	var risk = daily_risk(c, sim, p)
	if risk <= 0.0:
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%d|train" % [c.name, p.id, run.days])
	if rng.randf() >= risk:
		return
	if rng.randf() < 0.6:
		run.incident = "loss_spike"
		_note(c, run, "Loss spike: the training curve turned unstable. Training is paused.")
	else:
		var lost = min(p.progress, CHECKPOINTS[run.checkpoints].loss * p.dev_needed)
		p.progress -= lost
		_note(c, run, "Hardware failure: rolled back %d%% of the run." % int(round(100.0 * lost / max(1, p.dev_needed))))

# Data and trust effects of a released product, once a month.
static func monthly(c, p):
	var run = of(p)
	var reputation = c.marketing.reputation
	if run.telemetry:
		reputation.public_perception = max(0.0, reputation.public_perception - 0.4)
	var chance = max(0.0, hallucination(run) - 18.0) * 0.02
	if chance <= 0.0:
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%d|scandal" % [c.name, p.id, c.day])
	if rng.randf() < chance:
		reputation.public_perception = max(0.0, reputation.public_perception - 5.0)
		reputation.customer_trust = max(0.0, reputation.customer_trust - 5.0)
		p.customers = int(p.customers * 0.92)
		_note(c, run, "Scandal: a made-up answer went viral. Trust and customers fell.")

# Points off the satisfaction target; a little back for very reliable models.
static func satisfaction_penalty(p):
	var rate = hallucination(of(p))
	return (rate - BASE_HALLUCINATION) * (0.8 if rate > BASE_HALLUCINATION else 0.4)

static func on_launch(c, p):
	var reputation = c.marketing.reputation
	reputation.public_perception = max(0.0, reputation.public_perception - of(p).mix.scraped * 0.05)

# --- commands: "" on success or a message for the player ---------------------

static func _product(c, id):
	for p in c.products:
		if p.id == id:
			return p
	return null

static func set_training_mix(c, _sim, id, source, change):
	var p = _product(c, id)
	if p == null or p.status != "draft" or not source in SOURCES:
		return "Training data can only be chosen before development starts."
	var run = of(p)
	var value = int(run.mix[source]) + int(change)
	if value < 0 or value > 100:
		return "Each source is between 0% and 100%."
	if int(change) > public_share(run):
		return "The mix is full. Lower another source first."
	if source == "synthetic" and int(change) > 0:
		var has_model = false
		for other in c.products:
			has_model = has_model or other.status == "released"
		if not has_model:
			return "Synthetic data needs a released product of your own to generate it."
	run.mix[source] = value
	return ""

static func set_training_option(c, _sim, id, key, value):
	var p = _product(c, id)
	if p == null or not p.status in ["draft", "development"]:
		return "That can no longer be changed."
	var run = of(p)
	if key == "checkpoints" and CHECKPOINTS.has(value):
		run.checkpoints = value # may be changed while training
		return ""
	if p.status == "draft" and key in ["cleaning", "safety"] and int(value) in [0, 1, 2]:
		run[key] = int(value)
		return ""
	return "That can no longer be changed."

static func resolve_incident(c, _sim, id, choice):
	var p = _product(c, id)
	if p == null or not blocked(p) or not choice in ["lower", "push"]:
		return "There is nothing to decide."
	var run = p.run
	if choice == "lower":
		p.progress = max(0.0, p.progress - 0.05 * p.dev_needed)
		_note(c, run, "Learning rate lowered. A little work was redone.")
	else:
		var rng = RandomNumberGenerator.new()
		rng.seed = hash("%s|%d|%d|push" % [c.name, p.id, run.days])
		if rng.randf() < 0.5:
			_note(c, run, "Pushed through. The curve recovered.")
		else:
			p.progress = max(0.0, p.progress - 0.25 * p.dev_needed)
			run.setback = int(min(20, run.setback + 3))
			_note(c, run, "Pushed through and it diverged: a quarter of the run was lost.")
	run.incident = ""
	return ""

static func red_team(c, _sim, id):
	var p = _product(c, id)
	if p == null or p.status != "ready":
		return "Red teaming happens when a product is ready to launch."
	var run = of(p)
	if run.red_team:
		return "This model has already been red teamed."
	if not c.finance.spend("development", RED_TEAM_COST * SIZE_SCALE[_size(p)]):
		return "Not enough cash."
	run.red_team = true
	p.status = "testing"
	p.days_left = RED_TEAM_DAYS
	_note(c, run, "Red team hired to break the model before launch.")
	return ""

static func set_telemetry(c, _sim, id, on):
	var p = _product(c, id)
	if p == null or p.status != "released":
		return "Only a released product has user prompts."
	of(p).telemetry = bool(on)
	return ""
