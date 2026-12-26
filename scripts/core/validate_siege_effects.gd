extends SceneTree

## Checks pooled siege effects, incremental synchronization, reserves, and performance settings.
## SIEGE_EFFECTS_CAPTURE=1 saves full-screen landscape captures.

const Zones := preload("res://scripts/ui/siege_zones.gd")
var failures := 0
var out_dir := "/opt/cursor/artifacts/siege-performance"


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	if ok:
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)


func capture(name: String, sz: Vector2i) -> void:
	if OS.get_environment("SIEGE_EFFECTS_CAPTURE") != "1":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := "%s/%s_%dx%d.png" % [out_dir, name, sz.x, sz.y]
	root.get_texture().get_image().save_png(path)
	print("WROTE ", path)


func _run() -> void:
	seed(12345)
	var config := "user://siege_display.cfg"
	var had_config := FileAccess.file_exists(config)
	var previous := FileAccess.get_file_as_bytes(config) if had_config else PackedByteArray()
	if had_config:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config))
	for sz in [Vector2i(1366, 768), Vector2i(844, 390)]:
		await run_size(sz)
	if had_config:
		var file := FileAccess.open(config, FileAccess.WRITE)
		file.store_buffer(previous)
		file.close()
	elif FileAccess.file_exists(config):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config))
	print("=== validate_siege_effects done fails=%d ===" % failures)
	quit(0 if failures == 0 else 1)


