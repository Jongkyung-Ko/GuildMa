extends SceneTree

## Guild war screens at both landscape sizes.
## OUT_DIR=/tmp/guildwar godot4 --path . --display-driver x11 -s res://scripts/core/capture_guildwar.gd

var out_dir := OS.get_environment("OUT_DIR")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if out_dir == "":
		out_dir = "/tmp/guildwar"
	DirAccess.make_dir_recursive_absolute(out_dir)
	await process_frame
	var gs := root.get_node("/root/GameState")
	gs.new_game()
	## Fill three parties at the opponent's level so the field is full.
	var kits := {"tank": ["방패 막기", "도발", "견고함"], "healer": ["치유", "축복", "보호막"],
		"mage": ["마력탄", "화염구", "냉기탄"], "dps": ["연속 베기", "급습", "일섬"]}
	for m in gs.members:
		m["level"] = 18
	for p in range(2):
		var ids: Array = []
		for adv in gs.adventurer_pool:
			if ids.size() >= 5 or str(adv.get("village_id", "")) != ["moonshadow", "mistfall"][p]:
				continue
			var m: Dictionary = adv.duplicate(true)
			m["id"] = "cap_%d_%d" % [p, ids.size()]
			m["job"] = ["tank", "healer", "mage", "dps", "dps"][ids.size()]
			m["skills"] = kits[m.job]
			m["level"] = 18
			gs.LookCatalogScript.apply(m)
			gs.members.append(m)
			ids.append(m.id)
		gs.guild_party_list.append({"id": "cap%d" % p, "member_ids": ids, "duty": "", "duty_status": "idle"})
	for id in ["potion_hp_s", "potion_mp_s", "potion_hp_party", "potion_mp_party", "party_atk_x2", "party_def_x2",
			"party_invuln", "elixir_str", "bot_healer", "bot_archer", "summon_golem", "summon_dragon", "bomb_low"]:
		gs.add_item(id, 3)
	for size in [Vector2i(1366, 768), Vector2i(844, 390)]:
		var tag := "%dx%d" % [size.x, size.y]
		root.get_window().size = size
		await create_timer(0.3).timeout
		root.set_meta("guildwar_village_id", "moonshadow")
		var scene: Node = load("res://scenes/guildwar/guildwar.tscn").instantiate()
		root.add_child(scene)
		for row in scene._rows:
			if row.reason == "" and not scene.picked.has(row.id) and scene.picked.size() < 3:
				scene._toggle_party(row.id)
		await create_timer(0.4).timeout
		_save("%s_1_setup" % tag)
		await scene.start_battle()
		await create_timer(2.0).timeout
		_save("%s_2_opening" % tag)
		scene.field.set_lord_policy("atk", "attack")
		scene.field.set_lord_policy("atk", "rear")
		await create_timer(2.0).timeout
		_save("%s_3_policy" % tag)
		scene._on_order(2, "front")
		await create_timer(5.0).timeout
		_save("%s_4_fight" % tag)
		scene.hud.press_item("potion_hp_s")
		await create_timer(0.3).timeout
		_save("%s_5_item_target" % tag)
		scene.hud.press_item("potion_hp_s")
		scene.hud.press_item("summon_golem")
		scene.hud.press_item("party_def_x2")
		await create_timer(1.5).timeout
		_save("%s_6_item_used" % tag)
		scene._ask_retreat()
		await create_timer(0.3).timeout
		_save("%s_7_retreat" % tag)
		scene._close_dialog()
		scene.field.fighting = true
		scene.field.lord_of("def").take_damage(1e9)
		await create_timer(2.2).timeout
		_save("%s_8_result" % tag)
		scene.queue_free()
		await process_frame
	quit(0)


func _save(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, tag])
