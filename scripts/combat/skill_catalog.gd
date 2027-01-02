extends RefCounted
class_name SkillCatalog

## Core guild skills from GuildMaster_Skill_Design.md.
## Physical hits use DEF. Magic hits use MDEF. Same mitigation: raw - resist * mit.

const LordSkillsScript = preload("res://scripts/core/lord_skills.gd")
const I18n = preload("res://scripts/core/i18n.gd")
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


static func kind_name(key: String) -> String:
	var skill := get_skill(key)
	match str(skill.get("kind", "")):
		"buff_party":
			return I18n.t("COMMON_BUFF")
		"dash":
			return I18n.t("SKILL_CHARGE")
		"guard", "shield":
			return I18n.t("SKILL_PROTECT")
		"taunt":
			return I18n.t("SKILL_TAUNT")
		"multi_hit", "execute", "bolt":
			return I18n.t("SKILL_STRIKE")
		"heal":
			return I18n.t("COMMON_HEAL")
		"aoe":
			return I18n.t("SKILL_AREA")
	return ""


static func _number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return str(snappedf(value, 0.01))


static func _percent(skill: Dictionary, field: String) -> String:
	return _number(float(skill.get(field, 0.0)) * 100.0) + "%"


static func _lord_percent(id: String, build: Dictionary, index: int = 0) -> String:
	return _number(LordSkillsScript.effect(build, id, index)) + "%"


## Descriptions use the same combat values as the skill execution.
## lord_build: the lord's skill tree, so lord skills show the rank in use.
static func description(key: String, lord_build: Dictionary = {}) -> String:
	var s := get_skill(key)
	if s.is_empty():
		return ""
	var duration := _number(float(s.get("duration", 0.0)))
	var amount := _percent(s, "coeff")
	match str(s.get("id", "")):
		"SK_LRD_001":
			return I18n.t("SKILL_FOR_S_ALL_ALLIES_GAIN_ATTACK") % I18n.a([duration, _lord_percent("SK_LRD_001", lord_build), _lord_percent("SK_LRD_001", lord_build)])
		"SK_LRD_002":
			return I18n.t("SKILL_LORD_GUARD") % I18n.a([duration, _lord_percent("SK_LRD_002", lord_build), _lord_percent("SK_LRD_002", lord_build, 1)])
		"SK_LRD_003":
			return I18n.t("SKILL_LORD_CHARGE") % _lord_percent("SK_LRD_003", lord_build)
		"SK_TNK_001":
			return I18n.t("SKILL_FOR_S_DAMAGE_YOU_TAKE_IS") % I18n.a([duration, _percent(s, "dr")])
		"SK_TNK_002":
			return I18n.t("SKILL_DEAL_OF_ATTACK_TO_NEARBY_ENEMIES") % I18n.a([amount, duration])
		"SK_TNK_003":
			return I18n.t("SKILL_FOR_S_GAIN_DEFENSE_AND_A") % I18n.a([duration, _percent(s, "def_bonus"), _percent(s, "shield_frac")])
		"SK_DPS_001":
			return I18n.t("SKILL_DEAL_OF_ATTACK_TO_ONE_ENEMY") % I18n.a([amount, int(s.get("hits", 1))])
		"SK_DPS_002":
			return I18n.t("SKILL_CHARGE_ONE_ENEMY_DEALING_OF_ATTACK") % I18n.a([amount, _number(float(s.get("crit_bonus", 0.0)) * 100.0) + "%p"])
		"SK_DPS_003":
			return I18n.t("SKILL_DEAL_OF_ATTACK_TO_ONE_ENEMY_2") % I18n.a([amount, _percent(s, "execute_hp"), _percent(s, "execute_coeff")])
		"SK_HLR_001":
			return I18n.t("SKILL_HEAL_THE_ALLY_WITH_THE_LOWEST") % I18n.a(amount)
		"SK_HLR_002":
			return I18n.t("SKILL_HEAL_ALL_ALLIES_FOR_OF_MAGIC") % I18n.a(amount)
		"SK_HLR_003":
			return I18n.t("SKILL_SHIELD_THE_ALLY_WITH_THE_LOWEST") % I18n.a([amount, duration])
		"SK_MAG_001":
			return I18n.t("SKILL_DEAL_OF_MAGIC_ATTACK_TO_ONE") % I18n.a(amount)
		"SK_MAG_002":
			return I18n.t("SKILL_DEAL_OF_MAGIC_ATTACK_TO_THE") % I18n.a(amount)
		"SK_MAG_003":
			return I18n.t("SKILL_DEAL_OF_MAGIC_ATTACK_TO_ONE_2") % I18n.a([amount, duration, _number((1.0 - float(s.get("slow_mult", 1.0))) * 100.0) + "%"])
	return str(s.get("description", ""))


