extends SceneTree

## Unassigned filter actions, new-party assign, and duty stop.
## godot4 --headless --path . -s res://scripts/core/validate_party_assign_duty.gd

var _failed := 0
var _passed := 0
var _recruit_seq := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== PARTY ASSIGN DUTY RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _add_recruits(gs: Node, count: int) -> void:
	gs.set("gold", 999999)
	gs.set("reputation", 999999)
	for n in count:
		_recruit_seq += 1
		var adv := {
			"id": "adv_assign_%d" % _recruit_seq,
			"name": "대기%d" % _recruit_seq,
			"job": ["tank", "dps", "healer", "mage"][n % 4],
			"level": 2,
			"str": 5, "vit": 5, "agi": 5, "int": 5, "wis": 5,
			"skills": [],
			"contract": 0,
			"req_reputation": 0,
			"grade": "C",
		}
		gs.call("recruit_adventurer", adv)


func _party_snapshot(gs: Node) -> Dictionary:
	var snap := {}
	for pid in gs.call("list_guild_party_ids"):
		snap[str(pid)] = (gs.call("get_guild_party_slots", str(pid)) as Array).duplicate()
	return snap


func _run() -> void:
	print("=== PARTY ASSIGN DUTY VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	_add_recruits(gs, 8)
	var waiting := int(gs.call("unassigned_member_count"))
	if waiting < 1:
		_fail("expected unassigned recruits, got %d" % waiting)
		_finish()
		return
	_pass("recruits left %d unassigned" % waiting)

	var open_id := str(gs.call("ensure_open_party_slot"))
	if open_id == "":
		open_id = str(gs.call("party_id_with_open_slot"))
	var before_fill: Array = gs.call("get_guild_party", open_id)
	if not bool(gs.call("fill_party_from_unassigned", open_id, false)):
		_fail("fill_party_from_unassigned failed for %s" % open_id)
	else:
		var after_fill: Array = gs.call("get_guild_party", open_id)
		if after_fill.size() <= before_fill.size():
			_fail("fill did not add members to %s" % open_id)
		else:
			_pass("auto fill added members to %s (%d → %d)" % [open_id, before_fill.size(), after_fill.size()])

	_add_recruits(gs, 6)
	var snap := _party_snapshot(gs)
	var waiting2 := int(gs.call("unassigned_member_count"))
	var party_n := (gs.call("list_guild_party_ids") as Array).size()
	if waiting2 < 1:
		_fail("second recruit wave left nobody unassigned")
	elif not bool(gs.call("assign_unassigned_members_to_parties", false)):
		_fail("assign_unassigned_members_to_parties failed")
	else:
		var kept_fill := true
		for pid_fill in snap.keys():
			var now_fill: Array = gs.call("get_guild_party_slots", str(pid_fill))
			var old_fill: Array = snap[pid_fill]
			if now_fill.size() < old_fill.size():
				kept_fill = false
				break
			for i_fill in old_fill.size():
				if str(old_fill[i_fill]) != "" and str(now_fill[i_fill]) != str(old_fill[i_fill]):
					kept_fill = false
					break
		if not kept_fill:
			_fail("existing party members moved during unassigned auto form")
		elif int(gs.call("unassigned_member_count")) != 0:
			_fail("unassigned members remain after forming parties from them")
		else:
			_pass("unassigned members formed into parties without moving assigned members")

	_add_recruits(gs, 6)
	snap = _party_snapshot(gs)
	waiting2 = int(gs.call("unassigned_member_count"))
	party_n = (gs.call("list_guild_party_ids") as Array).size()
	if waiting2 < 1:
		_fail("third recruit wave left nobody unassigned")
	elif not bool(gs.call("assign_unassigned_to_new_parties", false)):
		_fail("assign_unassigned_to_new_parties failed")
	else:
		var kept := true
		for pid in snap.keys():
			var now: Array = gs.call("get_guild_party_slots", str(pid))
			var old: Array = snap[pid]
			if now.size() < old.size():
				kept = false
				break
			for i in old.size():
				if str(old[i]) != "" and str(now[i]) != str(old[i]):
					kept = false
					break
		var party_n2 := (gs.call("list_guild_party_ids") as Array).size()
		var partial := 0
		for pid2 in gs.call("list_guild_party_ids"):
			if (gs.call("get_guild_party", str(pid2)) as Array).size() < int(gs.get("PARTY_SIZE_MAX")):
				partial += 1
		if not kept:
			_fail("existing party members changed during automatic assign")
		elif partial > 1:
			_fail("automatic assign left %d partial parties" % partial)
		elif int(gs.call("unassigned_member_count")) != 0:
			_fail("unassigned members remain after new-party assign")
		else:
			_pass("unassigned members filled existing parties before new ones (%d → %d)" % [party_n, party_n2])

	var duty_id := ""
	for pid in gs.call("list_guild_party_ids"):
		if str(pid) == str(gs.get("expedition_party_id")):
			continue
		var ids: Array = gs.call("get_guild_party", str(pid))
		if ids.size() >= 4:
			duty_id = str(pid)
			break
	if duty_id == "":
		_fail("no delegated party with 4 members")
	elif not bool(gs.call("set_party_duty", duty_id, "train", "training")):
		_fail("could not assign train duty")
	elif not bool(gs.call("start_party_duty", duty_id)):
		_fail("could not start train duty")
	elif not bool(gs.call("stop_party_duty", duty_id)):
		_fail("stop_party_duty failed")
	else:
		var party: Dictionary = {}
		for entry in gs.get("guild_party_list"):
			if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == duty_id:
				party = entry
				break
		if str(party.get("duty_status", "")) == "running":
			_fail("duty still running after stop")
		elif bool(party.get("duty_repeat", false)):
			_fail("repeat stayed on after stop")
		else:
			_pass("stop halted %s duty" % duty_id)

	_add_recruits(gs, 4)
	if int(gs.call("unassigned_member_count")) < 1:
		_fail("expected unassigned members before the formation filter check")
		_finish()
		return

	var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	if err != OK:
		_fail("load guild hall")
		_finish()
		return
	for _i in 12:
		await process_frame
	var hall := _find_hall(root)
	if hall == null:
		_fail("guild hall missing")
		_finish()
		return
	hall.call("_open_formation", str(gs.get("expedition_party_id")))
	for _j in 12:
		await process_frame
	var panel: Node = hall.get("_formation") as Node
	if panel == null or panel.find_child("OutsidePartyButton", true, false) == null:
		_fail("outside-party filter button missing")
	elif panel.find_child("FillPartyButton", true, false) == null:
		_fail("unassigned auto-form button missing")
	elif str((panel.find_child("FillPartyButton", true, false) as Button).text) != "전원자동편성":
		_fail("auto-form button is not named 전원자동편성")
	elif panel.find_child("DutyRepeatButton", true, false) != null or panel.find_child("DutyEvenButton", true, false) != null:
		_fail("formation still shows repeat or even-assign controls")
	elif panel.find_child("CombatPolicyList", true, false) != null:
		_fail("combat policy list still sits under the placement board")
	elif panel.find_child("CombatPolicyOption", true, false) == null:
		_fail("placement card combat policy missing")
	else:
		_pass("formation filter, auto fill, and card combat policies present; repeat/even removed")
		var healer_opt: OptionButton = null
		var draft_ids: Array = panel.get("_draft_ids")
		for slot_i in draft_ids.size():
			var mid := str(draft_ids[slot_i])
			var member: Dictionary = gs.call("get_member_by_id", mid)
			if str(member.get("job", "")) != "healer":
				continue
			var slot := panel.find_child("PartySlot%d" % (slot_i + 1), true, false)
			if slot:
				healer_opt = slot.get_node_or_null("CombatPolicyOption") as OptionButton
			break
		if healer_opt == null or not healer_opt.visible:
			_fail("healer policy control missing under the placement card")
		elif str(healer_opt.get_item_metadata(healer_opt.selected)) != "heal_focus":
			_fail("healer default policy is not heal priority")
		else:
			var healer_slot := healer_opt.get_parent() as Control
			var plate := healer_slot.find_child("NamePlate", true, false) as Control if healer_slot else null
			if plate == null or healer_opt.get_global_rect().position.y + 0.5 < plate.get_global_rect().end.y:
				_fail("combat policy is not directly under the placement card")
			else:
				_pass("healer defaults to heal priority under the placement card")
		panel.set("_filter_outside_party", true)
		panel.call("_populate_members")
		var grid := panel.find_child("MemberCards", true, false)
		var shown := 0
		var leaked := false
		var assigned_shown := ""
		if grid:
			for card in grid.get_children():
				shown += 1
				var mid := str(card.get_meta("member_id", ""))
				if str(gs.call("member_party_kind", mid)) != "":
					leaked = true
					assigned_shown = mid
		var waiting_now := int(gs.call("unassigned_member_count"))
		if leaked:
			_fail("unassigned filter still shows party member %s" % assigned_shown)
		elif shown != waiting_now:
			_fail("unassigned filter showed %d cards, expected %d unassigned" % [shown, waiting_now])
		else:
			_pass("unassigned filter shows only members with no party (%d cards)" % shown)
		var before_auto := _party_snapshot(gs)
		panel.call("_on_fill_party")
		for _auto in 4:
			await process_frame
		var moved := false
		for pid_keep in before_auto.keys():
			var kept_ids: Array = before_auto[pid_keep]
			var now_ids: Array = gs.call("get_guild_party_slots", str(pid_keep))
			if now_ids.size() < kept_ids.size():
				moved = true
				break
			for keep_i in kept_ids.size():
				if str(kept_ids[keep_i]) != "" and str(now_ids[keep_i]) != str(kept_ids[keep_i]):
					moved = true
					break
		if moved:
			_fail("전원자동편성 moved members who already belonged to a party")
		elif int(gs.call("unassigned_member_count")) != 0:
			_fail("전원자동편성 left unassigned members")
		else:
			_pass("전원자동편성 placed only unassigned members")

	hall.call("_set_mode", "duty")
	for _k in 12:
		await process_frame
	var duty_panel: Node = hall.get("_duty_panel") as Node
	if duty_panel == null or not bool(duty_panel.get("visible")):
		_fail("party duty panel not visible")
	elif duty_panel.find_child("DutyPartyList", true, false) == null:
		_fail("duty party list missing")
	elif hall.find_child("FormationMenuBtn_duty", true, false) == null:
		_fail("파티 업무 menu button missing")
	elif duty_panel.find_child("PartyCpLabel", true, false) == null:
		_fail("party CP label missing on duty page")
	else:
		var cp_lab := duty_panel.find_child("PartyCpLabel", true, false) as Label
		if cp_lab == null or cp_lab.text.find("CP") < 0:
			_fail("duty page party CP text missing")
		else:
			_pass("party duty page, menu button, and party CP present (%s)" % cp_lab.text)
		var menu_btn := hall.find_child("FormationMenuBtn_duty", true, false)
		var icon := menu_btn.find_child("Icon", true, false) as TextureRect if menu_btn else null
		var tex_path := ""
		if icon and icon.texture:
			tex_path = str(icon.texture.resource_path)
		if tex_path.find("icon_duty_") < 0:
			_fail("duty menu icon is not the framed duty icon (%s)" % tex_path)
		else:
			_pass("duty menu uses framed duty icon")

	_finish()


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_open_duty_panel"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
