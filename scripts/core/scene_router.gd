extends Node

const I18n = preload("res://scripts/core/i18n.gd")
const TITLE := "res://scenes/title/title.tscn"
const TOWN := "res://scenes/town/town.tscn"
const WORLD_MAP := "res://scenes/world_map/world_map.tscn"
const SIEGE := "res://scenes/siege/siege.tscn"
const GUILDWAR := "res://scenes/guildwar/guildwar.tscn"
const SETTINGS := "res://scenes/title/settings.tscn"
const CREDITS := "res://scenes/title/credits.tscn"
const FACILITY := "res://scenes/facilities/facility.tscn"
const GUILD_HALL := "res://scenes/facilities/guild_hall.tscn"
const COMBAT := "res://scenes/combat/combat.tscn"
const DUNGEON_HUB := "res://scenes/dungeon/dungeon_hub.tscn"
const CASTLE_SIEGE := "res://scenes/world_map/castle_siege.tscn"
const CASTLE_TOWN := "res://scenes/world_map/castle_town.tscn"

var current_facility: String = ""


func _clear_combat_metas() -> void:
	get_tree().root.set_meta("hunt_id", "")
	get_tree().root.set_meta("dungeon_id", "")
	get_tree().root.set_meta("dungeon_floor", 0)
	get_tree().root.set_meta("special_encounter_id", "")
	get_tree().root.set_meta("mission_quest_id", "")
	get_tree().root.set_meta("mission_village_id", "")
	get_tree().root.set_meta("siege_castle_id", "")
	get_tree().root.set_meta("siege_boss_id", "")


func go_title() -> void:
	current_facility = ""
	if GameState and GameState.active_hunt_id != "":
		GameState.leave_hunt_session()
	if AudioManager:
		AudioManager.on_enter_title()
	get_tree().change_scene_to_file(TITLE)


func go_town() -> void:
	## A loaded save may not have opened the village visited before loading.
	if GameState != null and not GameState.is_village_open(GameState.current_village_town_id()):
		get_tree().root.set_meta("village_town_id", "elderwood")
	current_facility = ""
	get_tree().root.set_meta("hub_kind", "town")
	# If a hunt session is still marked active (edge paths), clear re-entry spawn.
	if GameState and GameState.active_hunt_id != "":
		GameState.leave_hunt_session()
	if AudioManager:
		AudioManager.on_enter_town()
	get_tree().change_scene_to_file(TOWN)


func hub_kind() -> String:
	return str(get_tree().root.get_meta("hub_kind", "town"))


## The castle the player came from. Empty when that was a town, or the castle is closed now.
func hub_castle_id() -> String:
	if hub_kind() != "castle":
		return ""
	var cid := str(get_tree().root.get_meta("castle_town_id", ""))
	return cid if cid != "" and GameState != null and GameState.can_enter_castle(cid) else ""


func hub_label() -> String:
	return "COMMON_TOWN" if hub_castle_id() == "" else "COMMON_CASTLE"


func go_hub() -> void:
	## Facilities and the world map return to the last castle or town map.
	var cid := hub_castle_id()
	if cid != "":
		go_castle_town(cid)
		return
	go_town()


func go_village_town(village_id: String) -> void:
	if village_id == "":
		village_id = "elderwood"
	var locked := GameState.village_lock_reason(village_id) if GameState != null else ""
	if locked != "":
		GameState.emit_message(locked, true)
		return
	get_tree().root.set_meta("village_town_id", village_id)
	go_town()


## hub_kind stays as it is, so the map can lead back to the castle the player left.
func go_world_map() -> void:
	current_facility = ""
	if GameState and GameState.active_hunt_id != "":
		GameState.leave_hunt_session()
	if GameState:
		var vid := str(get_tree().root.get_meta("village_town_id", "elderwood"))
		get_tree().root.set_meta("world_map_view_id", GameState.world_id_for_village(vid))
	if AudioManager:
		AudioManager.on_enter_world_map()
	get_tree().change_scene_to_file(WORLD_MAP)


## Siege GUI layout screen (no combat logic yet).
## Opens the castle belonging to the player's current village region.
func go_siege(castle_id: String = "", village_id: String = "") -> void:
	current_facility = ""
	if village_id == "":
		village_id = str(get_tree().root.get_meta("village_town_id", "elderwood"))
	if castle_id == "":
		castle_id = _castle_id_for_village(village_id)
	if castle_id != "" and GameState != null and GameState.player_owns_castle(castle_id):
		go_castle_town(castle_id)
		return
	get_tree().root.set_meta("siege_castle_id", castle_id)
	get_tree().root.set_meta("siege_village_id", village_id)
	if AudioManager:
		AudioManager.on_enter_siege()
	get_tree().change_scene_to_file(SIEGE)


