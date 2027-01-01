class_name SpriteFactory
extends RefCounted

## Builds SpriteFrames from sliced PNG sequences under assets/sprites.
## Attack FPS tuned so anim length fits job attack intervals.
## Pivot metadata (foot-aligned canvases) lives in data/combat/sprite_pivots.json.

const PIVOT_PATH := "res://data/combat/sprite_pivots.json"
const BOSS_ART_DIR := "res://assets/sprites/monsters/bosses"
## Elf and orc art draws the body at 0.94 to leave room for horns and aura
## (tools/build_boss_world_variants.py ART_SCALE). 0.94 x 1.064 = same body size as the human boss.
const WORLD_BOSS_DISPLAY_SCALE := 1.064

static var _pivot_cache: Dictionary = {}
static var _ally_cache: Dictionary = {}
static var _enemy_cache: Dictionary = {}
static var _vfx_cache: Dictionary = {}


static func ally_frames(job: String, sprite_dir: String = "") -> SpriteFrames:
	var cache_key := "%s|%s" % [job, sprite_dir]
	if _ally_cache.has(cache_key):
		return _ally_cache[cache_key]
	var base := "res://assets/sprites/characters/%s" % job
	if sprite_dir != "" and ResourceLoader.exists(sprite_dir + "/combat_00.png"):
		base = sprite_dir
	var sf := SpriteFrames.new()
	_add_seq(sf, "idle", base, "combat_%02d.png", [0, 1], 4.0, true)
	_add_seq(sf, "walk", base, "combat_%02d.png", [0, 1, 2, 3], 10.0, true)
	match job:
		"tank":
			# ~0.55s — heavy slam within 1.15s interval
			_add_seq(sf, "attack", base, "combat_%02d.png", [3, 4, 5, 6, 7], 9.0, false)
		"dps":
			# ~0.40s — snappy within 0.65s interval
			_add_seq(sf, "attack", base, "combat_%02d.png", [4, 5, 6, 7], 12.0, false)
		"mage":
			# Raise staff → energy → thrust release (skip baked fireball frame 7)
			_add_seq(sf, "attack", base, "combat_%02d.png", [2, 3, 4, 5, 6], 9.0, false)
		"healer":
			# Quiet raise → cast sparkles (skip misaligned leftover frame 7)
			_add_seq(sf, "attack", base, "combat_%02d.png", [3, 4, 5, 6], 8.0, false)
		"lord":
			# ~0.50s within 0.95s interval
			_add_seq(sf, "attack", base, "combat_%02d.png", [3, 4, 5, 6, 7], 10.0, false)
		_:
			_add_seq(sf, "attack", base, "combat_%02d.png", [3, 4, 5, 6, 7], 10.0, false)
	_add_seq(sf, "hit", base, "combat_%02d.png", [1, 2], 12.0, false)
	_add_seq(sf, "death", base, "combat_%02d.png", [0], 1.0, false)
	_ally_cache[cache_key] = sf
	return sf


static func enemy_frames(kind: String) -> SpriteFrames:
	if _enemy_cache.has(kind):
		return _enemy_cache[kind]
	var sf := _build_enemy_frames(kind)
	_enemy_cache[kind] = sf
	return sf


static func _build_enemy_frames(kind: String) -> SpriteFrames:
	## Prefer boss anim pack (idle + attack/hit/death) when present; else idle-only; else wolf.
	var root := boss_root_path(kind)
	if root != "" and has_boss_anim_pack_at(root):
		return boss_anim_frames(root)
	var idle_path := boss_idle_path(kind)
	if idle_path != "":
		return single_texture_frames(idle_path)
	if has_mob_pack(kind):
		return _mob_pack_frames("res://assets/sprites/monsters/%s" % kind)
	var base := "res://assets/sprites/monsters/%s" % kind
	if not ResourceLoader.exists(base + "/frame_00.png"):
		base = "res://assets/sprites/monsters/wolf"
	var sf := SpriteFrames.new()
	_add_seq(sf, "idle", base, "frame_%02d.png", [0, 1], 4.0, true)
	_add_seq(sf, "walk", base, "frame_%02d.png", [1, 2, 3], 9.0, true)
	_add_seq(sf, "attack", base, "frame_%02d.png", [2, 3, 4, 3], 10.0, false)
	_add_seq(sf, "hit", base, "frame_%02d.png", [4], 10.0, false)
	_add_seq(sf, "death", base, "frame_%02d.png", [5], 1.0, false)
	return sf


