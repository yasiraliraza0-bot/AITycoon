extends Reference
# The one place that turns completed research into bonuses. Products (Phase 4) read this too.

static func totals(c, cfg):
	var total = {"consulting": 0.0, "research_speed": 0.0, "compute_efficiency": 0.0, "compute_capacity": 0.0,
		"cloud_discount": 0.0, "cloud_limit": 0.0, "ops_saving": 0.0, "trust": 0.0, "language_quality": 0.0, "unlock": [],
		"serving_efficiency": 0.0, "components": [], "sizes": [], "quantization": [], "context": [], "training": [], "capability": {}}
	for id in c.completed:
		var effects = cfg.tech.techs[id].effects
		for key in effects:
			if key in ["unlock", "components", "sizes", "quantization", "context", "training"]:
				total[key] += effects[key]
			elif key == "capability":
				for skill in effects[key]:
					total.capability[skill] = total.capability.get(skill, 0) + int(effects[key][skill])
			elif total.has(key):
				total[key] += effects[key]
	for b in c.breakthroughs:
		if b.kind == "efficiency":
			total.compute_efficiency += 0.05
		elif b.kind == "accuracy":
			total.consulting += 0.05
	total.compute_efficiency = min(total.compute_efficiency, 0.5)
	total.serving_efficiency = min(total.serving_efficiency, 0.5)
	return total
