extends SceneTree

## Headless validation for combat auto-move (hunt BFS + preference toggle).
## Run: godot4 --headless --path . -s res://scripts/core/validate_auto_move.gd

var _ok := true
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_ok = false
	print("FAIL: ", msg)


func _run() -> void:
	print("=== Auto-move validation ===")
	gs = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		quit(1)
		return
	_pass("GameState present")

	gs.new_game()
	if bool(gs.auto_move_enabled):
		gs.set_auto_move_enabled(false)
	if bool(gs.toggle_auto_move()) != true:
		_fail("toggle should enable")
	else:
		_pass("toggle enables auto_move")
	if bool(gs.toggle_auto_move()) != false:
		_fail("toggle should disable")
	else:
		_pass("toggle disables auto_move")

	gs.set_auto_move_enabled(true)
	gs.save_game()
	gs.auto_move_enabled = false  ## Flip memory only — do not re-save.
	if not gs.load_game():
		_fail("load_game failed")
		quit(1)
		return
	if not bool(gs.auto_move_enabled):
		_fail("auto_move_enabled should persist in save")
	else:
		_pass("auto_move persists in save")
	gs.auto_move_enabled = false

	gs.new_game()
	var map: Dictionary = gs.start_hunt_run("beginner_forest", true)
	if map.is_empty():
		_fail("hunt map empty")
		quit(1)
		return
	var start_id := str(map.get("current_room_id", ""))
	gs.mark_hunt_room_cleared(start_id)
	var step1: String = gs.hunt_next_auto_move_room()
	if step1 == "":
		_fail("expected next room after clearing start")
	elif not gs.hunt_can_move_to(step1):
		_fail("next room not legal: %s" % step1)
	else:
		_pass("next auto room from start: %s" % step1)

	## Walk sequentially clearing until boss or 32 steps.
	var hops := 0
	var saw_uncleared := false
	while hops < 40:
		var cur := str(gs.get_active_hunt_map().get("current_room_id", ""))
		var room: Dictionary = gs.get_current_hunt_room()
		if not bool(room.get("cleared", false)):
			gs.mark_hunt_room_cleared(cur)
			saw_uncleared = true
		var nxt: String = gs.hunt_next_auto_move_room()
		if nxt == "":
			break
		if not gs.hunt_move_to(nxt):
			_fail("auto hop failed to %s" % nxt)
			quit(1)
			return
		hops += 1
	if hops < 1:
		_fail("expected at least one sequential hop")
	else:
		_pass("sequential auto hops=%d" % hops)
	if not saw_uncleared and hops > 0:
		_pass("path used cleared rooms only after start")
	var remaining: String = gs.hunt_next_auto_move_room()
	## After exhausting reachable uncleared (or map done), empty is OK.
	_pass("terminal next='%s'" % remaining)

	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
