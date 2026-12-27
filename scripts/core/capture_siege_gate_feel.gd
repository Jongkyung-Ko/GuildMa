extends SceneTree

## Closed-gate melee on the door, character-sized bolts, defenders shooting attackers.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_gate_feel.gd

const OUT := "/opt/cursor/artifacts/siege-gate-feel"
const REVIEW := "res://docs/reviews/siege-gate-feel/captures"
const FighterScript := preload("res://scripts/ui/siege_fighter.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")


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
	gs.add_item("siege_tower", 2)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	var actors: Node = scene.get("_actors")
	if battle != null:
		battle.lord_gate = "서문"
		print("auto_deploy ", battle.auto_deploy())
	if scene.has_method("_camera_center_on"):
		scene.call("_camera_center_on", Zones.gate_center("서문"))
	scene.set("_zoom", 2.15)
	if scene.has_method("_apply_camera"):
		scene.call("_apply_camera")
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	if field != null:
		field.fighting = true
		field.commands["서문"] = "공격"
		if field.has_method("sync"):
			field.sync()
	await process_frame
	_place_attackers_on_door(field)
	await process_frame
	await create_timer(0.25).timeout
	_snap("gate_01_melee_at_door")

	if field != null and actors != null:
		var archer = _make_ranged(field, actors, "archer", Zones.door_front("서문") + Vector2(-70, 50))
		var mage = _make_ranged(field, actors, "mage", Zones.door_front("서문") + Vector2(-70, -50))
		archer._face_pos(Zones.gate_center("서문"))
		mage._face_pos(Zones.gate_center("서문"))
		archer._hitting_gate = true
		archer._pending_damage = 12.0
		archer._damage_applied = false
		archer._apply_pending_damage()
		mage._hitting_gate = true
		mage._pending_damage = 14.0
		mage._damage_applied = false
		mage._apply_pending_damage()
		await create_timer(0.14).timeout
	_snap("gate_02_character_sized_bolts")

	if field != null and actors != null:
		for c in actors.get_children():
			if c is CombatProjectile:
				c.queue_free()
		var tank = _make_ranged(field, actors, "tank", Zones.door_front("서문") + Vector2(8, 18))
		tank.job = "tank"
		tank.sub_job = ""
		tank._hitting_gate = true
		var def_mage = _make_ranged(field, actors, "def_mage", Zones.clamp_point(Zones.door_front("서문") + Vector2(160, 0), Zones.allowed("서문", "def", true, false)))
		def_mage.siege_side = "def"
		def_mage.job = "mage"
		def_mage._face_pos(tank.position)
		def_mage._pending_target = tank
		def_mage._pending_damage = 16.0
		def_mage._damage_applied = false
		def_mage._apply_pending_damage()
		await create_timer(0.16).timeout
	_snap("gate_03_defenders_shoot_attackers")

	print("=== capture_siege_gate_feel wrote %s ===" % OUT)
	quit(0)


func _place_attackers_on_door(field) -> void:
	if field == null:
		return
	var i := 0
	for f in field.fighters.values():
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if str(f.siege_side) != "atk" and str(f.siege_side) != "lord":
			continue
		if str(f.gate_id) != "서문":
			continue
		f.gate_id = "서문"
		var spot: Vector2 = f._door_approach(Zones.door_front("서문"))
		if f.has_method("appear_at"):
			f.appear_at(spot)
		else:
			f.position = spot
		if f.has_method("_face_pos"):
			f._face_pos(Zones.gate_center("서문"))
		i += 1
	print("placed ", i, " attackers on the west door")


func _make_ranged(field, actors: Node, kind: String, pos: Vector2):
	var f = FighterScript.new()
	f.name = "Cap_%s" % kind
	f.gate_id = "서문"
	f.siege_side = "atk"
	f.field = field
	var is_mage := kind.ends_with("mage")
	var member := {
		"id": "cap_%s" % kind,
		"name": "마법사" if is_mage else ("탱커" if kind == "tank" else "궁수"),
		"job": "mage" if is_mage else ("tank" if kind == "tank" else "dps"),
		"sub_job": "" if is_mage or kind == "tank" else "archer",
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
	if f.has_method("_face_pos"):
		f._face_pos(Zones.gate_center("서문"))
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
