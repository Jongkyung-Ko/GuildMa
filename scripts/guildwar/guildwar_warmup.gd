extends Node

## Loads pictures for a guild war a little at a time, so neither the party screen nor the
## fight stops to wait for them.

const BUDGET_USEC := 6000
const HudScript := preload("res://scripts/guildwar/guildwar_hud.gd")
const SkillCatalogScript := preload("res://scripts/combat/skill_catalog.gd")

var _jobs: Array = []
var _known: Dictionary = {}
var _total := 0
var _done := 0


func add_member(m: Dictionary) -> void:
	var job := str(m.get("job", "dps"))
	var dir := str(m.get("sprite_dir", ""))
	_add("body:%s:%s" % [job, dir], func(): SkillTargetFx.warm(SpriteFactory.ally_frames(job, dir)))
	for raw in m.get("skills", []):
		var sid := str(raw)
		_add("cast:%s:%s" % [sid, dir], func(): SkillCatalogScript.combat_cast(sid, dir))
		var fx := str(SkillCatalogScript.get_skill(sid).get("fx", ""))
		if fx != "":
			add_fx(fx)


func add_fx(kind: String) -> void:
	_add("fx:%s" % kind, func(): SpriteFactory.vfx_frames(kind))


func add_face(m: Dictionary) -> void:
	var path: String = HudScript.face_path(m)
	_add("face:%s" % path, func(): HudScript.bake(path, 128, "face"))


func add_hud() -> void:
	for key in HudScript.ICONS:
		var path: String = HudScript.ICONS[key]
		_add("icon:%s" % path, func(): HudScript.bake(path, 112, "frame"))
	for item in GuildwarSetup.usable_items(GameState):
		var path := str(item.get("icon", ""))
		_add("item:%s" % path, func(): HudScript.bake(path, 112, "item"))


func _add(key: String, job: Callable) -> void:
	if _known.has(key):
		return
	_known[key] = true
	_jobs.append(job)
	_total += 1


func is_done() -> bool:
	return _jobs.is_empty()


func progress() -> float:
	return 1.0 if _total == 0 else float(_done) / float(_total)


func finish_now() -> void:
	while not _jobs.is_empty():
		_step()


func _step() -> void:
	(_jobs.pop_front() as Callable).call()
	_done += 1


func _process(_delta: float) -> void:
	var until := Time.get_ticks_usec() + BUDGET_USEC
	while not _jobs.is_empty() and Time.get_ticks_usec() < until:
		_step()
