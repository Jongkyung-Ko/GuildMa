extends SceneTree

## Checks cached targeting, reusable member cards, and offscreen visual updates.
## DISPLAY=:1 godot4 --path . --display-driver x11 --audio-driver Dummy -s res://scripts/core/validate_siege_performance.gd

const Zones := preload("res://scripts/ui/siege_zones.gd")
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(12345)
	var win := root.get_window()
	win.size = Vector2i(1366, 768)
	win.content_scale_size = Vector2i(1366, 768)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.3).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	battle.auto_deploy()
	var template: Dictionary = {}
	for gate in battle.GATES:
		if not battle.attackers[gate].is_empty():
			template = battle.attackers[gate][0]
			break
	if not template.is_empty():
		for gate in battle.GATES:
			var i := 0
			while battle.attackers[gate].size() < 10:
				var extra: Dictionary = template.duplicate(true)
				extra["uid"] = "bench_%s_%d" % [gate, i]
				extra["source_id"] = extra["uid"]
				battle.attackers[gate].append(extra)
				i += 1
	field.sync()
	for f in field.fighters.values():
		if is_instance_valid(f):
			f.hp = 99999.0
			f.hp_max = 99999.0
	battle.lord["hp"] = 99999.0
	battle.lord["max_hp"] = 99999.0
	scene.call("_begin_combat")
	scene.set("_zoom", 0.42)
	scene.call("_camera_center_on", Vector2(2154, 1500))
	var attacker = null
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead and str(f.siege_side) == "atk" and str(f.gate_id) == "중문":
			attacker = f
			break
	_check(attacker != null, "attacker exists")
	attacker._assist_focus = null
	attacker._last_attacker = null
	field._threats.clear()
	attacker._foe_searched = false
	_check(attacker._pick_foe() == null, "closed gate prevents attacking defenders")

	battle.gate_hp["중문"] = 0.0
	field.call("_refresh_door", "중문")
	var defender = null
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead and str(f.siege_side) == "def" and str(f.gate_id) == "중문":
			defender = f
			break
	attacker.position = Zones.TOWER_CENTER + Vector2(0, 250)
	defender.position = attacker.position + Vector2(80, 0)
	field._peers_physics = -1
	var target = attacker._pick_foe()
	_check(target != null, "gate breach immediately enables target search")
	_check(attacker._foe_timer >= 0.15 and attacker._foe_timer <= 0.25, "target refresh interval is within 0.15-0.25 seconds")
	var peers1: Array = field.combat_peers(attacker)
	var peers2: Array = field.combat_peers(defender)
	_check(is_same(peers1, peers2), "same-lane fighters share candidate list")
	if target != null:
		_check(attacker._pick_foe() == target, "living target is retained")
		target.is_dead = true
		var replacement = attacker._pick_foe()
		_check(replacement != null and replacement != target, "dead target is replaced immediately")
		target.is_dead = false

	field.sync()
	scene.call("_refresh_panels")
	var panels = scene.get("_side_panels")
	var grid: GridContainer = panels._member_grid
	_check(grid.get_child_count() > 0, "member cards exist")
	var ids: Array = []
	for c in grid.get_children():
		ids.append(c.get_instance_id())
	var unit: Dictionary = battle.attackers["중문"][0]
	unit["hp"] = float(unit.get("hp", 100)) - 10.0
	scene.call("_push_members_if_needed")
	var ids_after: Array = []
	for c in grid.get_children():
		ids_after.append(c.get_instance_id())
	_check(ids == ids_after, "health changes reuse existing member cards")
	var matched := false
	for i in mini(panels.members.size(), grid.get_child_count()):
		var m: Dictionary = panels.members[i]
		if str(m.name) == str(unit.get("name", "")) and int(m.hp) == int(unit.hp):
			var bar := grid.get_child(i).find_child("HpBar", true, false).get_node("Bar") as ProgressBar
			var expected := float(m.hp) / maxf(float(m.max_hp), float(m.hp)) * 100.0
			matched = is_equal_approx(bar.value, expected)
			break
	_check(matched, "existing member card displays updated health")

	scene.set("_panel_elapsed", 0.0)
	scene.call("_move_lord", "서문")
	_check(str(panels._lord_gate_shown) == "서문", "moving lord updates panels immediately")

	field.view_rect = Rect2(-5000, -5000, 500, 500)
	attacker._play_anim("idle", true)
	field.update_offscreen_visuals()
	_check(attacker._offscreen_visuals, "offscreen fighter is detected")
	_check(attacker._party_sparkles == null or not attacker._party_sparkles.visible, "offscreen buff sparkles are hidden")
	if attacker._sprite != null and str(attacker._sprite.animation) == "idle":
		_check(not attacker._sprite.is_playing(), "offscreen idle animation is paused")
	var hp_before: float = defender.hp
	defender.take_damage(20.0, attacker)
	_check(float(defender.hp) < hp_before, "offscreen fighters still take combat damage")
	attacker._play_anim("attack", true)
	if attacker._sprite != null and attacker._sprite.sprite_frames.has_animation("attack"):
		_check(attacker._sprite.is_playing(), "offscreen attack animation continues for combat timing")
	attacker._play_anim("idle", true)
	field.view_rect = Rect2(attacker.position - Vector2(300, 300), Vector2(600, 600))
	field.update_offscreen_visuals()
	_check(not attacker._offscreen_visuals, "fighter returns to visible state")
	if attacker._sprite != null and str(attacker._sprite.animation) == "idle":
		_check(attacker._sprite.is_playing(), "visible idle animation resumes")

	print("=== validate_siege_performance done fails=%d ===" % failures)
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)
