extends SceneTree

## Siege engines keep their own ground: they never cover each other, characters do not
## stand on them, and crowds still reach the gate and the engines.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_siege_engine_spacing.gd

const Zones := preload("res://scripts/ui/siege_zones.gd")
const ENGINES := [
	"siege_trebuchet", "siege_ballista", "siege_battering_ram", "siege_gate_hammer",
	"siege_mortar", "siege_general_arrow", "siege_thunder_bomb", "siege_scatter_gun",
	"siege_hwacha", "siege_tower",
]
## Bounding boxes include spears and capes, so a sliver of contact is not an overlap.
const OVERLAP := 0.06

var passed := 0
var failed := 0
var _bounds: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", msg)
	else:
		failed += 1
		print("FAIL: ", msg)


func _run() -> void:
	print("=== validate_siege_engine_spacing ===")
	for gate in Zones.gates():
		_check_berths(str(gate))
	for gate in Zones.gates():
		await _check_battle(str(gate))
	## A script error ends one battle early without failing it, so count the checks too.
	if passed + failed != 33:
		_check(false, "only %d of 33 checks ran" % (passed + failed))
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _check_berths(gate: String) -> void:
	var berths: Array = Zones.engine_berths(gate).slice(0, ENGINES.size())
	var apart := berths.size() == ENGINES.size()
	for i in berths.size():
		for j in range(i + 1, berths.size()):
			var d: Vector2 = ((berths[i] - berths[j]) as Vector2).abs()
			if d.x < 100.0 and d.y < 120.0:
				apart = false
	_check(apart, "%s has ten engine places that do not touch" % gate)
	var people: Array = [Zones.lord_appear(gate), Zones.door_front(gate), Zones.mouth_center(gate)]
	for i in 10:
		people.append(Zones.slot(Zones.of(gate).outside, i))
	var free := true
	for spot in berths:
		for p in people:
			if Zones.engine_block(spot).has_point(p):
				free = false
	_check(free, "%s engine places leave unit rows, lord and road free" % gate)


func _check_battle(gate: String) -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	var field = scene._field
	var battle = scene._battle
	battle.lord_gate = gate
	for src in battle.roster:
		if (battle.attackers[gate] as Array).size() < 10:
			battle.deploy(gate, str(src.get("id", src.get("source_id", ""))))
	field.sync()
	await create_timer(0.3).timeout
	var team := 0
	for f in field.fighters_on(gate):
		if f.siege_side != "def":
			team += 1
			## Keep the crowd alive for the whole check.
			f.hp_max = 1.0e7
			f.hp = 1.0e7
		else:
			f.hp_max = 1.0e7
			f.hp = 1.0e7
	_check(team >= 6, "%s crowd deployed (%d)" % [gate, team])
	for id in ENGINES:
		gs.add_item(id, 1)
		field.use_bag_item(id)
	for eng in field.active_engines():
		eng.ttl = 999.0
		eng.shots_left = 0
		eng.hp_max = 1.0e7
		eng.hp = 1.0e7
	_check(field.active_engines().size() == ENGINES.size(), "%s holds ten engines at once" % gate)
	_check(_engines_apart(field), "%s engines do not cover each other" % gate)
	await create_timer(1.5).timeout
	var idle := _overlaps(field)
	_check(idle.is_empty(), "%s nobody stands on an engine before the fight %s" % [gate, idle])

	field.fighting = true
	field.commands[gate] = "공격"
	battle.gate_hp[gate] = 1.0e7
	_check(await _watch(field, 10.0) <= 0.01, "%s engines stay clear with the gate closed (%.1f%%)" % [gate, _share * 100.0])
	var at_door := 0
	for f in field.fighters_on(gate):
		if f.siege_side != "def" and f.position.distance_to(Zones.door_front(gate)) < 300.0:
			at_door += 1
	_check(at_door >= team / 2, "%s crowd still reaches the door (%d of %d)" % [gate, at_door, team])
	battle.gate_hp[gate] = 0.0
	_check(await _watch(field, 8.0) <= 0.01, "%s engines stay clear after the breach (%.1f%%)" % [gate, _share * 100.0])

	## With every attacker gone, defenders walk out and strike the engines.
	for f in field.fighters_on(gate):
		if f.siege_side != "def":
			f.is_dead = true
			f.visible = false
	field._invalidate_gate_cache()
	var hp_before := 0.0
	for eng in field.active_engines():
		hp_before += float(eng.hp)
	var melee_hits := 0
	for _i in 20 * 60:
		await physics_frame
		for f in field.fighters_on(gate):
			if f.siege_side == "def" and not f.is_dead and not f._is_ranged_unit() and f._pending_engine != null:
				melee_hits += 1
		if melee_hits > 0:
			break
	await create_timer(1.0).timeout
	var hp_after := 0.0
	for eng in field.active_engines():
		hp_after += float(eng.hp)
	_check(melee_hits > 0 and hp_after < hp_before, "%s melee defenders can reach and hit an engine" % gate)
	_check(await _watch(field, 6.0) <= 0.01, "%s defenders strike beside the engines (%.1f%%)" % [gate, _share * 100.0])
	scene.queue_free()
	await process_frame
	await process_frame


var _share := 0.0


func _watch(field, seconds: float) -> float:
	## Share of character/engine samples in which somebody covers an engine.
	var hits := 0
	var samples := 0
	var steps := int(seconds * 6.0)
	for _i in steps:
		for _j in 10:
			await physics_frame
		hits += _overlaps(field).size()
		samples += field.fighters.size()
	_share = float(hits) / maxf(1.0, float(samples))
	return _share


func _engines_apart(field) -> bool:
	var list: Array = field.active_engines()
	for i in list.size():
		for j in range(i + 1, list.size()):
			if _engine_rect(list[i]).intersects(_engine_rect(list[j])):
				return false
	return true


func _overlaps(field) -> Array:
	var out: Array = []
	for eng in field.active_engines():
		var a := _engine_rect(eng)
		for f in field.fighters.values():
			if f == null or not is_instance_valid(f) or f.is_dead or not f._sprite.is_visible_in_tree():
				continue
			var b := _body_rect(f)
			if a.intersection(b).get_area() > minf(a.get_area(), b.get_area()) * OVERLAP:
				out.append("%s/%s" % [eng.item_id, f.display_name])
	return out


func _engine_rect(eng) -> Rect2:
	var s: Sprite2D = eng._sprite
	return Transform2D(0.0, eng._body_scale(), 0.0, eng.position + s.position) * s.get_rect()


func _body_rect(f) -> Rect2:
	## Painted part of the standing pose in plate coordinates. A weapon swing may reach over.
	var s: AnimatedSprite2D = f._sprite
	var tex := s.sprite_frames.get_frame_texture("idle", 0)
	if not _bounds.has(tex):
		_bounds[tex] = Rect2(tex.get_image().get_used_rect())
	var used: Rect2 = _bounds[tex]
	var origin := s.offset - (tex.get_size() * 0.5 if s.centered else Vector2.ZERO)
	if s.flip_h:
		used.position.x = tex.get_size().x - used.end.x
	return f.transform * (s.transform * Rect2(used.position + origin, used.size))
