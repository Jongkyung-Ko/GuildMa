extends SceneTree

## Headless validation for linear 7-tile quest missions.
## Run: godot4 --headless --path . -s res://scripts/core/validate_mission.gd

const ART := "/opt/cursor/artifacts/mission_validation"
const DOCS := "docs/reviews/mission_validation"
const Q_WOLF := "q_wolf"
const Q_HERB := "q_herb"

var _ok := true
var _lines: PackedStringArray = PackedStringArray()
var gs: Node
var sr: Node


func _init() -> void:
	call_deferred("_run")


func _log(msg: String) -> void:
	print(msg)
	_lines.append(msg)


func _pass(msg: String) -> void:
	_log("PASS: " + msg)


func _fail(msg: String) -> void:
	_ok = false
	_log("FAIL: " + msg)


func _flush() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + DOCS))
	var body := "\n".join(_lines) + "\n"
	var f := FileAccess.open(ART + "/validation_run.log", FileAccess.WRITE)
	if f:
		f.store_string(body)
	var f2 := FileAccess.open("res://" + DOCS + "/validation_run.log", FileAccess.WRITE)
	if f2:
		f2.store_string(body)


func _finish() -> void:
	_flush()
	_log("RESULT: " + ("PASS" if _ok else "FAIL"))
	quit(0 if _ok else 1)


func _run() -> void:
	_log("=== Mission linear quest validation ===")
	_log("Godot: " + str(Engine.get_version_info().get("string", "?")))
	_log("Time UTC: " + Time.get_datetime_string_from_system(true))

	gs = root.get_node_or_null("/root/GameState")
	sr = root.get_node_or_null("/root/SceneRouter")
	if gs == null:
		_fail("GameState autoload missing")
		_finish()
		return
	if sr == null:
		_fail("SceneRouter autoload missing")
		_finish()
		return
	_pass("Autoloads present")

	gs.new_game()

	# Catalog + backgrounds
	if int(gs.quest_file.get("version", 0)) < 2:
		_fail("quests.json version should be >= 2")
	else:
		_pass("quests.json v2")
	if int(gs.quest_file.get("tile_count", 0)) != 7:
		_fail("tile_count should be 7")
	else:
		_pass("tile_count=7")
	if gs.quest_catalog.size() < 4:
		_fail("expected 4 quests in catalog")
	else:
		_pass("4 quests in catalog")

	for qid in [Q_WOLF, Q_HERB, "q_escort", "q_ruins"]:
		var def: Dictionary = gs.get_quest_def(qid)
		if def.is_empty():
			_fail("missing quest " + qid)
			continue
		var bg := str(def.get("background", ""))
		if bg == "" or not ResourceLoader.exists(bg):
			_fail("background missing for %s (%s)" % [qid, bg])
		else:
			_pass("background ok: " + qid)

	# Accept builds mission_run
	if not gs.accept_quest(Q_WOLF):
		_fail("accept q_wolf")
		_finish()
		return
	_pass("accepted q_wolf")
	var run: Dictionary = gs.get_mission_run(Q_WOLF)
	if run.is_empty():
		_fail("mission_run missing after accept")
		_finish()
		return
	if int(run.get("tile_count", 0)) != 7:
		_fail("run tile_count != 7")
	else:
		_pass("run has 7 tiles")
	if str(run.get("mission_type", "")) != "combat_score":
		_fail("q_wolf should be combat_score")
	else:
		_pass("q_wolf combat_score")
	if int(run.get("current_tile", 0)) != 1:
		_fail("current_tile should start at 1")
	else:
		_pass("current_tile=1")
	var tiles: Array = run.get("tiles", [])
	if tiles.size() != 7:
		_fail("tiles array size %d" % tiles.size())
	else:
		_pass("tiles array size 7")
	for t in tiles:
		if bool(t.get("cleared", false)):
			_fail("tile should start uncleared")
			break
		if (t.get("enemies", []) as Array).is_empty():
			_fail("tile enemies empty")
			break
	_pass("tiles uncleared with enemies")

	# Cannot advance before clear
	gs.active_mission_quest_id = Q_WOLF
	if gs.mission_can_advance():
		_fail("should not advance before clear")
	else:
		_pass("advance blocked before clear")
	if gs.advance_mission_tile():
		_fail("advance_mission_tile should fail before clear")
	else:
		_pass("advance rejected before clear")

	# Clear tiles 1..6 and advance
	for i in range(1, 7):
		gs.active_mission_quest_id = Q_WOLF
		var info: Dictionary = gs.mark_mission_tile_cleared(2)
		if not bool(info.get("ok", false)):
			_fail("mark clear tile %d" % i)
			_finish()
			return
		if i < 7:
			if not gs.advance_mission_tile():
				_fail("advance after tile %d" % i)
				_finish()
				return
	_pass("advanced through tiles 1→7")
	run = gs.get_mission_run(Q_WOLF)
	if int(run.get("current_tile", 0)) != 7:
		_fail("expected current_tile 7, got %d" % int(run.get("current_tile", 0)))
	else:
		_pass("on tile 7")
	if int(run.get("score", 0)) <= 0:
		_fail("combat_score should accumulate")
	else:
		_pass("score accumulated: %d" % int(run.get("score", 0)))

	# Final clear + complete
	gs.active_mission_quest_id = Q_WOLF
	gs.mark_mission_tile_cleared(2)
	var gold_before: int = int(gs.gold)
	var done: Dictionary = gs.complete_mission_if_ready()
	if not bool(done.get("ok", false)):
		_fail("complete_mission_if_ready: %s" % str(done))
	else:
		_pass("mission completed")
	if int(gs.gold) <= gold_before:
		_fail("gold reward not applied")
	else:
		_pass("gold reward +%d" % (int(gs.gold) - gold_before))
	run = gs.get_mission_run(Q_WOLF)
	if not bool(run.get("completed", false)):
		_fail("run.completed false")
	else:
		_pass("run.completed")

	# Traverse quest completes without score requirement
	if not gs.accept_quest(Q_HERB):
		_fail("accept q_herb")
		_finish()
		return
	_pass("accepted q_herb")
	for i in range(1, 8):
		gs.active_mission_quest_id = Q_HERB
		gs.mark_mission_tile_cleared(1)
		if i < 7:
			if not gs.advance_mission_tile():
				_fail("herb advance %d" % i)
				_finish()
				return
	gs.active_mission_quest_id = Q_HERB
	done = gs.complete_mission_if_ready()
	if not bool(done.get("ok", false)):
		_fail("herb complete failed")
	else:
		_pass("herb traverse complete")

	# SceneRouter gate
	gs.new_game()
	gs.accept_quest(Q_WOLF)
	var gate: Dictionary = gs.start_mission_combat(Q_WOLF)
	if not bool(gate.get("ok", false)):
		_fail("start_mission_combat: %s" % str(gate))
	else:
		_pass("start_mission_combat ok")
	gate = gs.start_mission_combat("missing_quest")
	if bool(gate.get("ok", false)):
		_fail("missing quest should fail")
	else:
		_pass("missing quest rejected")

	# Band tables present
	for key in ["village_band_mult", "score_per_kill_by_band", "enemies_per_tile_by_band"]:
		if typeof(gs.quest_file.get(key, null)) != TYPE_DICTIONARY:
			_fail("missing table " + key)
		else:
			_pass("table " + key)

	_finish()