static func mitigate(raw: float, resist: float, mit: float = 0.5) -> float:
	return maxf(1.0, raw - resist * mit)


static func restored_mp(current: float, maximum: float, share: float = -1.0) -> float:
	if maximum <= 0.0:
		return 0.0
	var gained := maximum * (share if share >= 0.0 else mp_restore_frac())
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


## Combat casts, one small sheet each. Built by tools/build_skill_cast_sheets.py.
const CAST_SHEET_PATH := "res://data/skills/cast_sheets.json"
const CAST_CACHE_MAX := 48
static var _sheet_doc: Dictionary = {}
static var _cast_cache: Dictionary = {} ## frame folder -> cast, oldest use first


## {frames, size, offset, shrink, cell}: cell is the frame size on a sheet, or zero. Size and offset are in source-frame pixels, and one
## sheet pixel covers `shrink` of them. Kept in memory so a cast never waits on loading.
static func combat_cast(key: String, sprite_dir: String = "") -> Dictionary:
	var row := cast_meta(key, sprite_dir)
	if row.is_empty():
		return {}
	var folder := str(row.get("dir", ""))
	if _cast_cache.has(folder):
		var hit: Dictionary = _cast_cache[folder]
		_cast_cache.erase(folder)
		_cast_cache[folder] = hit
		return hit
	var cast := _sheet_cast(folder)
	if cast.is_empty():
		var frames := cast_frames(key, sprite_dir, false, int(row.get("combat_from", 0)))
		if frames == null:
			return {}
		var tex := frames.get_frame_texture("play", 0)
		cast = {"frames": frames, "size": tex.get_size(), "offset": Vector2.ZERO, "shrink": 1.0, "cell": Vector2.ZERO}
	if _cast_cache.size() >= CAST_CACHE_MAX:
		_cast_cache.erase(_cast_cache.keys()[0])
	_cast_cache[folder] = cast
	return cast


static func _sheet_cast(folder: String) -> Dictionary:
	if _sheet_doc.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAST_SHEET_PATH))
		_sheet_doc = parsed.get("sheets", {}) if typeof(parsed) == TYPE_DICTIONARY else {}
	var info: Dictionary = _sheet_doc.get(folder, {})
	if info.is_empty() or not ResourceLoader.exists(str(info.sheet)):
		return {}
	var sheet := load(str(info.sheet)) as Texture2D
	if sheet == null or int(info.count) < 2:
		return {}
	var pad := float(info.pad)
	var cell := Vector2(info.cell[0], info.cell[1])
	var sf := SpriteFrames.new()
	sf.add_animation("play")
	sf.set_animation_speed("play", float(_frames().get("fps", 12)))
	sf.set_animation_loop("play", false)
	for i in range(int(info.count)):
		var part := AtlasTexture.new()
		part.atlas = sheet
		part.region = Rect2(Vector2(i % int(info.cols), i / int(info.cols)) * (cell + Vector2(pad, pad) * 2.0) + Vector2(pad, pad), cell)
		sf.add_frame("play", part)
	return {
		"frames": sf, "size": Vector2(info.size[0], info.size[1]),
		"offset": Vector2(info.offset[0], info.offset[1]), "shrink": float(info.shrink), "cell": cell,
	}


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
