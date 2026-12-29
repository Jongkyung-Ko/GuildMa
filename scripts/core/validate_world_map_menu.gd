extends SceneTree

## World unlock rule, expedition party list and which map buttons show.
## godot4 --headless --path . -s res://scripts/core/validate_world_map_menu.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("PASS: " if ok else "FAIL: ", what)
	if not ok:
		_failed += 1


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.debug_mode = false
	root.set_meta("village_town_id", "elderwood")
	_check(gs.is_world_unlocked("human") and not gs.is_world_unlocked("elf") and not gs.is_world_unlocked("orc"), "only the human world starts open")

	var ids: Array = gs.list_guild_party_ids()
	gs.gold = 100000
	gs.set_party_duty(ids[1], "hunt", "beginner_forest", "elderwood")
	gs.start_party_duty(ids[1])
	gs.start_party_training(ids[2])
	gs.guild_party_list.append(gs._blank_party("p_empty"))
	_check([gs.expedition_block_reason(ids[1]), gs.expedition_block_reason(ids[2]), gs.expedition_block_reason("p_empty")] == ["업무 중", "훈련 중", "빈 파티"], "busy and empty parties say why")
	_check(not gs.set_expedition_party(ids[1]) and gs.expedition_party_id == ids[0], "a busy party cannot be picked")
	gs.stop_party_duty(ids[1])
	_check(gs.set_expedition_party(ids[1]) and gs.expedition_party_caption().begins_with("출정 파티: 2파티"), "a picked party shows on the button")
	gs.set_castle_owner("eldria", "player")
	gs.toggle_mine_party(ids[0], "eldria")
	_check(gs.expedition_block_reason(ids[0]) == "채굴 중", "a mining party says why")

	var map: Control = load("res://scenes/world_map/world_map.tscn").instantiate()
	root.add_child(map)
	map._on_marker_pressed("elderwood", "village")
	_check(map._town_btn.visible and not map._dungeon_btn.visible, "an open village offers entry only")
	map._on_marker_pressed("icecrown", "castle")
	_check(map._siege_btn.visible and not map._siege_btn.disabled, "a castle outside the current region can be sieged")
	map._on_marker_pressed("south_volcano", "lair")
	_check(map._dungeon_btn.visible, "the volcano keeps its dungeon button")
	map._switch_world("elf")
	for pick in [["silvaren", "village"], ["lunasil", "castle"]]:
		map._on_marker_pressed(pick[0], pick[1])
		_check(not (map._town_btn.visible or map._guildwar_btn.visible or map._siege_btn.visible or map._dungeon_btn.visible) \
			and map._status_label.text == "인간 세계 성 3개를 점령하면 열립니다", "closed world shows %s as info only" % pick[0])
	for castle in ["icecrown", "abysscal"]:
		gs.set_castle_owner(castle, "player")
	_check(gs.is_world_unlocked("elf") and not gs.is_world_unlocked("orc"), "three human castles open the elf world only")
	map._on_marker_pressed("arcadia", "castle")
	_check(map._siege_btn.visible, "elf castles can be sieged once open")
	for castle in ["lunasil", "arcadia", "sylphid"]:
		gs.set_castle_owner(castle, "player")
	_check(gs.is_world_unlocked("orc"), "three elf castles open the orc world")
	map.free()
	print("=== WORLD MAP MENU: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(1 if _failed > 0 else 0)
