extends SceneTree

## Tower arrows, archer/mage structure shots, hit dust, destroy smoke.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_tower_fx.gd

const OUT := "/opt/cursor/artifacts/siege-tower-fx"
const REVIEW := "res://docs/reviews/siege-tower-fx/captures"

const FighterScript := preload("res://scripts/ui/siege_fighter.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REVIEW))
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.gold = 99999
	gs.add_item("siege_tower", 4)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.4).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle != null:
		battle.lord_gate = "중문"
		if scene.has_method("_camera_center_on") and battle.get("ANCHOR") != null:
			scene.call("_camera_center_on", battle.ANCHOR["중문"])
		scene.set("_zoom", 1.35)
		if scene.has_method("_apply_camera"):
			scene.call("_apply_camera")
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.25).timeout
	if field != null:
		field.fighting = true
		field.commands["중문"] = "공격"

	var dep: Dictionary = field.use_bag_item("siege_tower")
	print("deploy siege_tower -> ", dep)
	await process_frame
	var eng = _latest_engine(field)
	if eng != null:
		scene.call("_camera_center_on", eng.position)
		scene.call("_apply_camera")
	await process_frame
	_snap("tower_01_idle")

	if eng != null:
		eng._fire()
	var waited := 0.0
	while waited < 0.38:
		await create_timer(0.05).timeout
		waited += 0.05
	_snap("tower_02_arrows")
	await create_timer(0.7).timeout

	var tower_pos: Vector2 = eng.position if eng != null and is_instance_valid(eng) else Vector2(2145, 2300)
	var archer = _make_ranged(field, scene.get("_actors"), "archer", tower_pos + Vector2(110, 120))
	var mage = _make_ranged(field, scene.get("_actors"), "mage", tower_pos + Vector2(-110, 120))
	archer._hitting_gate = true
	archer._pending_damage = 12.0
	archer._damage_applied = false
	archer._apply_pending_damage()
	mage._hitting_gate = true
	mage._pending_damage = 14.0
	mage._damage_applied = false
	mage._apply_pending_damage()
	await create_timer(0.18).timeout
	_snap("tower_03_unit_shots")
	await create_timer(0.85).timeout

	var actors: Node = scene.get("_actors")
	if eng != null and is_instance_valid(eng):
		eng.tick_left = 999.0
		eng.shots_left = 0
	if actors != null:
		for c in actors.get_children():
			if c is CombatProjectile:
				c.queue_free()
			elif c is Sprite2D and c.get_script() == null and eng != null and c != eng._sprite:
				c.queue_free()
	await process_frame
	await process_frame
	if eng != null and is_instance_valid(eng):
		eng.take_damage(80.0, archer, {"ranged": true})
	await create_timer(0.2).timeout
	_snap("tower_04_hit_dust")

	if eng != null and is_instance_valid(eng):
		eng.take_damage(float(eng.hp) + 20.0, mage, {"magic": true})
	await process_frame
	await create_timer(0.22).timeout
	_snap("tower_05_destroy_smoke")
	await create_timer(0.85).timeout
	_snap("tower_06_after_destroy")

	print("=== capture_siege_tower_fx done ===")
	quit(0)


func _latest_engine(field):
	if field == null:
		return null
	var engines: Array = field.active_engines()
	if engines.is_empty():
		return null
	return engines[engines.size() - 1]


func _make_ranged(field, actors: Node, kind: String, pos: Vector2):
	var f = FighterScript.new()
	f.name = "Cap_%s" % kind
	f.gate_id = "중문"
	f.siege_side = "atk"
	f.field = field
	var is_mage := kind == "mage"
	var member := {
		"id": "cap_%s" % kind,
		"name": "마법사" if is_mage else "궁수",
		"job": "mage" if is_mage else "dps",
		"sub_job": "" if is_mage else "archer",
		"level": 8,
		"sprite_dir": "res://assets/sprites/characters/motion_drafts/mage_nia" if is_mage else "res://assets/sprites/characters/motion_drafts/dps_soren",
	}
	actors.add_child(f)
	if f.has_method("bind_manager"):
		f.bind_manager(field)
	f.setup_from_member(member, {})
	if f.has_method("mark_identity"):
		f.mark_identity("테스트")
	f.appear_at(pos)
	var Zones := preload("res://scripts/ui/siege_zones.gd")
	if f.has_method("_face_pos"):
		f._face_pos(Zones.gate_center("중문"))
	return f


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("null capture ", name)
		return
	var art := "%s/%s.png" % [OUT, name]
	img.save_png(art)
	var review := ProjectSettings.globalize_path("%s/%s.png" % [REVIEW, name])
	img.save_png(review)
	print("saved ", art)