func run_size(sz: Vector2i) -> void:
	var win := root.get_window()
	win.size = sz
	win.content_scale_size = sz
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	battle.auto_deploy()
	field.sync()
	scene.call("_begin_combat")
	field.set_performance_mode("off")
	field.set_overhead_display(false, false)
	await process_frame
	scene.set_process(false)
	field.set_physics_process(false)
	for f in field.fighters.values():
		f.set_physics_process(false)
		f.hp = 5000.0
		f.hp_max = 5000.0

	var fx = field.effects
	fx.clear()
	var defender = null
	for f in field.fighters.values():
		if str(f.siege_side) == "def" and str(f.gate_id) == "서문":
			defender = f
			break
	scene.set("_zoom", 0.85)
	scene.call("_camera_center_on", defender.position)
	field.view_rect = Rect2(scene.get("_cam"), Vector2(936, 746) / 0.85)

	var hp: float = defender.hp
	defender.take_damage(20.0)
	defender.take_damage(20.0)
	check(is_equal_approx(hp - float(defender.hp), 20.0 * float(defender._damage_taken_mult)), "merging numbers preserves actual damage")
	check(fx.active_numbers.size() == 1, "rapid hits on one fighter share a damage number")
	if fx.active_numbers.size() == 1:
		check(fx.active_numbers[0]._text == str(fx.active_numbers[0].siege_amount), "merged number displays its total")
	defender.receive_heal(10.0)
	check(fx.active_numbers.size() == 2, "healing remains separate from damage")

	var saved_view: Rect2 = field.view_rect
	field.view_rect = Rect2(-10000, -10000, 500, 500)
	hp = defender.hp
	defender.take_damage(20.0)
	defender._spawn_skill_fx(defender, "hit")
	defender._spawn_melee_vfx(defender)
	check(float(defender.hp) < hp, "offscreen fighter still receives damage")
	check(fx.active_numbers.size() == 2 and fx.active_effects.is_empty(), "offscreen numbers and effects are skipped")
	field.view_rect = saved_view

	var units: Array = field.fighters.values()
	for i in 80:
		var f = units[i % units.size()]
		fx.show_number(f, defender.global_position, 10 + i, "damage")
		fx.show_effect("hit", defender.global_position)
	check(fx.active_numbers.size() <= fx.number_limit(), "visible damage numbers are limited")
	check(fx.active_effects.size() <= fx.effect_limit(), "visible effects are limited")
	var crit = fx.show_number(defender, defender.global_position, 99, "crit")
	check(crit != null, "critical damage remains visible when the normal limit is reached")

	field.set_performance_mode("on")
	check(fx.active_numbers.size() <= 16 and fx.active_effects.size() <= 16, "performance mode trims existing effects")
	fx.clear()
	var first = fx.show_number(defender, defender.global_position, 12, "damage")
	var first_id: int = first.get_instance_id()
	fx.show_heal(defender.global_position, defender.global_position + Vector2(20, 0))
	field.set_performance_mode("off")
	fx.show_heal(defender.global_position, defender.global_position + Vector2(20, 0))
	await create_timer(1.2).timeout
	check(fx.active_numbers.is_empty(), "damage numbers expire")
	check(fx.active_effects.is_empty(), "animated and healing effects expire")
	var reused = fx.show_number(defender, defender.global_position, 15, "damage")
	check(reused != null and reused.get_instance_id() == first_id and reused._life == 0.0 and reused._text == "15", "expired damage number is reused and reset")

	## Synchronization detects roster changes without waiting for the periodic copy.
	field.sync()
	var unit: Dictionary = battle.defenders["서문"][0]
	var synced_hp := float(unit["hp"])
	var synced_fighter = field.fighters[str(unit["uid"])]
	synced_fighter.hp -= 3.0
	field.sync_frame(0.016)
	check(is_equal_approx(float(unit["hp"]), synced_hp), "unchanged roster defers health copying")
	field.sync_frame(0.1)
	check(is_equal_approx(float(unit["hp"]), float(synced_fighter.hp)), "periodic synchronization copies health")

	var extra: Dictionary = unit.duplicate(true)
	extra["uid"] = "test_new_defender"
	battle.defenders["서문"].append(extra)
	field.sync_frame(0.016)
	check(field.fighters.has("test_new_defender"), "new unit appears on the next frame")
	battle.defenders["서문"].erase(extra)
	battle.defenders["동문"].append(extra)
	field.sync_frame(0.016)
	check(str(field.fighters["test_new_defender"].gate_id) == "동문", "moved unit changes gate on the next frame")
	battle.defenders["동문"].erase(extra)
	field.sync_frame(0.016)
	check(not field.fighters.has("test_new_defender"), "removed unit disappears on the next frame")

	var attacker = null
	for f in field.fighters.values():
		if str(f.siege_side) == "atk":
			attacker = f
			break
	var attacker_unit: Dictionary = {}
	for gate in battle.GATES:
		for u in battle.attackers[gate]:
			if field.fighters.get(str(u.get("uid", ""))) == attacker:
				attacker_unit = u
	attacker.hp = 0.0
	attacker._die()
	field.sync_frame(0.016)
	check(not attacker_unit.is_empty() and is_zero_approx(float(attacker_unit["hp"])), "death synchronizes immediately")
	check(battle.is_incapacitated(str(attacker_unit.get("source_id", ""))), "dead attacker is marked incapacitated immediately")

	## Separation runs at 30 Hz and still opens a gap between stacked fighters.
	var pair: Array = []
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead and str(f.gate_id) == "서문" and str(f.siege_side) == "def":
			pair.append(f)
			if pair.size() == 2:
				break
	var all_fighters: Dictionary = field.fighters
	field.fighters = {"a": pair[0], "b": pair[1]}
	field._invalidate_gate_cache()
	pair[0].position = Zones.slot(Zones.of("서문").inside, 0)
	pair[1].position = pair[0].position
	var start: Vector2 = pair[0].position
	field._separation_elapsed = 0.0
	field._physics_process(1.0 / 60.0)
	check(pair[0].position == start, "separation waits for its half-rate interval")
	field._physics_process(1.0 / 60.0)
	check(pair[0].position != start, "separation runs on the second physics tick")
	for i in 120:
		field._physics_process(1.0 / 60.0)
	check(pair[0].position.distance_to(pair[1].position) >= 70.0, "stacked fighters separate over time")
	field.fighters = all_fighters
	field._invalidate_gate_cache()

	## Tower reserves enter in small batches.
	battle.gate_hp["서문"] = 0.0
	field._refresh_door("서문")
	battle.tower_hp = float(battle.TOWER_HP_MAX) * 0.8
	var reserve_template: Dictionary = battle.defenders["서문"][0].get("source", {})
	battle.occupying_reserves.clear()
	for i in 5:
		battle.occupying_reserves.append(reserve_template.duplicate(true))
	field.stagger_reserves = true
	field.tick_tower_support(0.1)
	check(battle.occupying_reserves.size() == 3, "only two tower reserves enter in one frame")
	field.tick_tower_support(0.1)
	check(battle.occupying_reserves.size() == 3, "repeated calls in the same frame respect the reserve limit")
	for i in 3:
		await process_frame
		field.tick_tower_support(0.1)
	check(battle.occupying_reserves.is_empty(), "all tower reserves eventually enter")

	field.set_performance_mode("auto")
	for i in 60:
		field.sample_performance(0.05)
	check(field.reduced_effects, "automatic performance mode activates during slow frames")
	for i in 400:
		field.sample_performance(1.0 / 60.0)
	check(not field.reduced_effects, "automatic performance mode restores effects after recovery")

	## Capture the breached gate and a crowded tower with full and reduced effects.
	fx.clear()
	field.set_overhead_display(true, true)
	scene.set("_zoom", 0.85)
	scene.call("_camera_center_on", Zones.gate_center("서문") + Vector2(0, -100))
	field.view_rect = Rect2(scene.get("_cam"), Vector2(936, 746) / 0.85)
	field.update_offscreen_visuals()
	field.layout_nameplates()
	await process_frame
	await capture("breach", sz)

	var index := 0
	for f in field.fighters.values():
		if not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) != "def":
			f.gate_id = "서문"
		else:
			f.supporting_tower = true
		var angle := TAU * float(index) / float(maxi(1, field.fighters.size()))
		var spot: Vector2 = Zones.clamp_point(Zones.TOWER_CENTER + Vector2(cos(angle), sin(angle)) * (240.0 + float(index % 3) * 55.0), [Zones.TOWER_RECT])
		f.position = spot
		f.home = spot
		index += 1
	field._invalidate_gate_cache()
	scene.set("_zoom", 0.85)
	scene.call("_camera_center_on", Zones.TOWER_CENTER)
	field.view_rect = Rect2(scene.get("_cam"), Vector2(936, 746) / 0.85)
	field.update_offscreen_visuals()
	field.layout_nameplates()

	for mode in ["off", "on"]:
		fx.clear()
		field.set_performance_mode(mode)
		field.set_overhead_display(mode == "off", mode == "off")
		for f in field.fighters.values():
			if is_instance_valid(f) and not f.is_dead:
				fx.show_number(f, f.global_position, 24, "damage")
				fx.show_effect("hit", f.global_position + Vector2(0, -16))
		await capture("tower_normal" if mode == "off" else "tower_performance", sz)

	fx.clear()
	scene.call("_open_siege_menu")
	await process_frame
	await process_frame
	var auto_button := scene.find_child("Performance_auto", true, false) as Button
	check(auto_button != null, "siege settings contain performance mode")
	if auto_button != null:
		auto_button.pressed.emit()
		await process_frame
		await process_frame
		check(field.performance_mode == "auto", "performance setting changes the mode")
		var cfg := ConfigFile.new()
		cfg.load("user://siege_display.cfg")
		check(str(cfg.get_value("display", "performance_mode", "")) == "auto", "performance setting is saved")
		check(not bool(cfg.get_value("display", "nameplates", true)), "saving performance setting preserves overhead settings")
	await capture("settings", sz)
	scene.call("_close_siege_menu")
	scene.queue_free()
	await process_frame
	await process_frame
