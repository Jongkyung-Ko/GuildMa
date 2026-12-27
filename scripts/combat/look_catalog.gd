class_name LookCatalog
extends RefCounted

## Shared appearance kits. Portraits stay unique; combat sheets resolve through look_id.
## A kit paints only when its sheet exists. Missing sheets fall back to the job pack.
## Shared elf/orc kits leave owner_ids empty. Human bench kits name their owners
## so occupying humans keep the job sheet.

const DATA_PATH := "res://data/combat/look_kits.json"

static var _doc: Dictionary = {}


static func _data() -> Dictionary:
	if not _doc.is_empty():
		return _doc
	if not FileAccess.file_exists(DATA_PATH):
		return {}
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_doc = parsed
	return _doc


static func kits() -> Dictionary:
	var raw: Variant = _data().get("kits", {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


static func kit(look_id: String) -> Dictionary:
	var row: Variant = kits().get(look_id, {})
	return row if typeof(row) == TYPE_DICTIONARY else {}


static func race_of(member: Dictionary) -> String:
	var portrait := str(member.get("portrait", ""))
	var guilds: Variant = _data().get("race_guilds", {})
	if typeof(guilds) == TYPE_DICTIONARY:
		for guild in (guilds as Dictionary).keys():
			if portrait.contains("/occupying/%s/" % str(guild)) or portrait.contains("%s_" % str(guild)):
				return str((guilds as Dictionary)[guild])
	var mid := str(member.get("id", ""))
	if mid.begins_with("adv_elf_") or mid.contains("_elf_"):
		return "elf"
	if mid.begins_with("adv_orc_") or mid.contains("_orc_"):
		return "orc"
	var declared := str(member.get("race", ""))
	if declared in ["human", "elf", "orc"]:
		return declared
	return "human"


static func resolve_look_id(member: Dictionary) -> String:
	var mid := str(member.get("id", ""))
	var by_id: Variant = _data().get("member_ids", {})
	if mid != "" and typeof(by_id) == TYPE_DICTIONARY and (by_id as Dictionary).has(mid):
		return str((by_id as Dictionary)[mid])
	var portrait := str(member.get("portrait", ""))
	if portrait != "":
		var stem := portrait.get_file().get_basename()
		var by_portrait: Variant = _data().get("portraits", {})
		if typeof(by_portrait) == TYPE_DICTIONARY and (by_portrait as Dictionary).has(stem):
			return str((by_portrait as Dictionary)[stem])
	var race := race_of(member)
	var job := str(member.get("job", "dps"))
	if job == "":
		job = "dps"
	var fallback: Variant = _data().get("job_fallback", {})
	if typeof(fallback) == TYPE_DICTIONARY:
		var race_row: Variant = (fallback as Dictionary).get(race, {})
		if typeof(race_row) == TYPE_DICTIONARY and (race_row as Dictionary).has(job):
			return str((race_row as Dictionary)[job])
	return ""


static func apply(member: Dictionary) -> void:
	## Stamp look_id. Do not overwrite an existing sprite_dir.
	if member.is_empty():
		return
	var look_id := resolve_look_id(member)
	if look_id != "":
		member["look_id"] = look_id
	var row := kit(look_id)
	var sub := str(row.get("sub_job", ""))
	if sub == "archer" and str(member.get("sub_job", "")) == "":
		member["sub_job"] = sub


static func sheet_ready(sprite_dir: String) -> bool:
	if sprite_dir == "":
		return false
	var probe := sprite_dir.trim_suffix("/") + "/combat_00.png"
	return ResourceLoader.exists(probe) or FileAccess.file_exists(probe)


static func draw_dir(member: Dictionary) -> String:
	## Sheet directory to draw. Empty means the shared job pack.
	var own := str(member.get("sprite_dir", ""))
	if sheet_ready(own):
		return own
	var look_id := str(member.get("look_id", ""))
	if look_id == "" or kit(look_id).is_empty():
		look_id = resolve_look_id(member)
	var row := kit(look_id)
	if row.is_empty() or not bool(row.get("bind_draw", false)):
		return ""
	# Human bench kits name their owners so occupying humans keep the job sheet.
	# Shared elf/orc kits leave owner_ids empty and paint every matched portrait.
	var owners: Variant = row.get("owner_ids", [])
	var mid := str(member.get("id", ""))
	if typeof(owners) == TYPE_ARRAY and not (owners as Array).is_empty() and not (owners as Array).has(mid):
		return ""
	var dir := str(row.get("combat_dir", ""))
	if sheet_ready(dir):
		return dir
	return ""
