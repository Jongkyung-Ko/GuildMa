extends SceneTree

## Every human-world field monster (normal and elite) draws its own frames, at the heroes' pixel size.
## godot4 --headless --path . -s res://scripts/core/validate_human_mob_art.gd

const COUNTS := {"idle": 2, "walk": 4, "attack": 4, "hit": 1, "death": 1}
const FRAME := Vector2i(152, 120)

var _fails := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("OK: " if ok else "FAIL: ", what)
	if not ok:
		_fails += 1


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _run() -> void:
	await process_frame
	var by_id := {}
	for e in _json("res://data/combat/enemies.json").get("enemies", []):
		by_id[str(e.get("id", ""))] = e
	var ids: Array = []
	for v in _json("res://data/design/monster_stats.json").get("villages", []):
		if int(v.get("village", 0)) > 9:
			continue
		for m in v.get("monsters", []):
			ids.append(str(m.get("id", "")))
			_check(str(m.get("sprite", "")) == ids.back(), "%s design row uses its own art" % ids.back())
	_check(ids.size() == 18, "18 human field monsters (got %d)" % ids.size())
	for id in ids:
		for key in [id, "elite_" + id]:
			_check(str(by_id.get(key, {}).get("sprite", "")) == id, "%s catalog row uses %s art" % [key, id])
		_check(SpriteFactory.has_mob_pack(id), "%s has a frame pack" % id)
		var sf := SpriteFactory.enemy_frames(id)
		var bad := ""
		for anim in COUNTS:
			if sf.get_frame_count(anim) != COUNTS[anim]:
				bad += " %s=%d" % [anim, sf.get_frame_count(anim)]
			for i in sf.get_frame_count(anim):
				if Vector2i(sf.get_frame_texture(anim, i).get_size()) != FRAME:
					bad += " %s#%d size" % [anim, i]
		_check(bad == "", "%s frames%s" % [id, bad])
		_check(SpriteFactory.attack_active_frame_for_enemy(id) == 1, "%s blow lands on attack_01" % id)
	for kind in ["wolf", "goblin", "slime"]:
		_check(not SpriteFactory.has_mob_pack(kind), "%s keeps the shared sheet" % kind)
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL")
	quit(0 if _fails == 0 else 1)
