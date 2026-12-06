extends SceneTree

## Hunt size audit. A live fight with a mixed lead/bench party, then every ally
## (5 leads + 12 bench) on one field, idle and mid-cast, so body heights can be compared
## side by side. Also prints each actor's drawn height.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_hunt_character_size.gd

const OUT := "res://artifacts/hunt_character_size"
const SIZES := [
	Vector2i(844, 390),
	Vector2i(1366, 768),
]
const LORD_SCRIPT := preload("res://scripts/combat/player_lord_actor.gd")
const ALLY_SCRIPT := preload("res://scripts/combat/party_member_actor.gd")
const JOBS := ["tank", "dps", "healer", "mage"]
const CAST_FRAME := 7
## Leads next to bench members of very different source heights.
const LIVE_PARTY := ["m_lord", "m_tank", "m_nera", "m_mira", "m_quill"]
const LIVE_SHOTS := 3

var _combat: Node
var _host: Node
var _spawned: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	for m in gs.members:
		m["in_party"] = LIVE_PARTY.has(str(m.get("id", "")))
	_combat = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(_combat)
	for _i in 12:
		await process_frame
	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		for n in LIVE_SHOTS:
			await create_timer(0.45).timeout
			await _shot("live_mixed_%dx%d_%d" % [size.x, size.y, n + 1], abs_out)
	_combat.phase = _combat.Phase.PAUSED
	# Let damage numbers and bolts from the live fight finish before the still sheets.
	await create_timer(1.5).timeout
	var allies: Array = _combat.call("get_allies")
	_host = (allies[0] as Node).get_parent()
	for a in allies:
		a.set_physics_process(false)
		a.visible = false
	for e in _combat.call("get_enemies"):
		e.set_physics_process(false)
		e.visible = false
	var members: Array = gs.members
	var by_job := {}
	for m in members:
		var j := str(m.get("job", ""))
		if not by_job.has(j):
			by_job[j] = []
		(by_job[j] as Array).append(m)

	_print_heights(members)

	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		await process_frame
		await process_frame
		var view := _field_rect()
		print("field %dx%d world rect %s" % [size.x, size.y, view])

		# Everyone idle on two rows.
		var per_row := 9
		var gap := view.size.x / float(per_row + 1)
		for i in members.size():
			var col := i % per_row
			var row := i / per_row
			var pos := Vector2(
				view.position.x + gap * (col + 1),
				view.position.y + view.size.y * (0.46 + 0.36 * row)
			)
			_spawn(members[i], pos, "")
		await _shot("lineup_idle_%dx%d" % [size.x, size.y], abs_out)
		_clear()

		# One sheet per job: columns are the members, rows are idle and the three casts.
		for job in JOBS:
			var group: Array = by_job.get(job, [])
			var kit: Array = SkillCatalog.job_kit(job)
			_cast_grid(group, kit, view)
			await _shot("casts_%s_%dx%d" % [job, size.x, size.y], abs_out)
			_clear()
		_cast_grid(by_job.get("lord", []), SkillCatalog.job_kit("lord"), view)
		await _shot("casts_lord_%dx%d" % [size.x, size.y], abs_out)
		_clear()
	print("=== HUNT CHARACTER SIZE CAPTURE DONE → %s ===" % abs_out)
	quit(0)


func _cast_grid(group: Array, kit: Array, view: Rect2) -> void:
	var rows := kit.size() + 1
	var col_gap := view.size.x / float(group.size() + 1)
	for c in group.size():
		for r in rows:
			var pos := Vector2(
				view.position.x + col_gap * (c + 0.75),
				view.position.y + view.size.y * (0.30 + 0.68 * float(r) / float(rows - 1))
			)
			_spawn(group[c], pos, "" if r == 0 else str(kit[r - 1]))


func _spawn(member: Dictionary, pos: Vector2, skill_id: String) -> void:
	var actor: CombatCharacter
	if str(member.get("job", "")) == "lord":
		actor = LORD_SCRIPT.new()
	else:
		actor = ALLY_SCRIPT.new()
	_host.add_child(actor)
	actor.bind_manager(_combat)
	actor.setup_from_member(member, {})
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.global_position = pos
	if actor._sprite:
		actor._sprite.stop()
		actor._sprite.animation = &"idle"
		actor._sprite.frame = 0
	if skill_id != "":
		if actor.call("_begin_skill_cast", skill_id):
			var cast: AnimatedSprite2D = actor.get("_skill_cast")
			var n := cast.sprite_frames.get_frame_count(&"play")
			# Same picture whether or not the hunt trims the intro frames.
			cast.frame = clampi(CAST_FRAME - (12 - n), 0, n - 1)
			cast.pause()
		else:
			printerr("no cast for %s %s" % [member.get("id", ""), skill_id])
	_spawned.append(actor)


func _clear() -> void:
	for a in _spawned:
		if is_instance_valid(a):
			a.queue_free()
	_spawned.clear()


func _field_rect() -> Rect2:
	## World rect of the playfield that the HUD leaves uncovered.
	var vp := get_root().get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	var size := vp.get_visible_rect().size
	var top_left := inv * Vector2(size.x * 0.10, size.y * 0.12)
	var bottom_right := inv * Vector2(size.x * 0.79, size.y * 0.82)
	return Rect2(top_left, bottom_right - top_left)


func _print_heights(members: Array) -> void:
	## Drawn height in world px: opaque rows of the idle frame × the actor's scale.
	print("--- idle body height (world px) ---")
	var lo := 1e9
	var hi := 0.0
	for m in members:
		var actor: CombatCharacter = ALLY_SCRIPT.new()
		_host.add_child(actor)
		actor.setup_from_member(m, {})
		actor.set_physics_process(false)
		var tex := actor._sprite.sprite_frames.get_frame_texture(&"idle", 0)
		var used := tex.get_image().get_used_rect()
		var scale_y := absf(actor._visual_root.scale.y)
		var tall := float(used.size.y) * scale_y
		var foot := (float(used.end.y) - actor._sprite_pivot.y) * scale_y
		lo = minf(lo, tall)
		hi = maxf(hi, tall)
		print("  %-10s %-8s scale %.3f height %5.1f foot_err %+.1f" % [
			str(m.get("id", "")), str(m.get("job", "")), scale_y, tall, foot
		])
		actor.queue_free()
	print("  min %.1f max %.1f ratio %.2f" % [lo, hi, hi / lo])


func _shot(name: String, abs_out: String) -> void:
	for _i in 3:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	if img == null:
		printerr("null capture %s" % name)
		return
	var path := "%s/%s.png" % [abs_out, name]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())