static func has_mob_pack(kind: String) -> bool:
	## Field monsters with their own frames per action, painted at the heroes' pixel size.
	return kind != "" and ResourceLoader.exists("res://assets/sprites/monsters/%s/idle_00.png" % kind)


static func _mob_pack_frames(base: String) -> SpriteFrames:
	## Speeds and the attack impact frame match the older six-frame sheets, so combat timing is unchanged.
	var sf := SpriteFrames.new()
	_add_seq(sf, "idle", base, "idle_%02d.png", [0, 1], 4.0, true)
	_add_seq(sf, "walk", base, "walk_%02d.png", [0, 1, 2, 3], 9.0, true)
	_add_seq(sf, "attack", base, "attack_%02d.png", [0, 1, 2, 3], 10.0, false)
	_add_seq(sf, "hit", base, "hit_%02d.png", [0], 10.0, false)
	_add_seq(sf, "death", base, "death_%02d.png", [0], 1.0, false)
	return sf


static func boss_art_id(kind: String) -> String:
	## Base art folder: elf_fenrir / orc_fenrir / boss_elf_fenrir → fenrir.
	var k := kind.strip_edges()
	if k.begins_with("bosses/"):
		k = k.substr(7)
	if k.begins_with("boss_"):
		k = k.substr(5)
	if k.begins_with("elf_") or k.begins_with("orc_"):
		k = k.substr(4)
	return k


static func boss_world_art_dir(kind: String) -> String:
	## bosses/<id>/elf or bosses/<id>/orc for elf_* / orc_* bosses. "" = use the base art.
	var k := kind.strip_edges().trim_prefix("bosses/").trim_prefix("boss_")
	for world in ["elf", "orc"]:
		if not k.begins_with(world + "_"):
			continue
		var dir := "%s/%s/%s" % [BOSS_ART_DIR, boss_art_id(k), world]
		var idle := dir + "/idle.png"
		if (ResourceLoader.exists(idle) or FileAccess.file_exists(idle)) and has_boss_anim_pack_at(dir):
			return dir
	return ""


static func boss_display_scale(kind: String) -> float:
	return WORLD_BOSS_DISPLAY_SCALE if boss_world_art_dir(kind) != "" else 1.0


static func boss_root_path(kind: String) -> String:
	## Directory res://assets/sprites/monsters/bosses/<id> when it exists.
	var idle := boss_idle_path(kind)
	if idle != "":
		return idle.get_base_dir()
	var k := kind.strip_edges()
	var art := boss_art_id(k)
	var candidates: Array = []
	if k.begins_with("bosses/"):
		candidates.append("res://assets/sprites/monsters/%s" % k)
	else:
		candidates.append("res://assets/sprites/monsters/bosses/%s" % k)
		if k.begins_with("boss_"):
			candidates.append("res://assets/sprites/monsters/bosses/%s" % k.substr(5))
	if art != "":
		candidates.append("res://assets/sprites/monsters/bosses/%s" % art)
	for c in candidates:
		var path := str(c)
		if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)) or DirAccess.open(path) != null:
			return path
	return ""


static func has_boss_anim_pack(kind: String) -> bool:
	var root := boss_root_path(kind)
	return root != "" and has_boss_anim_pack_at(root)


static func has_boss_anim_pack_at(root: String) -> bool:
	## True when attack/attack_00.png is present (Fenrir pack and future packs).
	var probe := "%s/attack/attack_00.png" % root
	return ResourceLoader.exists(probe) or FileAccess.file_exists(probe)


