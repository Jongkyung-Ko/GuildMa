extends SceneTree

## Headless validation for castle siege hub + sequential boss combat entry.
## Run: godot4 --headless --path . -s res://scripts/core/validate_castle_siege.gd

const ART := "/opt/cursor/artifacts/castle_siege_validation"
const EXPECT_CASTLES := {
	"eldria": ["fenrir", "malkav", "malachi"],
	"icecrown": ["gorgon", "lilith", "bone_golem"],
	"abysscal": ["behemoth", "vorak", "morgana"],
}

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
	var body := "\n".join(_lines) + "\n"
	var f := FileAccess.open(ART + "/validation_run.log", FileAccess.WRITE)
	if f:
		f.store_string(body)


func _finish() -> void:
	_flush()
	_log("RESULT: " + ("PASS" if _ok else "FAIL"))
	quit(0 if _ok else 1)


func _run() -> void:
	_log("=== Castle siege validation ===")
	gs = root.get_node_or_null("/root/GameState")
	sr = root.get_node_or_null("/root/SceneRouter")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	if sr == null:
		_fail("SceneRouter missing")
		_finish()
		return
	_pass("Autoloads present")

	if not ResourceLoader.exists("res://scenes/world_map/castle_siege.tscn"):
		_fail("castle_siege.tscn missing")
	else:
		_pass("castle_siege.tscn present")
	if not sr.has_method("go_castle") or not sr.has_method("go_siege_combat"):
		_fail("SceneRouter go_castle/go_siege_combat missing")
	else:
		_pass("SceneRouter siege APIs present")

	gs.new_game()

	for cid in EXPECT_CASTLES.keys():
		var marker: Dictionary = gs.get_castle_marker(cid)
		if marker.is_empty():
			_fail("missing castle marker " + cid)
			continue
		_pass("castle marker " + cid)
		var bosses: Array = gs.list_castle_siege_bosses(cid)
		var got: Array = []
		for b in bosses:
			if typeof(b) == TYPE_DICTIONARY:
				got.append(str(b.get("id", "")))
		var expect: Array = EXPECT_CASTLES[cid]
		if got != expect:
			_fail("%s bosses %s want %s" % [cid, str(got), str(expect)])
		else:
			_pass("%s boss order ok" % cid)
		if str(gs.get_castle_owner(cid)) != "ai":
			_fail("%s should start AI-owned" % cid)
		else:
			_pass("%s AI-owned at start" % cid)
		var next_id := str(gs.next_siege_boss_id(cid))
		if next_id != str(expect[0]):
			_fail("%s next boss %s want %s" % [cid, next_id, str(expect[0])])
		else:
			_pass("%s next=%s" % [cid, next_id])

	var gate: Dictionary = gs.can_start_siege_combat("eldria")
	if not bool(gate.get("ok", false)) or str(gate.get("boss_id", "")) != "fenrir":
		_fail("can_start_siege_combat eldria → fenrir failed: " + str(gate))
	else:
		_pass("can_start_siege_combat eldria → fenrir")

	# Clear fenrir → next is malkav; clear all → player owns castle.
	gs.bosses_cleared["fenrir"] = true
	if str(gs.next_siege_boss_id("eldria")) != "malkav":
		_fail("after fenrir clear next should be malkav")
	else:
		_pass("progress next=malkav")
	gs.bosses_cleared["malkav"] = true
	gs.bosses_cleared["malachi"] = true
	if str(gs.next_siege_boss_id("eldria")) != "":
		_fail("all cleared should have empty next")
	else:
		_pass("all eldria bosses cleared")
	var claimed: bool = gs.sync_castle_ownership_from_bosses("eldria")
	if not claimed or str(gs.get_castle_owner("eldria")) != "player":
		_fail("eldria should become player-owned")
	else:
		_pass("eldria player-owned after sync")

	# Router meta wiring (no scene change assert beyond method call return).
	gs.bosses_cleared.erase("fenrir")
	gs.bosses_cleared.erase("malkav")
	gs.bosses_cleared.erase("malachi")
	gs.castle_owners.erase("eldria")
	var combat_gate: Dictionary = sr.go_siege_combat("eldria", "fenrir")
	if not bool(combat_gate.get("ok", false)):
		_fail("go_siege_combat failed: " + str(combat_gate))
	else:
		_pass("go_siege_combat ok")
	await process_frame
	await process_frame
	if str(root.get_meta("siege_castle_id", "")) != "eldria":
		_fail("siege_castle_id meta not set")
	else:
		_pass("siege_castle_id meta set")
	if str(root.get_meta("siege_boss_id", "")) != "fenrir":
		_fail("siege_boss_id meta not set")
	else:
		_pass("siege_boss_id meta set")

	# Hub scene loads.
	sr.go_castle("icecrown")
	await process_frame
	await process_frame
	var scene := root.get_child(root.get_child_count() - 1)
	# Current scene may be under tree differently; check meta + resource path via change.
	if str(root.get_meta("castle_id", "")) != "icecrown":
		_fail("go_castle did not set castle_id")
	else:
		_pass("go_castle sets castle_id=icecrown")
	var current := current_scene
	if current == null or not str(current.get_script()).contains("castle_siege_screen"):
		# Fallback: scene filename via scene file path if available.
		if current == null or current.name != "CastleSiege":
			_fail("current scene is not CastleSiege (got %s)" % (current.name if current else "null"))
		else:
			_pass("CastleSiege scene active")
	else:
		_pass("castle_siege_screen script on current scene")

	_finish()
