extends RefCounted

## Lord skill tree rules: points, unlocks, refunds and the value shown for each rank.
## Data: data/design/lord_skills.json. Design: Design_Documents/GuildMaster_Lord_Skill_Design.md.
## A build is {"ranks": {skill_id: rank}, "spec": "balanced" | "attack" | "defense" | "",
## "troop": "guard" | "knight" | "priest" | ""}.

const DATA_PATH := "res://data/design/lord_skills.json"

static var _cache: Dictionary = {}


static func data() -> Dictionary:
	if _cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_cache = parsed
	return _cache


static func skills() -> Array:
	return data().get("skills", [])


static func specs() -> Array:
	return data().get("specs", [])


static func spec_skill() -> String:
	return str(data().get("spec_skill", ""))


static func skill(id: String) -> Dictionary:
	for s in skills():
		if str(s.id) == id:
			return s
	return {}


static func spec_row(id: String) -> Dictionary:
	for s in specs():
		if str(s.id) == id:
			return s
	return {}


static func troop_skill() -> String:
	return str(data().get("troop_skill", ""))


## Skills where one of three has to be picked: [{skill, key, rows}]. `key` is the field of a build.
static func choices() -> Array:
	return [
		{"skill": spec_skill(), "key": "spec", "rows": specs()},
		{"skill": troop_skill(), "key": "troop", "rows": data().get("troops", [])},
	]


## {} for a skill without a choice.
static func choice_of(id: String) -> Dictionary:
	for c in choices():
		if str(c.skill) == id:
			return c
	return {}


static func choice_row(id: String, pick: String) -> Dictionary:
	for row in choice_of(id).get("rows", []):
		if str(row.id) == pick:
			return row
	return {}


static func empty_build() -> Dictionary:
	return {"ranks": {}, "spec": "", "troop": ""}


static func rank(build: Dictionary, id: String) -> int:
	return int(build.get("ranks", {}).get(id, 0))


static func spent(build: Dictionary) -> int:
	var total := 0
	for s in skills():
		total += rank(build, str(s.id))
	return total


static func points_total(level: int) -> int:
	return maxi(level - 1, 0) * int(data().get("points_per_level", 1))


static func tree_cost() -> int:
	var total := 0
	for s in skills():
		total += int(s.max)
	return total


## First unmet condition: {} when open, else {"level": n} or {"any": [ids], "rank": n}.
static func lock_of(build: Dictionary, id: String, level: int) -> Dictionary:
	var s := skill(id)
	if level < int(s.get("level", 1)):
		return {"level": int(s.level)}
	for need in s.get("requires", []):
		var met := false
		for other in need.any:
			met = met or rank(build, str(other)) >= int(need.rank)
		if not met:
			return need
	return {}


static func can_add(build: Dictionary, id: String, level: int) -> bool:
	return not skill(id).is_empty() and lock_of(build, id, level).is_empty() \
		and rank(build, id) < int(skill(id).max) and spent(build) < points_total(level)


## Returns a changed copy, or the same build when the step is not allowed.
static func with_rank(build: Dictionary, id: String, delta: int, level: int, pick: String = "") -> Dictionary:
	var next := build.duplicate(true)
	var choice := choice_of(id)
	if delta > 0:
		if not can_add(build, id, level):
			return build
		if not choice.is_empty():
			if choice_row(id, pick).is_empty() or (rank(build, id) > 0 and str(build.get(choice.key, "")) != pick):
				return build
			next[choice.key] = pick
		next.ranks[id] = rank(build, id) + 1
		return next
	if rank(build, id) < 1:
		return build
	next.ranks[id] = rank(build, id) - 1
	if int(next.ranks[id]) == 0:
		next.ranks.erase(id)
		if not choice.is_empty():
			next[choice.key] = ""
	return next if is_valid(next, level) else build


static func is_valid(build: Dictionary, level: int) -> bool:
	if spent(build) > points_total(level):
		return false
	for id in build.get("ranks", {}):
		var s := skill(str(id))
		var r := rank(build, str(id))
		if s.is_empty() or r < 0 or r > int(s.max):
			return false
		if r > 0 and not lock_of(build, str(id), level).is_empty():
			return false
	for c in choices():
		if (rank(build, str(c.skill)) > 0) == choice_row(str(c.skill), str(build.get(c.key, ""))).is_empty():
			return false
	return true


## Saved data of any shape becomes a usable build. A broken one gives its points back.
static func cleaned(raw: Variant, level: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("ranks")) != TYPE_DICTIONARY:
		return empty_build()
	var build := empty_build()
	for id in raw.ranks:
		var r := int(raw.ranks[id])
		if r != 0:
			build.ranks[str(id)] = r
	for c in choices():
		build[c.key] = str(raw.get(c.key, ""))
	return build if is_valid(build, level) else empty_build()