## Guild war for one village. Winning it opens the village.
func go_guildwar(village_id: String) -> void:
	current_facility = ""
	get_tree().root.set_meta("guildwar_village_id", village_id)
	get_tree().change_scene_to_file(GUILDWAR)


func _castle_id_for_village(village_id: String) -> String:
	if GameState == null:
		return ""
	var village: Dictionary = GameState.find_world_marker(village_id)
	var region := str(village.get("region", ""))
	var world_id := str(village.get("world_id", "human"))
	if region == "":
		return ""
	var data: Dictionary = GameState.world_map_for(world_id)
	for m in data.get("markers", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("kind", "")) == "castle" and str(m.get("region", "")) == region:
			return str(m.get("id", ""))
	return ""


func go_credits() -> void:
	if AudioManager:
		AudioManager.on_enter_credits()
	get_tree().change_scene_to_file(CREDITS)


## Opens the settings window over the current screen, which stays as it is behind it.
func go_settings(from_title: bool = true, return_to: String = "") -> void:
	# Keep whatever BGM is already playing.
	# return_to: "" | "guild" | "facility" | "castle" | "siege" | "world_map" — the screen to reload when debug mode was switched.
	var root := get_tree().root
	if root.has_node("SettingsWindow"):
		return
	root.set_meta("settings_from_title", from_title)
	root.set_meta("settings_return", return_to)
	var window := (load(SETTINGS) as PackedScene).instantiate() as Control
	window.name = "SettingsWindow"
	window.set_meta("settings_as_overlay", true)
	window.z_index = 200
	root.add_child(window)


func go_facility(facility_id: String) -> void:
	current_facility = facility_id
	get_tree().root.set_meta("facility_id", facility_id)
	if AudioManager:
		AudioManager.on_enter_facility()
	# Guild HQ uses dedicated Guild Hall scene; other facilities keep shared shell.
	if facility_id == "guild":
		get_tree().change_scene_to_file(GUILD_HALL)
	else:
		get_tree().change_scene_to_file(FACILITY)


## Legacy / test combat (no maze). Hunting maze uses go_hunt().
func go_combat(_hunt_id: String = "phase_2_1_test") -> void:
	current_facility = ""
	_clear_combat_metas()
	get_tree().root.set_meta("combat_hunt_id", _hunt_id)
	if AudioManager:
		AudioManager.on_enter_combat(true)
	get_tree().change_scene_to_file(COMBAT)


## Linear 7-tile quest mission (separate from hunt maze / dungeon floors).
func go_mission(quest_id: String) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var gate: Dictionary = GameState.start_mission_combat(quest_id)
	if not bool(gate.get("ok", false)):
		return gate
	current_facility = ""
	var vid := GameState.current_village_town_id()
	_clear_combat_metas()
	get_tree().root.set_meta("mission_quest_id", quest_id)
	get_tree().root.set_meta("mission_village_id", vid)
	get_tree().root.set_meta("combat_hunt_id", "mission_%s_%s" % [vid, quest_id])
	if AudioManager:
		AudioManager.on_enter_combat(true)
	get_tree().change_scene_to_file(COMBAT)
	return gate


## Hunting-ground maze expedition (node graph). Separate from dungeon floors.
func go_hunt(hunt_id: String = "beginner_forest", force_new: bool = false) -> void:
	if GameState != null and GameState.is_party_training(GameState.expedition_party_id):
		GameState.emit_message(tr("COMMON_THE_LORDS_PARTY_IS_TRAINING"), true)
		return
	current_facility = ""
	_clear_combat_metas()
	get_tree().root.set_meta("hunt_id", hunt_id)
	get_tree().root.set_meta("hunt_force_new", force_new)
	# Town→hunt / re-entry: always spawn at entrance (internal travel never uses go_hunt).
	get_tree().root.set_meta("hunt_spawn_at_start", true)
	get_tree().root.set_meta("combat_hunt_id", hunt_id)
	# BGM starts in combat _ready, after the entrance room exists, so a fight
	# does not briefly play the exploration track.
	get_tree().change_scene_to_file(COMBAT)


