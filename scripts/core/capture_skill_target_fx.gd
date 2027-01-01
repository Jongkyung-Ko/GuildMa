extends SceneTree

## Hunt captures of the marks a skill leaves on its target, one full screen per skill.
## DISPLAY=:1 godot4 --path . --display-driver x11 --fixed-fps 60 -s res://scripts/core/capture_skill_target_fx.gd

const OUT := "res://docs/reviews/skill-target-fx/captures"
## [file, job, skill, [frames after the cast]]
const SHOTS := [
	["heal", "healer", "SK_HLR_001", [26]],
	["blessing", "healer", "SK_HLR_002", [26]],
	["shield", "healer", "SK_HLR_003", [60]],
	["attack_up", "lord", "SK_LRD_001", [28]],
	["defense_up", "lord", "SK_LRD_002", [22]],
	["taunt", "tank", "SK_TNK_002", [8, 110]],
	["strike", "dps", "SK_DPS_003", [-5]],
	["arcane", "mage", "SK_MAG_001", [-8]],
	["fire", "mage", "SK_MAG_002", [-12]],
	["ice", "mage", "SK_MAG_003", [-8, 90]],
]
const ALLY_SPOTS := {"lord": Vector2(500, 330), "tank": Vector2(590, 400), "dps": Vector2(620, 320), "healer": Vector2(400, 400), "mage": Vector2(470, 470)}
const FOE_SPOTS := [Vector2(690, 350), Vector2(700, 430), Vector2(760, 390), Vector2(780, 320), Vector2(800, 460), Vector2(850, 380), Vector2(860, 430)]

var _combat: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel") and current_scene.get_enemies().size() >= 3:
			break
	_combat = current_scene
	for shot in SHOTS:
		await _shoot(shot)
	await _shoot_boss()
	quit(0)


func _shoot_boss() -> void:
	## A taunted boss, and a party its skill slowed.
	current_scene.queue_free()
	await process_frame
	for key in ["hunt_id", "dungeon_id", "special_encounter_id", "mission_quest_id"]:
		root.set_meta(key, "")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("castle_id", "eldria")
	root.set_meta("siege_boss_id", "gorgon")
	root.set_meta("combat_hunt_id", "siege_eldria_gorgon")
	_combat = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(_combat)
	for i in 20:
		await process_frame
	var boss = _combat.get_active_boss()
	if boss == null:
		printerr("no boss")
		return
	boss.hp_max = 100000.0
	boss.hp = boss.hp_max
	boss.global_position = Vector2(740, 400)
	var tank = null
	for a in _combat.get_allies():
		a.global_position = ALLY_SPOTS[a.job]
		if a.job == "tank":
			tank = a
	_hold()
	tank.cast_skill_now("SK_TNK_002", boss)
	for a in _combat.get_allies():
		boss._apply_boss_hit(a, 5.0, {"kind": "aoe_near", "slow_mult": 0.3, "slow_duration": 3.0})
	for i in 50:
		_hold()
		boss._telegraph_t = 0.0
		await process_frame
	_hush()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/boss_0.png" % OUT)
	print("wrote boss")


func _hold() -> void:
	## Nobody acts on their own; only the cast under test runs.
	for who in _combat.get_allies() + _combat.get_enemies():
		who._atk_timer = 99.0
		who.move_speed = 0.0
		who.velocity = Vector2.ZERO


func _hush() -> void:
	## Speech bubbles would cover the marks.
	for bubble in _combat.find_children("*", "", true, false):
		if bubble is SpeechBubble:
			bubble.visible = false


func _shoot(shot: Array) -> void:
	var caster = null ## Untyped: naming the class here compiles it before the autoloads exist.
	for a in _combat.get_allies():
		a._finish_attack_cycle()
		a.mp = a.mp_max
		a.clear_skill_cooldowns()
		a._buffs.clear()
		a._barrier = 0.0
		a.hp = a.hp_max * (0.35 if a.job == "lord" else 0.7)
		a.global_position = ALLY_SPOTS[a.job]
		if a.job == shot[1]:
			caster = a
	var foes: Array = _combat.get_enemies()
	for i in foes.size():
		foes[i]._finish_attack_cycle()
		foes[i].hp_max = 100000.0
		foes[i].hp = 100000.0
		foes[i]._taunt_t = 0.0
		foes[i]._move_slow_t = 0.0
		foes[i].global_position = FOE_SPOTS[i % FOE_SPOTS.size()]
	_hold()
	caster.attack_range = 500.0
	for i in 70:
		_hold()
		await process_frame
	_hush()
	if not caster.cast_skill_now(shot[2], foes[0]):
		printerr("cast failed ", shot[2])
		return
	var frame := 0
	for at in shot[3]:
		if at < 0: ## Counted from the hit.
			while foes[0].hp >= 100000.0 and frame < 200:
				_hold()
				await process_frame
				frame += 1
			at = frame - at
		while frame < at:
			_hold()
			await process_frame
			frame += 1
		_hush()
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%d.png" % [OUT, shot[0], shot[3].find(at) if shot[3].has(at) else 0]
		root.get_texture().get_image().save_png(path)
		print("wrote ", path)
