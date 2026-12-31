extends SceneTree

## Siege engine facing, shot direction and arrowhead direction: 10 engines × 3 gates.
## godot4 --headless --path . -s res://scripts/core/validate_siege_engine_shots.gd

const ENGINES := [
	"siege_trebuchet", "siege_ballista", "siege_battering_ram", "siege_gate_hammer",
	"siege_mortar", "siege_general_arrow", "siege_thunder_bomb", "siege_scatter_gun",
	"siege_hwacha", "siege_tower",
]
## Painted direction of each body, written out again so a wrong table in the game shows up.
const PAINTED_RIGHT := {
	"siege_trebuchet": false, "siege_ballista": false, "siege_battering_ram": false,
	"siege_gate_hammer": true, "siege_mortar": true, "siege_general_arrow": true,
	"siege_thunder_bomb": true, "siege_scatter_gun": true, "siege_hwacha": true,
	"siege_tower": true,
}
## Unit vector from tail to tip on the fallback projectile image (y down).
const TIP := {
	"siege_ballista": Vector2(1, -1), "siege_general_arrow": Vector2(-1, 0.76),
	"siege_hwacha": Vector2(1, -0.81), "siege_tower": Vector2(-1, 0.96),
}
## The flight frames are the same drawing turned by these angles.
const FRAME_TURN_DEG := [8.0, 0.0, -10.0]
const EngineScript := preload("res://scripts/ui/siege_engine.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")

var passed := 0
var failed := 0


## Stands in for the battlefield, with one defender inside the gate.
class StubField:
	extends Node
	var foe: Node2D = null

	func fighters_on(_gate: String) -> Array:
		return [foe] if foe != null else []


class StubFoe:
	extends Node2D
	var siege_side := "def"
	var is_dead := false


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
	print("=== validate_siege_engine_shots ===")
	var data := {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	_collect(parsed, data)
	## A moved and zoomed plate, so mixing global and plate coordinates cannot pass.
	var plate := Control.new()
	plate.position = Vector2(-1730, 940)
	plate.scale = Vector2(0.6, 0.6)
	root.add_child(plate)
	var field := StubField.new()
	root.add_child(field)
	for id in ENGINES:
		if not data.has(id):
			_check(false, "%s missing from items.json" % id)
			continue
		for gate in Zones.gates():
			## Assault engines aim at the defender, or at the gate when nobody is there.
			for with_foe in [true, false]:
				await _test(plate, field, data[id], str(gate), with_foe)
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _collect(node, out: Dictionary) -> void:
	if node is Dictionary:
		if str(node.get("id", "")) in ENGINES and node.has("sprite_move"):
			out[str(node["id"])] = node
		for v in node.values():
			_collect(v, out)
	elif node is Array:
		for v in node:
			_collect(v, out)


func _test(plate: Control, field: StubField, item: Dictionary, gate: String, with_foe: bool) -> void:
	var id := str(item["id"])
	var center: Vector2 = Zones.gate_center(gate)
	var foe: StubFoe = null
	if with_foe:
		foe = StubFoe.new()
		plate.add_child(foe)
		foe.position = (Zones.of(gate).inside as Rect2).get_center()
	field.foe = foe
	var eng = EngineScript.new()
	plate.add_child(eng)
	## Nearest berth with a defender inside, farthest one without.
	eng.position = Zones.engine_berths(gate)[0 if with_foe else 9]
	eng.setup(field, gate, item)
	eng.set_process(false)
	var tag := "%s × %s%s" % [id, gate, "" if with_foe else " (no defender)"]
	var target: Vector2 = foe.position if foe != null and eng.hit_foes and not eng.hit_gate else center

	## 1. The drawn body and its muzzle look at the gate.
	var want_right := gate != "동문"
	var looks_right: bool = bool(PAINTED_RIGHT[id]) != bool(eng._sprite.flip_h)
	var muzzle: Vector2 = eng._sling_point()
	var muzzle_side: float = muzzle.x - eng.position.x
	var facing_ok: bool = looks_right == want_right and (muzzle_side > 4.0) == want_right and absf(muzzle_side) > 4.0
	_check(facing_ok and eng._sprite.modulate.a >= 1.0, "%s faces %s, muzzle x %+.0f" % [tag, "right" if want_right else "left", muzzle_side])

	## 2. The shot starts at the muzzle and closes on the target.
	var before := plate.get_children()
	eng._launch_visual(eng._visual_aim())
	var shots: Array = []
	for c in plate.get_children():
		if c is Sprite2D and not before.has(c):
			shots.append(c)
	if shots.is_empty():
		_check(false, "%s fired nothing" % tag)
	elif str(item.get("projectile_kind", "")) in ["impact", "explosion"]:
		var at: Vector2 = shots[0].position
		_check(at.distance_to(target) < 8.0, "%s impact lands on the target" % tag)
	else:
		_check_flight(eng, shots, muzzle, target, tag, id)
	for c in plate.get_children():
		c.free()
	field.foe = null
	await process_frame


func _check_flight(eng, shots: Array, muzzle: Vector2, target: Vector2, tag: String, id: String) -> void:
	var tweens := get_processed_tweens()
	var paths: Array = []
	for shot in shots:
		paths.append([_sample(eng, shot)])
	## Step the engine's own flight tweens and read back only what would be on screen.
	for _i in range(150):
		for tw in tweens:
			if tw.is_valid():
				tw.custom_step(0.01)
		for n in range(shots.size()):
			if not shots[n].is_queued_for_deletion():
				paths[n].append(_sample(eng, shots[n]))
	var move_ok := true
	var worst := 0.0
	for path in paths:
		var first: Vector2 = path[0]["at"]
		var final: Vector2 = path[path.size() - 1]["at"]
		## A volley spreads 22px to each side, and the last sample sits one step before the hit.
		if first.distance_to(muzzle) > 1.0 or final.distance_to(target) > 28.0 + first.distance_to(target) * 0.03:
			move_ok = false
		for i in range(1, path.size()):
			var from: Vector2 = path[i - 1]["at"]
			var step: Vector2 = path[i]["at"] - from
			if step.length() < 0.5:
				continue
			## Every step has to make headway along the muzzle → target line.
			if step.dot(target - first) <= 0.0:
				move_ok = false
			if TIP.has(id):
				var turn := deg_to_rad(FRAME_TURN_DEG[path[i - 1]["frame"]])
				var tip := (TIP[id] as Vector2).rotated(turn + float(path[i - 1]["turn"]))
				worst = maxf(worst, absf(rad_to_deg(tip.angle_to(step))))
	_check(move_ok, "%s shot flies muzzle → target" % tag)
	if TIP.has(id):
		_check(worst <= 15.0, "%s tip follows the flight (off by %.0f° at most)" % [tag, worst])


func _sample(eng, shot: Sprite2D) -> Dictionary:
	return {"at": shot.position, "turn": shot.rotation, "frame": maxi(0, eng._proj_frames.find(shot.texture))}