static func boss_anim_frames(root: String) -> SpriteFrames:
	## Idle loops idle.png. Walk/skill load when those sequences exist.
	## Attack 8fps; hit 10fps; death 6fps; all non-loop except idle/walk.
	## Missing hit/death fall back to idle so a partial pack never blanks the boss.
	var sf := SpriteFrames.new()
	var idle_path := "%s/idle.png" % root
	var idle_tex: Texture2D = _load_tex(idle_path)
	_add_idle_frame(sf, "idle", idle_tex, 4.0, true)
	if _dir_seq_present("%s/walk" % root, "walk_%02d.png", 4):
		_add_dir_seq(sf, "walk", "%s/walk" % root, "walk_%02d.png", 4, 8.0, true)
	else:
		_add_idle_frame(sf, "walk", idle_tex, 4.0, true)
	_add_dir_seq(sf, "attack", "%s/attack" % root, "attack_%02d.png", 4, 8.0, false)
	if _dir_seq_present("%s/skill" % root, "skill_%02d.png", 4):
		_add_dir_seq(sf, "skill", "%s/skill" % root, "skill_%02d.png", 4, 8.0, false)
	if _dir_seq_present("%s/hit" % root, "hit_%02d.png", 4):
		_add_dir_seq(sf, "hit", "%s/hit" % root, "hit_%02d.png", 4, 10.0, false)
	else:
		_add_idle_frame(sf, "hit", idle_tex, 10.0, false)
	if _dir_seq_present("%s/death" % root, "death_%02d.png", 4):
		_add_dir_seq(sf, "death", "%s/death" % root, "death_%02d.png", 4, 6.0, false)
	else:
		_add_idle_frame(sf, "death", idle_tex, 6.0, false)
	return sf


static func _add_idle_frame(sf: SpriteFrames, anim: String, idle_tex: Texture2D, fps: float, loop: bool) -> void:
	if sf.has_animation(anim):
		sf.remove_animation(anim)
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	if idle_tex:
		sf.add_frame(anim, idle_tex)
	else:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		sf.add_frame(anim, ImageTexture.create_from_image(img))


static func _dir_seq_present(dir: String, pattern: String, count: int) -> bool:
	for i in range(count):
		var path := "%s/%s" % [dir, pattern % i]
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			return true
	return false


static func boss_idle_path(kind: String) -> String:
	## Resolve bosses/<id>/idle.png from sprite kind / boss id / boss_* enemy id.
	## Elf and orc bosses use their own version when it is installed.
	var world_dir := boss_world_art_dir(kind)
	if world_dir != "":
		return world_dir + "/idle.png"
	var candidates: Array = []
	var k := kind.strip_edges()
	var art := boss_art_id(k)
	if k.begins_with("bosses/"):
		candidates.append("res://assets/sprites/monsters/%s/idle.png" % k)
	else:
		candidates.append("res://assets/sprites/monsters/bosses/%s/idle.png" % k)
		if k.begins_with("boss_"):
			candidates.append("res://assets/sprites/monsters/bosses/%s/idle.png" % k.substr(5))
	if art != "":
		candidates.append("res://assets/sprites/monsters/bosses/%s/idle.png" % art)
	if k != "":
		candidates.append("res://assets/sprites/monsters/%s/idle.png" % k)
	for p in candidates:
		var path := str(p)
		if ResourceLoader.exists(path):
			return path
		# Pre-import / raw file check
		if FileAccess.file_exists(path):
			return path
	return ""


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(
			ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
		)
		if img:
			return ImageTexture.create_from_image(img)
	return null


static func _add_dir_seq(
	sf: SpriteFrames,
	anim: String,
	dir: String,
	pattern: String,
	count: int,
	fps: float,
	loop: bool
) -> void:
	if sf.has_animation(anim):
		sf.remove_animation(anim)
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for i in range(count):
		var path := "%s/%s" % [dir, pattern % i]
		var tex := _load_tex(path)
		if tex:
			sf.add_frame(anim, tex)
	if sf.get_frame_count(anim) == 0:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		sf.add_frame(anim, ImageTexture.create_from_image(img))


