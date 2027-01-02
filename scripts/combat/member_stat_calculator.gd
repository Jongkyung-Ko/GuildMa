extends RefCounted
class_name MemberStatCalculator

## Guild member / lord combat stats from design v1.2.
## Formula: (job_base × grade_base) + (job_growth × grade_growth × (L-1))
## Equipment / buffs are applied by callers after this result.

const DESIGN_PATH := "res://data/design/member_stats.json"

static var _cache: Dictionary = {}


static func _design() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(DESIGN_PATH):
		return {}
	var f := FileAccess.open(DESIGN_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_cache = parsed
	return _cache


static func normalize_grade(raw: Variant) -> String:
	var g := str(raw).strip_edges().to_upper()
	var design := _design()
	var grades: Dictionary = design.get("grades", {})
	if grades.has(g):
		return g
	var legacy: Dictionary = design.get("legacy_rarity_to_grade", {})
	var key := str(raw).strip_edges()
	if legacy.has(key):
		return str(legacy[key])
	if legacy.has(key.to_lower()):
		return str(legacy[key.to_lower()])
	return "C"


static func rare_chance_mult(grade: String) -> float:
	var design := _design()
	var g := normalize_grade(grade)
	var row: Dictionary = design.get("grades", {}).get(g, {})
	return float(row.get("rare_chance_mult", 1.0))


static func rare_acquire_chance(base_chance: float, grade: String) -> float:
	return minf(1.0, base_chance * rare_chance_mult(grade))


static func compute_member(member: Dictionary) -> Dictionary:
	if member.is_empty():
		return {}
	var job := str(member.get("job", "dps"))
	if job == "lord":
		return compute_lord(member)
	var design := _design()
	var jobs: Dictionary = design.get("jobs", {})
	if not jobs.has(job):
		# Unknown job — fall back to dps baseline so combat still boots.
		job = "dps"
	var job_row: Dictionary = jobs[job]
	var base: Dictionary = job_row.get("base", {})
	var growth: Dictionary = job_row.get("growth", {})
	var level: int = maxi(1, int(member.get("level", 1)))
	var grade := normalize_grade(member.get("grade", member.get("rarity", "C")))
	var grade_row: Dictionary = design.get("grades", {}).get(grade, {"base_mult": 1.0, "growth_mult": 1.0})
	var base_mult: float = float(grade_row.get("base_mult", 1.0))
	var growth_mult: float = float(grade_row.get("growth_mult", 1.0))
	var core: Array = design.get("grade_core_stats", ["hp", "mp", "atk", "matk", "def", "mdef"])
	var out := {
		"hp": 0.0, "mp": 0.0, "atk": 0.0, "matk": 0.0, "def": 0.0, "mdef": 0.0,
		"aspd": float(base.get("aspd", 1.0)),
		"move": float(base.get("move", 3.0)),
		"range": float(base.get("range", 1.5)),
		"crit": float(base.get("crit", 0.05)),
		"dodge": float(design.get("common", {}).get("base_dodge_chance", 0.03)),
		"job": job,
		"grade": grade,
		"level": level,
	}
	for key in core:
		var b: float = float(base.get(key, 0))
		var g: float = float(growth.get(key, 0))
		out[key] = (b * base_mult) + (g * growth_mult * float(level - 1))
	return out


## Mean stats without gear. Empty when nobody else fights.
static func average_of(mates: Array) -> Dictionary:
	var out := {"hp": 0.0, "atk": 0.0, "matk": 0.0, "def": 0.0, "mdef": 0.0}
	if mates.is_empty():
		return {}
	for m in mates:
		var row: Dictionary = compute_member(m)
		for key in out:
			out[key] += float(row.get(key, 0.0)) / float(mates.size())
	return out


## What a lord gains to reach the party mean. Battles and the menus both use this. Design: lord skills 7.
static func lord_gain(member: Dictionary, average: Dictionary) -> Dictionary:
	var own: Dictionary = compute_member(member)
	var add := {}
	for key in average:
		add[key] = maxf(0.0, float(average[key]) - float(own.get(key, 0.0)))
	return add


static func compute_lord(member: Dictionary) -> Dictionary:
	var design := _design()
	var lord: Dictionary = design.get("lord", {})
	var initial_attrs: Dictionary = lord.get("initial_attrs", {})
	var derived: Dictionary = lord.get("initial_derived", {}).duplicate(true)
	var per_point: Dictionary = lord.get("per_point", {})
	var stats: Dictionary = member.get("stats", {})
	if typeof(stats) != TYPE_DICTIONARY:
		stats = {}
	# Delta from design initial attrs (10/10/10/10/10). Extra points from level-ups.
	for attr in ["str", "int", "vit", "agi", "wis"]:
		var cur: float = float(stats.get(attr, initial_attrs.get(attr, 10)))
		var base_attr: float = float(initial_attrs.get(attr, 10))
		var delta: float = cur - base_attr
		if absf(delta) < 0.0001:
			continue
		var effects: Dictionary = per_point.get(attr, {})
		for eff_key in effects.keys():
			var amount: float = float(effects[eff_key]) * delta
			match str(eff_key):
				"aspd_pct_points":
					derived["aspd"] = float(derived.get("aspd", 1.0)) + amount / 100.0
				"dodge_pct_points":
					derived["dodge"] = float(derived.get("dodge", design.get("common", {}).get("base_dodge_chance", 0.03))) + amount / 100.0
				_:
					derived[eff_key] = float(derived.get(eff_key, 0.0)) + amount
	## Point spend can raise HP faster than MP (VIT +12 HP, WIS +8 MP).
	## Keep max MP at least as high as max HP so the first hunt pool does not fall behind.
	if float(derived.get("mp", 0.0)) < float(derived.get("hp", 0.0)):
		derived["mp"] = float(derived.get("hp", 0.0))
	var dodge_cap: float = float(lord.get("dodge_cap", 0.35))
	derived["dodge"] = clampf(float(derived.get("dodge", design.get("common", {}).get("base_dodge_chance", 0.03))), 0.0, dodge_cap)
	if not derived.has("crit"):
		derived["crit"] = float(design.get("common", {}).get("base_crit_chance", 0.05))
	derived["job"] = "lord"
	derived["grade"] = "C"
	derived["level"] = maxi(1, int(member.get("level", 1)))
	derived["attrs"] = {
		"str": float(stats.get("str", initial_attrs.get("str", 10))),
		"int": float(stats.get("int", initial_attrs.get("int", 10))),
		"vit": float(stats.get("vit", initial_attrs.get("vit", 10))),
		"agi": float(stats.get("agi", initial_attrs.get("agi", 10))),
		"wis": float(stats.get("wis", initial_attrs.get("wis", 10))),
	}
	return derived


static func to_combat_units(stats: Dictionary) -> Dictionary:
	## Convert design move/range world units into project pixel units.
	var design := _design()
	var common: Dictionary = design.get("common", {})
	var move_scale: float = float(common.get("move_unit_to_px", 40.0))
	var range_scale: float = float(common.get("range_unit_to_px", 40.0))
	var out := stats.duplicate(true)
	out["move_px"] = float(stats.get("move", 3.0)) * move_scale
	out["range_px"] = float(stats.get("range", 1.5)) * range_scale
	out["attack_interval"] = 1.0 / maxf(0.2, float(stats.get("aspd", 1.0)))
	return out


static func display_round(stats: Dictionary) -> Dictionary:
	## UI display: round core combat numbers; keep aspd/move/range/crit precise.
	var out := stats.duplicate(true)
	for key in ["hp", "mp", "atk", "matk", "def", "mdef"]:
		if out.has(key):
			out[key] = int(round(float(out[key])))
	return out