## Village/gate entry: go straight into combat at the current floor (hunt-like UX).
## Vertical ↑/↓ travel happens inside combat; hub is optional debug/legacy only.
func go_dungeon(dungeon_id: String = "shadow_crypt") -> void:
	if GameState != null and GameState.is_party_training(GameState.expedition_party_id):
		GameState.emit_message(tr("COMMON_THE_LORDS_PARTY_IS_TRAINING"), true)
		return
	current_facility = ""
	GameState.ensure_dungeon_progress(dungeon_id)
	var floor := GameState.dungeon_current_floor(dungeon_id)
	go_dungeon_combat(dungeon_id, floor)


## Legacy lobby UI (floor list). Prefer go_dungeon / go_dungeon_combat for play.
func go_dungeon_hub(dungeon_id: String = "shadow_crypt") -> void:
	current_facility = ""
	GameState.ensure_dungeon_progress(dungeon_id)
	get_tree().root.set_meta("dungeon_id", dungeon_id)
	if AudioManager:
		AudioManager.on_enter_facility()
	get_tree().change_scene_to_file(DUNGEON_HUB)


func go_dungeon_combat(dungeon_id: String, floor: int) -> void:
	current_facility = ""
	GameState.ensure_dungeon_progress(dungeon_id)
	if floor > 0:
		GameState.dungeon_set_floor(dungeon_id, floor)
	_clear_combat_metas()
	get_tree().root.set_meta("dungeon_id", dungeon_id)
	get_tree().root.set_meta("dungeon_floor", floor)
	get_tree().root.set_meta("combat_hunt_id", "dungeon_%s_f%d" % [dungeon_id, floor])
	if AudioManager:
		AudioManager.on_enter_combat(true)
	get_tree().change_scene_to_file(COMBAT)


## Named special boss encounter (Vorak / Morgana). Not a hunt maze room and not a dungeon floor.
func go_special_encounter(encounter_id: String) -> void:
	current_facility = ""
	_clear_combat_metas()
	get_tree().root.set_meta("special_encounter_id", encounter_id)
	get_tree().root.set_meta("combat_hunt_id", "special_%s" % encounter_id)
	if AudioManager:
		AudioManager.on_enter_combat(true)
	get_tree().change_scene_to_file(COMBAT)


## Occupied castle → castle map. Unowned castle → siege hub.
func go_castle(castle_id: String = "eldria") -> void:
	current_facility = ""
	if GameState and GameState.active_hunt_id != "":
		GameState.leave_hunt_session()
	if castle_id == "":
		castle_id = "eldria"
	if GameState != null and GameState.player_owns_castle(castle_id):
		go_castle_town(castle_id)
		return
	get_tree().root.set_meta("castle_id", castle_id)
	## This castle has no town map to return to, and an earlier one is not the last place.
	get_tree().root.set_meta("castle_town_id", "")
	get_tree().root.set_meta("hub_kind", "castle")
	_clear_combat_metas()
	if AudioManager:
		AudioManager.on_enter_castle()
	get_tree().change_scene_to_file(CASTLE_SIEGE)


## Occupied castle town map: statue guild menu, hospital, blacksmith, shop, accounting.
func go_castle_town(castle_id: String = "eldria") -> void:
	current_facility = ""
	if GameState and GameState.active_hunt_id != "":
		GameState.leave_hunt_session()
	if castle_id == "":
		castle_id = "eldria"
	get_tree().root.set_meta("castle_id", castle_id)
	get_tree().root.set_meta("castle_town_id", castle_id)
	get_tree().root.set_meta("hub_kind", "castle")
	_clear_combat_metas()
	if AudioManager:
		AudioManager.on_enter_castle()
	get_tree().change_scene_to_file(CASTLE_TOWN)


## Siege boss fight for a castle's next (or specified) defender.
func go_siege_combat(castle_id: String, boss_id: String = "") -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var gate: Dictionary = GameState.can_start_siege_combat(castle_id, boss_id)
	if not bool(gate.get("ok", false)):
		return gate
	current_facility = ""
	var bid := str(gate.get("boss_id", boss_id))
	_clear_combat_metas()
	get_tree().root.set_meta("siege_castle_id", castle_id)
	get_tree().root.set_meta("siege_boss_id", bid)
	get_tree().root.set_meta("castle_id", castle_id)
	get_tree().root.set_meta("combat_hunt_id", "siege_%s_%s" % [castle_id, bid])
	if AudioManager:
		AudioManager.on_enter_combat(true)
	get_tree().change_scene_to_file(COMBAT)
	return gate


