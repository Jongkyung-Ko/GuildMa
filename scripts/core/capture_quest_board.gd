extends SceneTree

## Quest board captures: fresh, mixed states, and the widest numbers, in each language.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_quest_board.gd
## Optional OUT_DIR. Also checks that no card or label runs past the panel.

const SIZES := [Vector2i(1366, 768), Vector2i(844, 390), Vector2i(1280, 720)]
const WIDE_VILLAGE := "abyssgate"

var _out := ""
var _bad := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	if _out == "":
		_out = "/opt/cursor/artifacts/quest-board"
	DirAccess.make_dir_recursive_absolute(_out)
	var gs: Node = root.get_node("/root/GameState")
	for sz in SIZES:
		root.size = sz
		DisplayServer.window_set_size(sz)
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		for lang in ["ko", "en", "zh_CN"]:
			TranslationServer.set_locale(lang)
			var tag := "%s_%dx%d" % [lang, sz.x, sz.y]
			gs.call("new_game")
			await _shot("fresh_" + tag, "elderwood")
			_seed_states(gs, "elderwood")
			await _shot("states_" + tag, "elderwood")
			_seed_states(gs, WIDE_VILLAGE)
			await _shot("wide_" + tag, WIDE_VILLAGE)
	print("CAPTURE quest board done, overflow=%d" % _bad)
	quit(0 if _bad == 0 else 1)


## Exterminate under way, herb cleared once, ruins cleared the maximum times.
func _seed_states(gs: Node, village: String) -> void:
	root.set_meta("village_town_id", village)
	for qid in ["q_exterminate", "q_herb", "q_ruins"]:
		gs.call("accept_quest", qid)
		var aq: Dictionary = gs.call("get_active_quest", qid, village).duplicate(true)
		if aq.is_empty():
			printerr("not accepted: ", qid, " ", village)
			continue
		if qid == "q_exterminate":
			aq["mission_run"]["current_tile"] = 3
			aq["mission_run"]["score"] = 84
		else:
			var clears: int = 1 if qid == "q_herb" else gs.call("mission_max_clears")
			aq["clear_count"] = clears
			aq["status"] = "completed"
			aq["mission_run"] = gs.call("_build_mission_run", aq, clears)
		gs.call("_write_active_quest", aq)


func _shot(tag: String, village: String) -> void:
	root.set_meta("village_town_id", village)
	root.set_meta("facility_id", "quest")
	change_scene_to_file("res://scenes/facilities/facility.tscn")
	for _i in 20:
		await process_frame
	var host: Control = current_scene.get("_main_host")
	if host == null:
		_problem(tag, "facility screen did not build")
		return
	var area := host.get_global_rect().grow(0.5)
	var cards := current_scene.find_children("QuestCard_*", "", true, false)
	if cards.size() != 4:
		_problem(tag, "cards=%d" % cards.size())
	for card in cards:
		if not area.encloses((card as Control).get_global_rect()):
			_problem(tag, "%s outside panel" % card.name)
		for n in card.find_children("*", "Label", true, false):
			if not (card as Control).get_global_rect().encloses((n as Control).get_global_rect()):
				_problem(tag, "label cut: %s" % (n as Label).text)
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])


func _problem(tag: String, what: String) -> void:
	_bad += 1
	printerr("OVERFLOW ", tag, " ", what)
