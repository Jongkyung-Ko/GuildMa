extends SceneTree

## Shared elf/orc look-kit combat lineups at landscape sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_look_kit_combat.gd

const OUT := "/opt/cursor/artifacts/look-kit-combat"
const SIZES := [Vector2i(844, 390), Vector2i(1366, 768)]
const PARTIES := [
	{"tag": "elf_a", "race": "elf", "looks": ["elf_lord_crown", "elf_tank_heavy", "elf_dps_blade", "elf_healer_light", "elf_mage_adept"]},
	{"tag": "elf_b", "race": "elf", "looks": ["elf_lord_fur", "elf_tank_guard", "elf_healer_elder", "elf_mage_elder"]},
	{"tag": "orc_a", "race": "orc", "looks": ["orc_lord_crown", "orc_tank_heavy", "orc_dps_blade", "orc_healer_light", "orc_mage_adept"]},
	{"tag": "orc_b", "race": "orc", "looks": ["orc_lord_fur", "orc_tank_guard", "orc_healer_elder", "orc_mage_elder"]},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== LOOK KIT COMBAT CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	var gs: Node = root.get_node("/root/GameState")
	for party in PARTIES:
		gs.call("new_game")
		_install_party(gs, str(party["race"]), party["looks"])
		var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
		root.add_child(combat)
		for _i in 16:
			await process_frame
		combat.phase = combat.Phase.PAUSED
		var allies: Array = combat.call("get_allies")
		var drawn: PackedStringArray = PackedStringArray()
		for a in allies:
			a.set_physics_process(false)
			a.set_process(false)
			a.visible = true
			if a.has_method("_end_skill_cast"):
				a.call("_end_skill_cast")
			if a._sprite:
				a._sprite.visible = true
				a._sprite.modulate = Color(1, 1, 1, 1)
				a.call("_play_anim", "idle", true)
				a._sprite.frame = 0
				a._sprite.pause()
			drawn.append("%s:%s" % [str(a.member_id), str(a.sprite_dir)])
		print(party["tag"], " ", ", ".join(drawn))
		var enemies: Array = combat.call("get_enemies")
		for e in enemies:
			e.set_physics_process(false)
		var view := _field_rect()
		var n_all := allies.size()
		for i in n_all:
			var ally: Node2D = allies[i]
			ally.global_position = Vector2(
				view.position.x + view.size.x * (0.10 + 0.55 * float(i) / maxf(1.0, float(n_all - 1))),
				view.position.y + view.size.y * 0.48
			)
		for i in enemies.size():
			var foe: Node2D = enemies[i]
			foe.global_position = Vector2(
				view.position.x + view.size.x * (0.72 + 0.18 * float(i) / maxf(1.0, float(enemies.size() - 1))),
				view.position.y + view.size.y * 0.62
			)
		for size in SIZES:
			DisplayServer.window_set_size(size)
			get_root().size = size
			for a in allies:
				if a.has_method("_end_skill_cast"):
					a.call("_end_skill_cast")
				if a._sprite:
					a._sprite.visible = true
					a.call("_play_anim", "idle", true)
					a._sprite.frame = 0
					a._sprite.pause()
			await process_frame
			await process_frame
			await create_timer(0.2).timeout
			await _shot("%s_%dx%d" % [str(party["tag"]), size.x, size.y])
		combat.queue_free()
		await process_frame
	print("=== LOOK KIT COMBAT CAPTURE DONE ===")
	quit(0)


func _install_party(gs: Node, race: String, looks: Array) -> void:
	var castles: Array = ["lunasil", "arcadia", "sylphid"] if race == "elf" else ["gromgar", "kargash", "mordum"]
	var pool: Array = []
	for castle in castles:
		var guild: Dictionary = gs.call("get_occupying_guild", str(castle))
		var lord: Variant = guild.get("lord", {})
		if typeof(lord) == TYPE_DICTIONARY:
			pool.append(lord)
		for raw in guild.get("members", []):
			if typeof(raw) == TYPE_DICTIONARY:
				pool.append(raw)
	var chosen: Array = []
	for look in looks:
		var found := false
		for row in pool:
			var m: Dictionary = row
			if str(m.get("look_id", "")) != str(look):
				continue
			var copy: Dictionary = m.duplicate(true)
			copy["in_party"] = true
			chosen.append(copy)
			found = true
			break
		if not found:
			push_error("missing look %s for %s" % [str(look), race])
	for m in gs.members:
		m["in_party"] = false
	gs.members = chosen
	gs.combat_exp_context = {}


func _field_rect() -> Rect2:
	var vp := get_root().get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	var size := vp.get_visible_rect().size
	var top_left := inv * Vector2(size.x * 0.08, size.y * 0.16)
	var bottom_right := inv * Vector2(size.x * 0.92, size.y * 0.86)
	return Rect2(top_left, bottom_right - top_left)


func _shot(name: String) -> void:
	for _i in 3:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	if img == null:
		printerr("null capture %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())
