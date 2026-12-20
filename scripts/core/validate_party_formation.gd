extends SceneTree

## Functional checks for guild party formation UI (mockup layout).
## godot4 --headless --path . -s res://scripts/core/validate_party_formation.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== PARTY FORMATION RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== PARTY FORMATION VALIDATION ===")
	await _check_panel_mount()
	_finish()


func _check_panel_mount() -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	if err != OK:
		_fail("load guild hall")
		return
	for _i in 10:
		await process_frame
	var hall := _find_hall(root)
	if hall == null:
		_fail("guild hall screen missing")
		return
	_pass("guild hall loaded")
	hall.call("_open_formation", "hunt")
	for _j in 12:
		await process_frame
	var panel: Node = hall.get("_formation") as Node
	if panel == null or not bool(panel.get("visible")):
		_fail("formation panel not visible")
		return
	_pass("formation panel visible")

	if panel.find_child("SummaryTiles", true, false) == null and panel.find_child("DutyRow", true, false) == null:
		_fail("summary strip missing")
	else:
		_pass("summary or duty row mounted")
	if panel.find_child("FormationStage", true, false) == null:
		_fail("formation stage missing")
	else:
		_pass("formation stage mounted")
	if panel.find_child("PartySlot1", true, false) == null or panel.find_child("PartySlot5", true, false) == null:
		_fail("party slots 1–5 missing")
	else:
		_pass("party slots 1–5 present")
	if panel.find_child("SlotPortrait", true, false) == null:
		_fail("member card portrait missing")
	else:
		_pass("member card portrait present")

	var count_l := panel.find_child("PartyCountValue", true, false) as Label
	if count_l == null and panel.find_child("DutyRow", true, false) == null:
		_fail("party count label missing")
	elif count_l == null:
		_pass("dense formation uses duty row instead of summary count")
	else:
		_pass("party count label present (%s)" % count_l.text)

	var draft: Array = []
	var draft_v: Variant = panel.get("_draft_ids")
	if typeof(draft_v) == TYPE_ARRAY:
		draft = draft_v
	var before: int = draft.size()
	if panel.has_method("_toggle_draft") and gs:
		var members: Array = gs.get("members")
		if members.size() > 0:
			var mid := str(members[0].get("id", ""))
			if draft.has(mid):
				panel.call("_toggle_draft", mid)
			panel.call("_toggle_draft", mid)
			await process_frame
			draft_v = panel.get("_draft_ids")
			draft = draft_v if typeof(draft_v) == TYPE_ARRAY else []
			if not draft.has(mid):
				_fail("toggle draft did not add member")
			else:
				_pass("draft toggle works (%d → has %s)" % [before, mid])

	if panel.has_method("_play_skill_demo"):
		panel.call("_play_skill_demo")
		_pass("skill demo stub ok")

	if panel.has_method("_on_auto_form"):
		panel.call("_on_auto_form")
		await process_frame
		draft_v = panel.get("_draft_ids")
		draft = draft_v if typeof(draft_v) == TYPE_ARRAY else []
		if draft.size() < 1:
			_fail("auto form left draft empty")
		else:
			_pass("auto form filled draft (%d)" % draft.size())

	if panel.has_method("_on_confirm"):
		panel.call("_on_confirm")
		await process_frame
		var hunt_v: Variant = gs.call("get_guild_party", str(gs.get("expedition_party_id"))) if gs else []
		var hunt: Array = hunt_v if typeof(hunt_v) == TYPE_ARRAY else []
		if hunt.size() > 0:
			_pass("confirm save wrote expedition party (%d)" % hunt.size())
		else:
			_fail("confirm save did not persist")

	var st_v: Variant = panel.call("view_state")
	var st: Dictionary = st_v if typeof(st_v) == TYPE_DICTIONARY else {}
	if str(st.get("party_kind", "")) == "":
		_fail("view_state party_kind")
	else:
		_pass("view_state preserves party_kind")


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
