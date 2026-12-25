extends RefCounted
class_name SkillCatalog

## Core guild skills from GuildMaster_Skill_Design.md.
## Physical hits use DEF. Magic hits use MDEF. Same mitigation: raw - resist * mit.

const DATA_PATH := "res://data/skills/core_skills.json"
const FRAME_PATH := "res://data/skills/skill_frames.json"

static var _cache: Dictionary = {}
static var _by_name: Dictionary = {}
static var _frame_doc: Dictionary = {}


static func _data() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(DATA_PATH):
		return {}
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_cache = parsed
	_by_name.clear()
	var skills: Dictionary = _cache.get("skills", {})
	for sid in skills.keys():
		var row: Dictionary = skills[sid]
		var name := str(row.get("name", ""))
		if name != "":
			_by_name[name] = str(sid)
	return _cache


static func mp_restore_frac() -> float:
	return float(_data().get("mp_restore_frac", 0.15))


static func boss_cc_mult() -> float:
	return float(_data().get("boss_cc_duration_mult", 0.3))


static func crit_mult() -> float:
	return float(_data().get("crit_mult", 1.5))


static func job_kit(job: String) -> Array:
	var jobs: Dictionary = _data().get("jobs", {})
	var kit: Variant = jobs.get(job, [])
	if typeof(kit) != TYPE_ARRAY:
		return []
	var out: Array = []
	for sid in kit:
		out.append(str(sid))
	return out


static func all_ids() -> Array:
	var skills: Dictionary = _data().get("skills", {})
	var out: Array = []
	for sid in skills.keys():
		out.append(str(sid))
	out.sort()
	return out


static func resolve_id(key: String) -> String:
	if key == "":
		return ""
	var skills: Dictionary = _data().get("skills", {})
	if skills.has(key):
		return key
	return str(_by_name.get(key, ""))


static func get_skill(key: String) -> Dictionary:
	var sid := resolve_id(key)
	if sid == "":
		return {}
	var row: Variant = _data().get("skills", {}).get(sid, {})
	if typeof(row) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = row.duplicate(true)
	out["id"] = sid
	return out


static func display_name(key: String) -> String:
	var row := get_skill(key)
	if row.is_empty():
		return ""
	return str(row.get("name", key))


static func mitigate(raw: float, resist: float, mit: float = 0.5) -> float:
	return maxf(1.0, raw - resist * mit)


static func restored_mp(current: float, maximum: float) -> float:
	if maximum <= 0.0:
		return 0.0
	var gained := maximum * mp_restore_frac()
	return minf(maximum, maxf(0.0, current) + gained)


static func strike_amounts(
	skill: Dictionary,
	atk: float,
	matk: float,
	target_def: float,
	target_mdef: float,
	hp_ratio: float,
	mit: float = 0.5
) -> Array:
	## One entry per hit. Physical portion uses DEF, magic portion uses MDEF.
	var coeff := float(skill.get("coeff", 0.0))
	if str(skill.get("kind", "")) == "execute" and hp_ratio < float(skill.get("execute_hp", 0.4)):
		coeff = float(skill.get("execute_coeff", coeff))
	var hits := maxi(1, int(skill.get("hits", 1)))
	var atk_coeff := float(skill.get("atk_coeff", -1.0))
	var matk_coeff := float(skill.get("matk_coeff", -1.0))
	var split := atk_coeff >= 0.0 or matk_coeff >= 0.0
	var magic_stat := str(skill.get("stat", "atk")) == "matk"
	var out: Array = []
	for _i in hits:
		var raw_phys := 0.0
		var raw_magic := 0.0
		if split:
			if atk_coeff > 0.0:
				raw_phys = atk * atk_coeff
			if matk_coeff > 0.0:
				raw_magic = matk * matk_coeff
		elif magic_stat:
			raw_magic = matk * coeff
		else:
			raw_phys = atk * coeff
		var dealt := 0.0
		if raw_phys > 0.0:
			dealt += mitigate(raw_phys, target_def, mit)
		if raw_magic > 0.0:
			dealt += mitigate(raw_magic, target_mdef, mit)
		out.append(dealt)
	return out


static func _frames() -> Dictionary:
	if not _frame_doc.is_empty():
		return _frame_doc
	if not FileAccess.file_exists(FRAME_PATH):
		return {}
	var f := FileAccess.open(FRAME_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_frame_doc = parsed
	return _frame_doc


static func _cast_row(sid: String, sprite_dir: String) -> Dictionary:
	## Bench members keep their own cast. Everyone else uses the shared job cast.
	## Shared job casts draw the human lead, so a look-kit sheet with no dedicated
	## cast stays on its combat attack frames instead of swapping to that human.
	if sprite_dir != "":
		var who := sprite_dir.trim_suffix("/").get_file()
		var mem: Variant = _frames().get("members", {}).get(who, {})
		if typeof(mem) == TYPE_DICTIONARY:
			var owned: Variant = mem.get(sid, {})
			if typeof(owned) == TYPE_DICTIONARY and not (owned as Dictionary).is_empty():
				return owned
		if sprite_dir.contains("/look_kits/"):
			return {}
	var shared: Variant = _frames().get("skills", {}).get(sid, {})
	if typeof(shared) != TYPE_DICTIONARY:
		return {}
	return shared


static func cast_meta(key: String, sprite_dir: String = "") -> Dictionary:
	## Manifest row for a cast. Empty when missing.
	## anchor: foot point as a fraction of the frame. scale: cast px → combat sheet px.
	## combat_from: first frame the hunt plays (skips an intro that resizes the body).
	var sid := resolve_id(key)
	if sid == "":
		return {}
	return _cast_row(sid, sprite_dir)


static func cast_frames(key: String, sprite_dir: String = "", loop: bool = true, from_frame: int = 0) -> SpriteFrames:
	## Transparent cast sequence for the member-info preview / hunt cast. Empty when missing.
	var row := cast_meta(key, sprite_dir)
	if row.is_empty():
		return null
	var names: Array = row.get("frames", [])
	if names.is_empty():
		return null
	var folder := str(row.get("dir", ""))
	var sf := SpriteFrames.new()
	sf.add_animation("play")
	sf.set_animation_speed("play", float(_frames().get("fps", 12)))
	sf.set_animation_loop("play", loop)
	for i in range(clampi(from_frame, 0, maxi(0, names.size() - 2)), names.size()):
		var path := "%s/%s" % [folder, str(names[i])]
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex != null:
			sf.add_frame("play", tex)
	if sf.get_frame_count("play") < 2:
		return null
	return sf
