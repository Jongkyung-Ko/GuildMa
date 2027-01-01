extends SceneTree

## Hunting-ground screens next to the settings window, for the UI style check. Needs a real display.
## OUT_DIR=/tmp/hunt-ui xvfb-run -a godot4 --path . -s res://scripts/core/capture_hunt_ui_style.gd
## Optional: CAPTURE_LANG=en. Not a visual PASS.

const SIZES := [Vector2i(1366, 768), Vector2i(844, 390)]

var _out := ""
var _tag := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ABORT: headless — need real display")
		quit(2)
		return
	_out = OS.get_environment("OUT_DIR")
	if _out == "":
		_out = "/tmp/hunt-ui"
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	var lang := OS.get_environment("CAPTURE_LANG")
	root.get_node("/root/UIStyle").set_language(lang if lang != "" else "ko")
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	for sz in SIZES:
		_tag = "%dx%d" % [sz.x, sz.y]
		root.get_window().size = sz
		await _settle()
		gs.new_game()
		for id in ["potion_hp_s", "potion_hp_m", "potion_mp_s"]:
			gs.add_item(id, 4)

		change_scene_to_file("res://scenes/title/settings.tscn")
		await _settle()
		await _shot("0_settings")

		sr.go_hunt("beginner_forest", true)
		var combat := await _combat()
		var ui: Node = combat.get("_ui")
		var slots: Node = ui.get("_item_slots")
		slots.assign_slot(0, "potion_hp_s")
		slots.assign_slot(1, "potion_mp_s")
		await _settle()
		if str(combat.get_phase_name()) == "fighting":
			combat.toggle_pause()
		ui.refresh()
		await _shot("1_hunt")
		## Mixed levels, a wounded, a drained and a fallen member, plus a summon.
		var allies: Array = combat.get_allies()
		gs.get_member_by_id(str(allies[1].member_id))["level"] = 27
		gs.get_member_by_id(str(allies[2].member_id))["level"] = 100
		gs.add_item("summon_golem", 1)
		combat.toggle_pause()
		combat.use_combat_item("summon_golem")
		allies[3].take_damage(99999.0, null, {"heavy": true})
		combat.toggle_pause()
		allies[1].hp = allies[1].hp_max * 0.35
		allies[2].mp = allies[2].mp_max * 0.2
		combat.select_ally(allies[0])
		combat.set_focus_enemy(combat.get_enemies()[0])
		ui.bind_boss(combat.get_enemies()[0])
		ui.refresh()
		await _shot("2_selected_boss")
		ui.bind_boss(null)
		slots.open_slot(3)
		await _shot("3_item_picker")
		slots.open_slot(3)
		var mix := ["potion_hp_s", "potion_mp_party", "elixir_str", "party_invuln", "bomb_mid", "summon_dragon", "bot_mage", "summon_goblin"]
		for i in mix.size():
			gs.add_item(mix[i], [3, 12, 2, 1, 5, 1, 2, 4][i])
			slots.assign_slot(i, mix[i])
		slots._set_hot(4)
		await _shot("9_items")
		slots._set_hot(-1)
		ui._open_hunt_modal()
		await _shot("4_map_fighting")
		ui.get("_modal")._close()
		if str(combat.get_phase_name()) == "paused":
			combat.toggle_pause()
		await _win(combat)
		await _shot("5_result")
		combat.dismiss_battle_result()
		ui.refresh()
		await _shot("6_cleared")
		ui._open_hunt_modal()
		var modal: Node = ui.get("_modal")
		for rid in gs.get_active_hunt_map().get("rooms", {}):
			if gs.hunt_can_move_to(str(rid)):
				modal.set("_selected", str(rid))
		modal._refresh_detail()
		await _shot("7_map_cleared")

		## The HUD is shared with dungeons.
		sr.go_dungeon_combat("shadow_crypt", 1)
		combat = await _combat()
		await _win(combat)
		combat.dismiss_battle_result()
		combat.get("_ui").refresh()
		await _shot("8_dungeon")
	quit(0)


func _combat() -> Node:
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.has_method("get_enemies") and not current_scene.get_enemies().is_empty():
			break
	return current_scene


func _win(combat: Node) -> void:
	for i in 60:
		if str(combat.get_phase_name()) != "fighting":
			break
		for e in combat.get_enemies():
			if is_instance_valid(e) and not bool(e.is_dead):
				e.take_damage(999999.0, null, {"heavy": true})
		await process_frame
	while combat.is_last_blow_playing(): ## The result card opens after the last fall.
		await process_frame
	await _settle()


func _settle() -> void:
	for i in 6:
		await process_frame
	await create_timer(0.3).timeout


func _shot(shot_name: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, shot_name, _tag])
	print("SHOT ", shot_name, " ", _tag)