## World-map village → that village's hunt (default expedition).
func go_village_expedition(village_id: String, force_new: bool = true) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var link: Dictionary = GameState.get_village_boss_link(village_id)
	if str(link.get("spawn", "hunt")) == "dungeon":
		return go_village_dungeon(village_id)
	if str(link.get("spawn", "hunt")) == "special":
		return _go_village_special(village_id)
	return go_village_hunt(village_id, force_new)


func _village_local_entry_gate(village_id: String) -> Dictionary:
	## Hunt/dungeon for a village may only start while visiting that village.
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var locked := GameState.village_lock_reason(village_id)
	if locked != "":
		return {"ok": false, "reason": locked}
	if GameState.is_debug_mode():
		return {"ok": true}
	var here := GameState.current_village_town_id()
	if village_id == here:
		return {"ok": true}
	var summary: Dictionary = GameState.village_content_summary(village_id)
	var name_ko := str(summary.get("village_name_ko", village_id))
	return {
		"ok": false,
		"reason": tr("GAME_ENTER_FIRST_ITS_HUNTING_GROUND_AND") % I18n.a(name_ko),
	}


func go_village_hunt(village_id: String, force_new: bool = true) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var local: Dictionary = _village_local_entry_gate(village_id)
	if not bool(local.get("ok", false)):
		return local
	var plan: Dictionary = GameState.plan_village_entry(village_id, "hunt")
	if not bool(plan.get("ok", false)):
		return plan
	get_tree().root.set_meta("village_id", village_id)
	get_tree().root.set_meta("village_boss_id", str(plan.get("boss_id", "")))
	go_hunt(str(plan.get("hunt_id", "")), force_new)
	plan["spawn"] = "hunt"
	return plan


## World-map lair: enter the volcano dungeon without visiting a village town.
func go_lair_dungeon(lair_id: String) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var gate: Dictionary = GameState.can_enter_lair(lair_id)
	if not bool(gate.get("ok", false)):
		return gate
	var dungeon_id := str(gate.get("dungeon_id", ""))
	get_tree().root.set_meta("lair_id", lair_id)
	get_tree().root.set_meta("dungeon_return", "world_map")
	get_tree().root.set_meta("village_boss_id", str(gate.get("boss_id", "")))
	go_dungeon(dungeon_id)
	gate["spawn"] = "lair"
	return gate


func go_village_dungeon(village_id: String) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("GAME_NO_GAMESTATE")}
	var local: Dictionary = _village_local_entry_gate(village_id)
	if not bool(local.get("ok", false)):
		return local
	var plan: Dictionary = GameState.plan_village_entry(village_id, "dungeon")
	if not bool(plan.get("ok", false)):
		return plan
	get_tree().root.set_meta("village_id", village_id)
	get_tree().root.set_meta("village_boss_id", str(plan.get("boss_id", "")))
	get_tree().root.set_meta("dungeon_return", "")
	get_tree().root.set_meta("lair_id", "")
	go_dungeon(str(plan.get("dungeon_id", "")))
	plan["spawn"] = "dungeon"
	return plan


func _go_village_special(village_id: String) -> Dictionary:
	var link: Dictionary = GameState.get_village_boss_link(village_id)
	if link.is_empty():
		return {"ok": false, "reason": tr("COMMON_NO_LINKED_TOWN_DATA")}
	var locked := GameState.village_lock_reason(village_id)
	if locked != "":
		return {"ok": false, "reason": locked}
	if not GameState.is_debug_mode() and not bool(link.get("open", false)):
		return {"ok": false, "reason": tr("COMMON_THIS_PLACE_ISNT_OPEN_YET")}
	var eid := str(link.get("encounter_id", ""))
	if eid == "":
		return {"ok": false, "reason": tr("GAME_NO_ENCOUNTER_ID")}
	var gate: Dictionary = GameState.can_start_special_encounter(eid)
	if not bool(gate.get("ok", false)):
		return {"ok": false, "reason": str(gate.get("reason", tr("GAME_SPECIAL_ENCOUNTER_UNAVAILABLE")))}
	get_tree().root.set_meta("village_id", village_id)
	get_tree().root.set_meta("village_boss_id", str(link.get("boss_id", "")))
	go_special_encounter(eid)
	return {"ok": true, "spawn": "special", "encounter_id": eid, "boss_id": str(link.get("boss_id", ""))}