static func single_texture_frames(path: String) -> SpriteFrames:
	## Idle-only sheet: reuse same frame for walk/attack/hit/death until anim packs land.
	var sf := SpriteFrames.new()
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
		if img:
			tex = ImageTexture.create_from_image(img)
	if tex == null:
		# Keep placeholder path: empty → caller should fall back; provide transparent 1px.
		var img2 := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img2.fill(Color(0, 0, 0, 0))
		tex = ImageTexture.create_from_image(img2)
	for anim in ["idle", "walk", "attack", "hit", "death"]:
		if sf.has_animation(anim):
			sf.remove_animation(anim)
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 4.0 if anim == "idle" else 8.0)
		sf.set_animation_loop(anim, anim in ["idle", "walk"])
		sf.add_frame(anim, tex)
	return sf


static func has_boss_idle(kind: String) -> bool:
	return boss_idle_path(kind) != ""


## Impact pictures of a hunt, loaded with the battle so the first hit does not wait.
const HUNT_IMPACTS := ["stab", "blade", "smash", "claw", "pierce", "fire", "arcane", "ice", "light", "crit"]


static func warm_hunt_impacts() -> void:
	for look in HUNT_IMPACTS:
		vfx_frames("hunt_" + look)


static func vfx_frames(kind: String) -> SpriteFrames:
	if _vfx_cache.has(kind):
		return _vfx_cache[kind]
	var sf := _build_vfx_frames(kind)
	_vfx_cache[kind] = sf
	return sf


static func _build_vfx_frames(kind: String) -> SpriteFrames:
	var base := "res://assets/sprites/vfx/%s" % kind
	var sf := SpriteFrames.new()
	var idxs: Array = []
	for i in range(8):
		if ResourceLoader.exists(base + "/frame_%02d.png" % i):
			idxs.append(i)
	if idxs.is_empty():
		idxs = [0]
	var fps := 12.0 if kind == "bomb" else 16.0
	if kind.begins_with("hunt_"):
		fps = 24.0 ## Six frames, a quarter second.
	_add_seq(sf, "play", base, "frame_%02d.png", idxs, fps, false)
	return sf


static func attack_active_frame(job: String) -> int:
	## Index inside the attack animation sequence (not sheet index).
	match job:
		"tank":
			return 3
		"dps":
			return 1
		"mage":
			return 4  # combat_06 release / staff tip fire
		"healer":
			return 3  # combat_06 cast sparkles
		"lord":
			return 2
		"enemy":
			return 1
		"fenrir", "bosses/fenrir", "boss_fenrir":
			return 2  # attack_02 impact in 4-frame pack
		_:
			return 2


static func attack_active_frame_for_enemy(kind: String) -> int:
	## Boss anim packs: impact near mid sequence; other enemies keep legacy index.
	if has_boss_anim_pack(kind):
		if kind.contains("fenrir") or kind.ends_with("/fenrir"):
			return 2
		return 2
	return attack_active_frame("enemy")


static func attack_sheet_indices(job: String) -> Array:
	## Sheet frame indices used by the attack animation (parallel to SpriteFrames order).
	match job:
		"tank":
			return [3, 4, 5, 6, 7]
		"dps":
			return [4, 5, 6, 7]
		"mage":
			return [2, 3, 4, 5, 6]
		"healer":
			return [3, 4, 5, 6]
		"lord":
			return [3, 4, 5, 6, 7]
		"enemy":
			return [2, 3, 4, 3]
		_:
			return [3, 4, 5, 6, 7]