## Value of one effect at a rank. Skills the lord starts with have a value at rank 0.
static func value_at(effect: Dictionary, r: int, max_rank: int) -> float:
	if r <= 0:
		return float(effect.get("zero", 0.0))
	if effect.has("at"):
		var found := 0.0
		for row in effect.at:
			if r >= int(row[0]):
				found = float(row[1])
		return found
	if r >= max_rank and effect.has("last"):
		return float(effect.last)
	return float(effect.first) + float(effect.step) * float(r - 1)


## Aura specialization shares: full value at the last rank, in equal steps.
static func spec_effects(spec: String) -> Array:
	var row := spec_row(spec)
	var steps := float(skill(spec_skill()).get("max", 10))
	return [
		{"label": "공격·마법공격", "sign": "+", "unit": "%", "first": float(row.get("atk", 0)) / steps, "step": float(row.get("atk", 0)) / steps},
		{"label": "받는 피해", "sign": "-", "unit": "%", "first": float(row.get("guard", 0)) / steps, "step": float(row.get("guard", 0)) / steps},
	]


## Body and arms of a picked royal soldier, as shares of the lord's.
static func troop_effects(pick: String) -> Array:
	var row := choice_row(troop_skill(), pick)
	var share: Dictionary = skill(troop_skill()).effects[0]
	var out: Array = []
	for part in [["군주 대비 HP", "hp"], ["군주 대비 치유력", "matk"] if str(row.get("job", "")) == "healer" else ["군주 대비 공격", "atk"]]:
		var times := float(row.get(part[1], 1.0))
		out.append({"label": part[0], "sign": "", "unit": "%", "first": float(share.first) * times, "step": float(share.step) * times})
	return out


static func battle_rule(key: String) -> float:
	return float(data().get("battle", {}).get(key, 0.0))


static func ai_rule(key: String) -> float:
	return float(data().get("ai", {}).get(key, 0.0))


## Value of a numbered effect of a skill in a build, as shown on the tree page.
static func effect(build: Dictionary, id: String, index: int = 0) -> float:
	var s := skill(id)
	return value_at(s.effects[index], rank(build, id), int(s.max))


## Seconds. 전장 장악 shortens the two commands, 소환 숙련 the royal summon.
static func cooldown(build: Dictionary, id: String) -> float:
	var full := float(skill(id).get("cooldown", 0.0))
	if id == "SK_LRD_001" or id == "SK_LRD_002":
		full *= 1.0 - effect(build, "SK_LRD_010") / 100.0
	elif id == troop_skill():
		full *= 1.0 - effect(build, "SK_LRD_020", 1) / 100.0
	return full


static func knows(build: Dictionary, id: String) -> bool:
	return rank(build, id) > 0 or bool(skill(id).get("basic", false))


## {atk, def, guard, weaken}: fractions of the always-on auras.
static func auras(build: Dictionary) -> Dictionary:
	var out := {
		"atk": effect(build, "SK_LRD_004"), "guard": effect(build, "SK_LRD_005"),
		"def": effect(build, "SK_LRD_007"), "weaken": effect(build, "SK_LRD_009"),
	}
	var r := rank(build, spec_skill())
	if r > 0:
		var rows := spec_effects(str(build.get("spec", "")))
		out.atk += value_at(rows[0], r, 10)
		out.guard += value_at(rows[1], r, 10)
	for key in out:
		out[key] = float(out[key]) / 100.0
	return out


## The opponent lord's tree: one point per level, spread evenly over its type's build.
static func opponent_build(castle_id: String, level: int) -> Dictionary:
	var type := str(data().get("castle_presets", {}).get(castle_id, "guardian"))
	var plan: Dictionary = data().get("presets", {}).get(type, {})
	var build := empty_build()
	while spent(build) < points_total(level):
		var best := ""
		## The type's own skills first, then the ones of Lv.70 and above.
		for stage in ["ranks", "late"]:
			var least := INF
			var wanted: Dictionary = plan.get(stage, {})
			for id in wanted:
				if rank(build, str(id)) >= int(wanted[id]) or not can_add(build, str(id), level):
					continue
				var filled := float(rank(build, str(id))) / float(wanted[id])
				if filled < least:
					least = filled
					best = str(id)
			if best != "":
				break
		if best == "":
			## The type's own skills are full or locked: put the rest wherever it is open.
			for s in skills():
				if can_add(build, str(s.id), level):
					best = str(s.id)
					break
		if best == "":
			break
		build = with_rank(build, best, 1, level, str(plan.get(choice_of(best).get("key", ""), "")))
	return build