static func load_pivots() -> Dictionary:
	if not _pivot_cache.is_empty():
		return _pivot_cache
	if not FileAccess.file_exists(PIVOT_PATH):
		return {}
	var f := FileAccess.open(PIVOT_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	_pivot_cache = data
	return _pivot_cache


static func job_pivot(job: String) -> Vector2:
	var root := load_pivots()
	var jobs: Dictionary = root.get("jobs", {})
	if not jobs.has(job):
		return Vector2(48, 72)
	var entry: Dictionary = jobs[job]
	var p: Array = entry.get("pivot", [48, 72])
	return Vector2(float(p[0]), float(p[1]))


static func member_entry(sprite_dir: String) -> Dictionary:
	## Bench pack metadata (pivot / scale / muzzle). Empty for the five lead sheets.
	if sprite_dir == "" or not ResourceLoader.exists(sprite_dir + "/combat_00.png"):
		return {}
	var members: Variant = load_pivots().get("members", {})
	if typeof(members) != TYPE_DICTIONARY:
		return {}
	var entry: Variant = (members as Dictionary).get(sprite_dir.trim_suffix("/").get_file(), {})
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


static func ally_pivot(job: String, sprite_dir: String = "") -> Vector2:
	## Foot pixel of the sheet actually drawn: the bench pack's own, else the job's.
	var p: Variant = member_entry(sprite_dir).get("pivot", null)
	if typeof(p) == TYPE_ARRAY and (p as Array).size() >= 2:
		return Vector2(float(p[0]), float(p[1]))
	return job_pivot(job)


static func ally_scale(sprite_dir: String = "") -> float:
	## Extra scale that brings a bench pack to the shared standing height.
	var s := float(member_entry(sprite_dir).get("scale", 1.0))
	return s if s > 0.0 else 1.0


static func ally_muzzle_offset(job: String, sprite_dir: String, face_right: bool, sheet_frame: int = -1) -> Vector2:
	var m: Variant = member_entry(sprite_dir).get("muzzle", null)
	if typeof(m) != TYPE_ARRAY or (m as Array).size() < 2:
		return muzzle_offset(job, face_right, sheet_frame)
	var off := Vector2(float(m[0]), float(m[1]))
	if not face_right:
		off.x = -off.x
	return off


static func job_canvas(job: String) -> Vector2i:
	var root := load_pivots()
	var jobs: Dictionary = root.get("jobs", {})
	if not jobs.has(job):
		return Vector2i(96, 96)
	var entry: Dictionary = jobs[job]
	var c: Array = entry.get("canvas", [96, 96])
	return Vector2i(int(c[0]), int(c[1]))


static func muzzle_offset(job: String, face_right: bool, sheet_frame: int = -1) -> Vector2:
	## Staff tip / cast origin relative to foot pivot (facing right in art).
	## Optional sheet_frame selects per-frame tip when present (mage cast).
	var root := load_pivots()
	var jobs: Dictionary = root.get("jobs", {})
	var off := Vector2(18, -40)
	if jobs.has(job):
		var entry: Dictionary = jobs[job]
		var by_frame: Dictionary = entry.get("staff_tip_by_frame", {})
		if sheet_frame >= 0 and by_frame.has(str(sheet_frame)):
			var f: Array = by_frame[str(sheet_frame)]
			off = Vector2(float(f[0]), float(f[1]))
		else:
			var key := "staff_tip_offset" if job == "mage" else "heal_origin_offset"
			if entry.has(key) and entry[key] != null:
				var a: Array = entry[key]
				off = Vector2(float(a[0]), float(a[1]))
			elif entry.has("staff_tip_offset") and entry["staff_tip_offset"] != null:
				var b: Array = entry["staff_tip_offset"]
				off = Vector2(float(b[0]), float(b[1]))
	if not face_right:
		off.x = -off.x
	return off


static func _add_seq(
	sf: SpriteFrames,
	anim: String,
	base: String,
	pattern: String,
	indices: Array,
	fps: float,
	loop: bool
) -> void:
	if sf.has_animation(anim):
		sf.remove_animation(anim)
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for i in indices:
		var path := "%s/%s" % [base, pattern % int(i)]
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		if tex:
			sf.add_frame(anim, tex)
	if sf.get_frame_count(anim) == 0:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		sf.add_frame(anim, ImageTexture.create_from_image(img))
