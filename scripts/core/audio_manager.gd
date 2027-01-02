extends Node

## Central SFX / BGM. MIDI sources are kept under assets/audio/bgm/*.mid but
## playback uses FluidSynth-rendered OGG (Godot 4.3 + web have no GM synth).
## Situational combat intensity (final > mid > elite > normal) picks among existing OGGs.
## Normal fights shuffle a playlist with end-of-track fade; higher tiers use dedicated loops.

const SFX_PATHS := {
	"ui_click": "res://assets/audio/sfx/01_ui_button_click.wav",
	"ambience": "res://assets/audio/sfx/02_battle_ambience_loop.wav",
	"hit": "res://assets/audio/sfx/03_combat_hit.wav",
	"magic": "res://assets/audio/sfx/04_magic_cast.wav",
	"equip": "res://assets/audio/sfx/05_item_equip.wav",
	## Recorded hammer-on-anvil strike (CC0), used by blacksmith enhance and socket.
	"hammer": "res://assets/audio/sfx/06_blacksmith_hammer.wav",
	## Gate collapse boom played once when a siege gate reaches 0 HP.
	"gate_breach": "res://assets/audio/sfx/07_gate_breach.wav",
	## Party bomb blasts. Three short booms so staggered bursts do not sound identical.
	"bomb_burst_a": "res://assets/audio/sfx/07_bomb_burst_a.wav",
	"bomb_burst_b": "res://assets/audio/sfx/07_bomb_burst_b.wav",
	"bomb_burst_c": "res://assets/audio/sfx/07_bomb_burst_c.wav",
}

## Hunt hits, by what struck. A few takes each; built by tools/build_hit_sfx.py.
const HIT_SFX_DIR := "res://assets/audio/sfx/hit/"
const HIT_SFX_TAKES := {
	"slash": 3, "blunt": 3, "claw": 3, "arrow": 3, "magic": 3, "shot": 2, "crit": 2, "kill": 2, "fall": 2,
}
const HIT_LEVELS := ["light", "heavy", "crit", "kill"]
const HIT_LEVEL_VOLUME := [0.58, 0.7, 0.66, 0.64]
## Accents stack on the hit, the skill and the music, so they leave headroom.
const HIT_ACCENT_VOLUME := 0.52
const HIT_PITCH_SPREAD := 0.07

## Skill-cast clips. Voices stay quieter than the base hit/magic one-shots.
const SKILL_SFX_PATHS := {
	"f1_attack1": "res://assets/audio/sfx/skill/f1_attack1.wav",
	"f1_attack2": "res://assets/audio/sfx/skill/f1_attack2.wav",
	"f1_attack3": "res://assets/audio/sfx/skill/f1_attack3.wav",
	"f1_heal": "res://assets/audio/sfx/skill/f1_heal.wav",
	"f1_cure": "res://assets/audio/sfx/skill/f1_cure.wav",
	"f1_fire": "res://assets/audio/sfx/skill/f1_fire.wav",
	"f1_ice": "res://assets/audio/sfx/skill/f1_ice.wav",
	"f1_freeze": "res://assets/audio/sfx/skill/f1_freeze.wav",
	"f2_attack1": "res://assets/audio/sfx/skill/f2_attack1.wav",
	"f2_attack2": "res://assets/audio/sfx/skill/f2_attack2.wav",
	"f2_attack3": "res://assets/audio/sfx/skill/f2_attack3.wav",
	"f2_heal": "res://assets/audio/sfx/skill/f2_heal.wav",
	"f2_cure": "res://assets/audio/sfx/skill/f2_cure.wav",
	"f2_fire": "res://assets/audio/sfx/skill/f2_fire.wav",
	"f2_ice": "res://assets/audio/sfx/skill/f2_ice.wav",
	"f2_freeze": "res://assets/audio/sfx/skill/f2_freeze.wav",
	"f3_attack1": "res://assets/audio/sfx/skill/f3_attack1.wav",
	"f3_attack2": "res://assets/audio/sfx/skill/f3_attack2.wav",
	"f3_attack3": "res://assets/audio/sfx/skill/f3_attack3.wav",
	"f3_heal": "res://assets/audio/sfx/skill/f3_heal.wav",
	"f3_cure": "res://assets/audio/sfx/skill/f3_cure.wav",
	"f3_fire": "res://assets/audio/sfx/skill/f3_fire.wav",
	"f3_ice": "res://assets/audio/sfx/skill/f3_ice.wav",
	"f3_freeze": "res://assets/audio/sfx/skill/f3_freeze.wav",
	"m_attack1": "res://assets/audio/sfx/skill/m_attack1.wav",
	"m_attack2": "res://assets/audio/sfx/skill/m_attack2.wav",
	"m_attack3": "res://assets/audio/sfx/skill/m_attack3.wav",
	"m_attack4": "res://assets/audio/sfx/skill/m_attack4.wav",
	"m_lightattack1": "res://assets/audio/sfx/skill/m_lightattack1.wav",
	"m_lightattack2": "res://assets/audio/sfx/skill/m_lightattack2.wav",
	"m_lightattack3": "res://assets/audio/sfx/skill/m_lightattack3.wav",
	"m_lightattack4": "res://assets/audio/sfx/skill/m_lightattack4.wav",
	"m_heavyattack1": "res://assets/audio/sfx/skill/m_heavyattack1.wav",
	"m_heavyattack2": "res://assets/audio/sfx/skill/m_heavyattack2.wav",
	"m_heavyattack3": "res://assets/audio/sfx/skill/m_heavyattack3.wav",
	"m_defend1": "res://assets/audio/sfx/skill/m_defend1.wav",
	"m_defend2": "res://assets/audio/sfx/skill/m_defend2.wav",
	"m_hup1": "res://assets/audio/sfx/skill/m_hup1.wav",
	"m_hup2": "res://assets/audio/sfx/skill/m_hup2.wav",
	"m_hup3": "res://assets/audio/sfx/skill/m_hup3.wav",
	"m_hut1": "res://assets/audio/sfx/skill/m_hut1.wav",
	"m_hut2": "res://assets/audio/sfx/skill/m_hut2.wav",
	"m_crit1": "res://assets/audio/sfx/skill/m_crit1.wav",
	"m_crit2": "res://assets/audio/sfx/skill/m_crit2.wav",
	"fx_whoosh1": "res://assets/audio/sfx/skill/fx_whoosh1.wav",
	"fx_whoosh2": "res://assets/audio/sfx/skill/fx_whoosh2.wav",
	"fx_whoosh3": "res://assets/audio/sfx/skill/fx_whoosh3.wav",
	"fx_release1": "res://assets/audio/sfx/skill/fx_release1.wav",
	"fx_release2": "res://assets/audio/sfx/skill/fx_release2.wav",
	"fx_release3": "res://assets/audio/sfx/skill/fx_release3.wav",
	## Heard when a skill reaches its target (tools/build_skill_target_fx.py).
	"target_heal": "res://assets/audio/sfx/skill/target_heal.wav",
	"target_shield": "res://assets/audio/sfx/skill/target_shield.wav",
	"target_attack_up": "res://assets/audio/sfx/skill/target_attack_up.wav",
	"target_defense_up": "res://assets/audio/sfx/skill/target_defense_up.wav",
	"target_taunt": "res://assets/audio/sfx/skill/target_taunt.wav",
	"target_strike": "res://assets/audio/sfx/skill/target_strike.wav",
	"target_arcane": "res://assets/audio/sfx/skill/target_arcane.wav",
	"target_fire": "res://assets/audio/sfx/skill/target_fire.wav",
	"target_ice": "res://assets/audio/sfx/skill/target_ice.wav",
	"target_curse": "res://assets/audio/sfx/skill/target_curse.wav",
}

## Known guild members. Recruits without a portrait fall back by job.
const FEMALE_MEMBER_IDS := {
	"m_dps": true, "m_healer": true, "m_mage": true,
	"m_nera": true, "m_mira": true, "m_ysolde": true,
	"m_hilda": true, "m_lune": true, "m_nia": true,
}
const MALE_MEMBER_IDS := {
	"m_lord": true, "m_tank": true, "m_bram": true, "m_voss": true,
	"m_quill": true, "m_orin": true, "m_soren": true, "m_theo": true,
}
const FEMALE_VOICE_BANK := {
	"m_dps": "f1", "m_nera": "f1", "m_hilda": "f1",
	"m_healer": "f2", "m_mira": "f2", "m_lune": "f2",
	"m_mage": "f3", "m_ysolde": "f3", "m_nia": "f3",
}

## Combat bed sits loud. Skill and basic-attack shouts stay above the hit SFX so BGM does not bury them.
const SKILL_VOICE_VOLUME := 0.96
const SKILL_FX_VOLUME := 0.74
## Under the cast shout, over the plain hit.
const SKILL_TARGET_VOLUME := 0.7
const HIT_SFX_VOLUME := 0.6
const MAGIC_SFX_VOLUME := 0.7
const BOMB_BURST_VOLUME := 1.08
const BOMB_BURST_IDS := ["bomb_burst_a", "bomb_burst_b", "bomb_burst_c"]

const BGM_PATHS := {
	## Title / town MP3s (unchanged).
	"title": "res://assets/audio/music/sovereign_of_the_keep.mp3",
	"town": "res://assets/audio/music/morning_dew_on_stone.mp3",
	## Occupied / visited castle hub. Not the village theme.
	"castle": "res://assets/audio/music/the_heros_respite.mp3",
	## World map continent theme.
	"world_map": "res://assets/audio/music/world_map_bgm.mp3",
	## Hunting-grounds exploration and hunt-goal boss bed. Not the in-fight track.
	"hunt": "res://assets/audio/music/hunting_ground_bgm.mp3",
	## Pre-#76 battle BGM (main 05ea413 / a6bb993). Non-boss fights only.
	"combat": "res://assets/audio/music/tobitate_aoi_sora.mp3",
	## Mission combat bed. Recorded MP3 supplied for 미션 수행, not the MIDI/OGG playlist.
	"mission": "res://assets/audio/music/victory_s_sharp_edge.mp3",
	## Mission boss tile. Recorded arena track, separate from the normal mission bed.
	"mission_boss": "res://assets/audio/music/gloria_nell_arena.mp3",
	## Final-boss / boss-battle MP3 (replaces legacy OGG intensity for `combat_boss`).
	"boss": "res://assets/audio/music/boss_battle_bgm.mp3",
	"combat_boss": "res://assets/audio/music/boss_battle_bgm.mp3",
	## Ending / credits — hooks ready; no credits screen exists yet.
	"credits": "res://assets/audio/music/ending_credits_bgm.mp3",
	## Dungeon normal-combat OGG shuffle + situational intensity (elite/mid keep OGG).
	"combat_epic": "res://assets/audio/bgm/03_combat_epic_rock.ogg",
	"combat_metal": "res://assets/audio/bgm/04_combat_metal_drive.ogg",
	"combat_heroic": "res://assets/audio/bgm/05_combat_heroic_anthem.ogg",
	"combat_hunting": "res://assets/audio/bgm/02_hunting_grounds_rock.ogg",
}

## Normal combat rotation order (diversity): Epic → Heroic → Metal → Hunting.
const COMBAT_PLAYLIST := [
	"combat_epic",
	"combat_heroic",
	"combat_metal",
	"combat_hunting",
]

const SFX_POOL_SIZE := 10
const FADE_SEC := 1.5
## Leave headroom on SFX bus so overlapping hits do not clip Master against BGM.
const SFX_BUS_HEADROOM_DB := -3.0
const AMBIENCE_VOL_SCALE := 0.35
## Battle-result summary: keep the same combat bed, just quieter under the card.
const BATTLE_SUMMARY_DUCK := 0.42

var _bgm: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
## Cached base streams — always .duplicate() before assigning to a player.
var _sfx_stream_cache: Dictionary = {}

var _unlocked: bool = false
var _pending_bgm: String = ""
## Pending combat intensity when audio locked: "" | "normal" | "elite" | "mid" | "final"
var _pending_combat_intensity: String = ""
var _pending_ambience: bool = false
var _current_bgm: String = ""

## "none" | "hunt" | "battle" | "mission" | "mission_boss" | "playlist" | "elite" | "mid" | "final"
var _combat_mode: String = "none"
var _playlist_queue: Array[String] = []
var _last_playlist_track: String = ""
var _fade_tween: Tween
var _switching: bool = false
var _finished_connected: bool = false
var _enemy_catalog: Array = []

var bgm_linear: float = 0.72
var sfx_linear: float = 0.85
## True while the combat result card is open — BGM keeps playing, bus level ducks.
var _battle_summary_duck: bool = false
## Web: keep listening for gestures until BGM is confirmed audible.
var _bgm_audible_confirmed: bool = false
var _last_bgm_kick_msec: int = 0
## Last healthy playback position, so a web dropout resumes instead of restarting.
var _bgm_hold_pos: float = 0.0
var _last_bgm_resume_msec: int = 0
var _last_combat_sfx_msec: int = 0
var _last_hit_rank: int = 0
var _last_accent_msec: int = 0
var last_hunt_hit_ids: Array[String] = [] ## For validation: sounds of the newest hunt hit.
var _last_effort_msec: int = 0
var _last_effort_by_member: Dictionary = {}
var last_bomb_burst_id: String = ""
var last_combat_effort_id: String = ""
var _last_skill_sfx_msec: int = 0
## Last skill-cast ids, for validation. Empty until a skill sound plays.
var last_skill_voice_id: String = ""
var last_skill_fx_id: String = ""
var last_skill_target_id: String = ""
var _last_skill_target_msec: Dictionary = {}


func _is_web() -> bool:
	return OS.has_feature("web")


func _ready() -> void:
	_ensure_buses()
	_load_enemy_catalog()
	_preload_sfx_cache()
	_bgm = AudioStreamPlayer.new()
	_bgm.name = "BgmPlayer"
	_bgm.bus = "BGM"
	# Always STREAM for long music. Never register ~4MB MP3s as SAMPLE on web —
	# that decompresses whole tracks into PCM and OOMs (startup hitch → tab crash).
	# Threaded web export keeps STREAM mixing off the game frame (see export_presets).
	_bgm.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_bgm)
	_bgm.finished.connect(_on_bgm_finished)
	_finished_connected = true

	_ambience = AudioStreamPlayer.new()
	_ambience.name = "AmbiencePlayer"
	_ambience.bus = "SFX"
	# Looping bed as SAMPLE so it does not share the STREAM mixer with BGM.
	if _is_web():
		_ambience.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	add_child(_ambience)

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		p.bus = "SFX"
		# Short one-shots: Sample path avoids STREAM buffer churn that can glitch BGM on web.
		if _is_web():
			p.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(p)
		_sfx_players.append(p)

	_apply_volumes()
	# Hold-position resume if a STREAM underrun still stalls playback.
	set_process(true)
	# Browser autoplay: wait for first user gesture. Desktop plays right away.
	_unlocked = not _is_web()
	set_process_input(_is_web())


func _preload_sfx_cache() -> void:
	_sfx_stream_cache.clear()
	for id in SFX_PATHS.keys():
		_cache_sfx_stream(str(id), str(SFX_PATHS[id]))
	for id in SKILL_SFX_PATHS.keys():
		_cache_sfx_stream(str(id), str(SKILL_SFX_PATHS[id]))
	for family in HIT_SFX_TAKES:
		for take in int(HIT_SFX_TAKES[family]):
			_cache_sfx_stream("hit_%s%d" % [family, take + 1], _hit_sfx_path("%s%d" % [family, take + 1]))


func _cache_sfx_stream(id: String, path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if s:
		_sfx_stream_cache[id] = s
		_register_sample(s)


func _register_sample(stream: AudioStream) -> void:
	## Web SAMPLE voices hitch if registration happens on first play (main thread).
	## Pre-register at boot / voice warm-up so clicks and hits stay off the BGM mixer.
	if stream == null or not _is_web():
		return
	if AudioServer.has_method("register_stream_as_sample"):
		AudioServer.call("register_stream_as_sample", stream)


func _ensure_buses() -> void:
	if AudioServer.get_bus_index("BGM") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "BGM")
		AudioServer.set_bus_send(AudioServer.get_bus_index("BGM"), "Master")
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		AudioServer.set_bus_send(AudioServer.get_bus_index("SFX"), "Master")


func _input(event: InputEvent) -> void:
	## Browser autoplay: catch gestures. Do NOT mark handled — Buttons still need the click.
	var pressed: bool = false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		pressed = true
	elif event is InputEventKey and (event as InputEventKey).pressed:
		pressed = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pressed = true
	if not pressed:
		return
	if not _unlocked:
		unlock_audio()
		return
	# Only revive when BGM is actually silent. Never re-kick on every UI click/SFX.
	if _is_web() and _bgm_needs_revive():
		ensure_bgm_audible()


func _bgm_needs_revive() -> bool:
	if _bgm == null or _current_bgm == "":
		return _pending_bgm != "" or _pending_combat_intensity != ""
	if _bgm.stream == null:
		return true
	if _bgm.stream_paused:
		return true
	if not _bgm.playing:
		return true
	if not _switching and _bgm.volume_db < -20.0:
		return true
	return false


func _resume_web_audio_context() -> void:
	if not _is_web():
		return
	if Engine.has_singleton("JavaScriptBridge"):
		JavaScriptBridge.eval(
			"""
			(function(){
			  try {
			    if (typeof GodotAudio !== 'undefined' && GodotAudio.ctx && GodotAudio.ctx.resume) {
			      GodotAudio.ctx.resume();
			    }
			    if (typeof window !== 'undefined' && window.GodotAudio && window.GodotAudio.ctx) {
			      window.GodotAudio.ctx.resume();
			    }
			  } catch (e) {}
			})();
			""",
			true
		)


func unlock_audio() -> void:
	_resume_web_audio_context()
	if _unlocked:
		if _bgm_needs_revive():
			ensure_bgm_audible()
		return
	_unlocked = true
	# Web: keep _input so a later gesture can revive a truly silent BGM. Desktop: one-shot.
	if not _is_web():
		set_process_input(false)
	if _pending_combat_intensity != "":
		var intensity := _pending_combat_intensity
		_pending_combat_intensity = ""
		_apply_combat_intensity(intensity, true)
	elif _pending_bgm != "":
		var pending := _pending_bgm
		_pending_bgm = ""
		if pending == "hunt":
			_play_hunt_bgm(true)
		elif pending == "combat":
			_play_battle_bgm(true)
		elif pending == "mission":
			_play_mission_bgm(true)
		elif pending == "mission_boss":
			_play_mission_boss_bgm(true)
		else:
			play_bgm(pending, true)
	if _pending_ambience:
		_pending_ambience = false
		ensure_combat_ambience()
	ensure_bgm_audible()


func is_unlocked() -> bool:
	return _unlocked


func _process(_delta: float) -> void:
	if _bgm == null or _switching:
		return
	if _bgm.playing and not _bgm.stream_paused:
		var pos := _bgm.get_playback_position()
		if pos > 0.05:
			_bgm_hold_pos = pos
			if _bgm.volume_db > -12.0:
				_bgm_audible_confirmed = true
		return
	# A stalled stream (web buffer underrun) should continue, not restart from 0.
	if _bgm.stream_paused or _bgm.stream == null or _current_bgm == "":
		return
	var now := Time.get_ticks_msec()
	if now - _last_bgm_resume_msec < 1200:
		return
	_last_bgm_resume_msec = now
	_bgm.play(_bgm_hold_pos if _bgm_hold_pos > 0.05 else 0.0)


func ensure_bgm_audible() -> void:
	## Fix "SFX works, BGM silent" on web without SAMPLE-decoding whole MP3s.
	## Resume AudioContext, clear pause, unstick fade volume, replay if needed.
	## Must NOT run on every SFX — that restarts STREAM playback and sounds like a cut.
	if not _unlocked or _bgm == null:
		return
	if not _bgm_needs_revive() and _bgm_audible_confirmed:
		return
	var now := Time.get_ticks_msec()
	# Debounce: SFX spam must not restart BGM every frame.
	if now - _last_bgm_kick_msec < 400:
		return
	_last_bgm_kick_msec = now
	_resume_web_audio_context()
	if _bgm.stream == null:
		if _pending_combat_intensity != "":
			var intensity := _pending_combat_intensity
			_pending_combat_intensity = ""
			_apply_combat_intensity(intensity, true)
		elif _pending_bgm != "":
			var pending := _pending_bgm
			_pending_bgm = ""
			if pending == "hunt":
				_play_hunt_bgm(true)
			elif pending == "combat":
				_play_battle_bgm(true)
			elif pending == "mission":
				_play_mission_bgm(true)
			elif pending == "mission_boss":
				_play_mission_boss_bgm(true)
			else:
				play_bgm(pending, true)
		return
	_bgm.stream_paused = false
	# Hit-stop slows Tweens → BGM can sit at -40 dB for a long time. Unstick when not fading out.
	if not _switching and _bgm.volume_db < -6.0:
		_kill_fade()
		_bgm.volume_db = 0.0
		_switching = false
	elif _switching and _bgm.volume_db < -35.0:
		# Fade stuck (time_scale): snap audible.
		_kill_fade()
		_bgm.volume_db = 0.0
		_switching = false
	if not _bgm.playing:
		var pos := _bgm_hold_pos
		if pos <= 0.05:
			pos = _bgm.get_playback_position()
		_bgm.play(pos if pos > 0.05 else 0.0)
	elif _bgm.get_playback_position() > 0.05 and _bgm.volume_db > -12.0:
		_bgm_audible_confirmed = true


func set_bgm_volume(linear: float) -> void:
	bgm_linear = clampf(linear, 0.0, 1.0)
	_apply_volumes()


func set_sfx_volume(linear: float) -> void:
	sfx_linear = clampf(linear, 0.0, 1.0)
	_apply_volumes()


## Duck BGM under the post-fight summary without stopping or seeking the track.
func set_battle_summary_duck(enabled: bool) -> void:
	if _battle_summary_duck == enabled:
		return
	_battle_summary_duck = enabled
	_apply_volumes()


func is_battle_summary_duck() -> bool:
	return _battle_summary_duck


func clear_battle_summary_duck() -> void:
	if not _battle_summary_duck:
		return
	_battle_summary_duck = false
	_apply_volumes()


func _apply_volumes() -> void:
	var bi := AudioServer.get_bus_index("BGM")
	var si := AudioServer.get_bus_index("SFX")
	if bi >= 0:
		var bgm_v := bgm_linear
		if _battle_summary_duck:
			bgm_v *= BATTLE_SUMMARY_DUCK
		AudioServer.set_bus_volume_db(bi, _linear_to_db(bgm_v))
	if si >= 0:
		# User SFX level + fixed headroom so stacked hits do not clip into BGM.
		AudioServer.set_bus_volume_db(si, _linear_to_db(sfx_linear) + SFX_BUS_HEADROOM_DB)
	# Keep BGM player volume at unity unless mid-fade; bus owns user volume.
	# Never rewrite BGM volume from SFX volume changes while fading.
	if _bgm and not _switching:
		_bgm.volume_db = 0.0


func _linear_to_db(v: float) -> float:
	if v <= 0.0001:
		return -80.0
	return linear_to_db(v)


func play_bgm(track: String, force: bool = false) -> void:
	if not BGM_PATHS.has(track):
		push_warning("AudioManager: unknown BGM '%s'" % track)
		return
	# Explicit single-track play leaves situational combat rotation (town, legacy "combat", etc.).
	_leave_combat_music_mode()
	if not _unlocked:
		_pending_bgm = track
		_pending_combat_intensity = ""
		return
	if not force and _current_bgm == track and _bgm.playing and not _bgm.stream_paused:
		return
	# force=true → restart from 0 even if same track (town/hunt zone re-entry).
	_switch_to_track(track, true, true, force)


func stop_bgm() -> void:
	_kill_fade()
	_leave_combat_music_mode()
	_pending_bgm = ""
	_pending_combat_intensity = ""
	_current_bgm = ""
	_switching = false
	if _bgm:
		_bgm.stream_paused = false
		_bgm.volume_db = 0.0
		_bgm.stop()


func pause_bgm() -> void:
	if _bgm and _bgm.playing:
		_bgm.stream_paused = true


func resume_bgm() -> void:
	if _bgm and _bgm.stream:
		_bgm.stream_paused = false
		if not _bgm.playing:
			_bgm.play()
	elif _pending_bgm != "" or _pending_combat_intensity != "":
		# Gesture may have unlocked after a deferred combat enter — flush pending.
		if not _unlocked:
			return
		if _pending_combat_intensity != "":
			var intensity := _pending_combat_intensity
			_pending_combat_intensity = ""
			_apply_combat_intensity(intensity, true)
		elif _pending_bgm != "":
			var pending := _pending_bgm
			_pending_bgm = ""
			if pending == "hunt":
				_play_hunt_bgm(true)
			elif pending == "combat":
				_play_battle_bgm(true)
			elif pending == "mission":
				_play_mission_bgm(true)
			elif pending == "mission_boss":
				_play_mission_boss_bgm(true)
			else:
				play_bgm(pending, true)


func play_sfx(id: String, volume_scale: float = 1.0) -> void:
	## SFX must never seek/stop/kick BGM. UI unlock is enough on first gesture.
	_play_sfx_voice(id, volume_scale)


func _sfx_path(id: String) -> String:
	if SFX_PATHS.has(id):
		return str(SFX_PATHS[id])
	if SKILL_SFX_PATHS.has(id):
		return str(SKILL_SFX_PATHS[id])
	if id.begins_with("hit_"):
		return _hit_sfx_path(id.trim_prefix("hit_"))
	return ""


func _hit_sfx_path(take: String) -> String:
	return HIT_SFX_DIR + take + ".wav"


func _play_sfx_voice(id: String, volume_scale: float, pitch: float = 1.0) -> void:
	if _sfx_path(id) == "":
		return
	# Soft unlock on first SFX from a button (user already interacted).
	# unlock_audio must never stop/seek BGM when already unlocked.
	if not _unlocked:
		unlock_audio()
	var p := _acquire_sfx_player()
	var stream := _stream_for_player(p, id)
	if stream == null:
		return
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = _linear_to_db(clampf(volume_scale, 0.0, 1.2))
	p.play()


func _stream_for_player(p: AudioStreamPlayer, id: String) -> AudioStream:
	## One duplicate per voice. Reusing it avoids allocating a WAV on every hit,
	## which stalls the web audio thread and chops the music.
	## Hunt hits have many takes: every voice shares the one registered at boot.
	if id.begins_with("hit_"):
		return _sfx_stream_for(id)
	var key := "sfx_%s" % id
	if p.has_meta(key):
		return p.get_meta(key) as AudioStream
	var base := _sfx_stream_for(id)
	if base == null:
		return null
	var copy := base.duplicate()
	_register_sample(copy)
	p.set_meta(key, copy)
	return copy


func _sfx_stream_for(id: String) -> AudioStream:
	if _sfx_stream_cache.has(id):
		return _sfx_stream_cache[id] as AudioStream
	var path: String = _sfx_path(id)
	if path == "" or not ResourceLoader.exists(path):
		push_warning("AudioManager: missing SFX %s" % path)
		return null
	var s: AudioStream = load(path)
	if s:
		_sfx_stream_cache[id] = s
		_register_sample(s)
	return s


func _acquire_sfx_player() -> AudioStreamPlayer:
	# Prefer an idle voice so we do not cut overlapping hits mid-play.
	for i in _sfx_players.size():
		var idx := (_sfx_idx + i) % _sfx_players.size()
		var cand: AudioStreamPlayer = _sfx_players[idx]
		if not cand.playing:
			_sfx_idx = (idx + 1) % _sfx_players.size()
			return cand
	# All busy: steal the next round-robin voice only.
	var p: AudioStreamPlayer = _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	p.stop()
	return p


func play_ui_click() -> void:
	play_sfx("ui_click", 0.7)


func play_hit() -> void:
	_play_combat_sfx("hit", HIT_SFX_VOLUME)


func _play_hit_take(family: String, volume_scale: float) -> void:
	var id := "hit_%s%d" % [family, randi() % int(HIT_SFX_TAKES[family]) + 1]
	last_hunt_hit_ids.append(id)
	_play_sfx_voice(id, volume_scale, randf_range(1.0 - HIT_PITCH_SPREAD, 1.0 + HIT_PITCH_SPREAD))


func play_hunt_hit(family: String, level: String) -> void:
	## One hit voice per 90 ms, like the siege. A harder hit may cut in sooner, so it is never lost
	## behind a light one. Criticals and kills add their own accent on top.
	## An empty family plays the accent alone: the skill already sounded on its target.
	var now := Time.get_ticks_msec()
	var rank := maxi(0, HIT_LEVELS.find(level))
	var gap := now - _last_combat_sfx_msec
	last_hunt_hit_ids.clear()
	if family != "" and (gap >= 90 or (rank > _last_hit_rank and gap >= 30)):
		_last_combat_sfx_msec = now
		_last_hit_rank = rank
		_play_hit_take(family, HIT_LEVEL_VOLUME[rank])
	if rank >= 2 and now - _last_accent_msec >= 120:
		_last_accent_msec = now
		_play_hit_take(level, HIT_ACCENT_VOLUME)


func play_hunt_shot() -> void:
	_play_hit_take("shot", 0.55)


func play_hunt_fall() -> void:
	_play_hit_take("fall", 0.6)


func play_magic() -> void:
	_play_combat_sfx("magic", MAGIC_SFX_VOLUME)


func skill_voice_is_female(member_id: String, job: String) -> bool:
	if FEMALE_MEMBER_IDS.has(member_id):
		return true
	if MALE_MEMBER_IDS.has(member_id):
		return false
	## Recruits have no portrait gender. Healers and mages use the female bank.
	return job == "healer" or job == "mage"


func skill_voice_ids(member_id: String, job: String, skill_id: String) -> Array[String]:
	var ids: Array[String] = []
	if skill_voice_is_female(member_id, job):
		var bank := str(FEMALE_VOICE_BANK.get(member_id, "f2" if job == "healer" else "f3" if job == "mage" else "f1"))
		match skill_id:
			"SK_HLR_001":
				ids.assign(["%s_heal" % bank, "%s_cure" % bank])
			"SK_HLR_002":
				ids.assign(["%s_cure" % bank, "%s_heal" % bank])
			"SK_HLR_003":
				ids.assign(["%s_heal" % bank])
			"SK_MAG_002":
				ids.assign(["%s_fire" % bank])
			"SK_MAG_003":
				ids.assign(["%s_ice" % bank, "%s_freeze" % bank])
			"SK_MAG_001":
				ids.assign(["%s_attack1" % bank, "%s_attack2" % bank, "%s_attack3" % bank])
			_:
				ids.assign(["%s_attack1" % bank, "%s_attack2" % bank, "%s_attack3" % bank])
		return ids
	match skill_id:
		"SK_TNK_001":
			ids.assign(["m_defend1", "m_defend2", "m_hut1"])
		"SK_TNK_002":
			ids.assign(["m_attack2", "m_attack3", "m_hup2"])
		"SK_TNK_003":
			ids.assign(["m_hup1", "m_hup3", "m_defend1"])
		"SK_DPS_001":
			ids.assign(["m_lightattack1", "m_lightattack2", "m_lightattack3", "m_lightattack4"])
		"SK_DPS_002":
			ids.assign(["m_attack1", "m_attack3", "m_attack4"])
		"SK_DPS_003":
			ids.assign(["m_heavyattack1", "m_heavyattack3", "m_crit1"])
		"SK_LRD_001":
			ids.assign(["m_attack1", "m_hup3"])
		"SK_LRD_002":
			ids.assign(["m_defend1", "m_hut2"])
		"SK_LRD_003":
			ids.assign(["m_heavyattack2", "m_crit2"])
		"SK_HLR_001", "SK_HLR_002", "SK_HLR_003":
			ids.assign(["m_hup3", "m_hut2"])
		"SK_MAG_001", "SK_MAG_002", "SK_MAG_003":
			ids.assign(["m_attack4", "m_hup1"])
		_:
			ids.assign(["m_attack1", "m_lightattack2"])
	return ids


func skill_fx_ids(skill_id: String) -> Array[String]:
	var ids: Array[String] = []
	match skill_id:
		"SK_MAG_002":
			ids.assign(["fx_release1", "fx_release2", "fx_release3"])
		"SK_MAG_001", "SK_MAG_003", "SK_HLR_001", "SK_HLR_002", "SK_HLR_003":
			ids.assign(["fx_whoosh1", "fx_whoosh2", "fx_whoosh3"])
		_:
			pass
	return ids


func combat_effort_ids(member_id: String, job: String) -> Array[String]:
	## Basic-attack shouts. Same voice banks as skills, attack clips only.
	return skill_voice_ids(member_id, job, "")


func play_combat_effort(member_id: String, job: String) -> void:
	## Kiai on a basic swing. Per-member gap keeps a full party from shouting every frame.
	var now := Time.get_ticks_msec()
	var key := member_id if member_id != "" else job
	if _last_effort_by_member.has(key) and now - int(_last_effort_by_member[key]) < 900:
		return
	if _last_effort_msec > 0 and now - _last_effort_msec < 140:
		return
	var ids := combat_effort_ids(member_id, job)
	if ids.is_empty():
		return
	_last_effort_msec = now
	_last_effort_by_member[key] = now
	last_combat_effort_id = ids[randi() % ids.size()]
	_play_sfx_voice(last_combat_effort_id, SKILL_VOICE_VOLUME)


func play_bomb_burst() -> void:
	## One boom per blast. Not throttled with hit SFX, so staggered bombs can overlap.
	last_bomb_burst_id = str(BOMB_BURST_IDS[randi() % BOMB_BURST_IDS.size()])
	_play_sfx_voice(last_bomb_burst_id, BOMB_BURST_VOLUME)


func play_skill_cast(member_id: String, job: String, skill_id: String) -> void:
	## Cast shout plus, for spells, a short magic effect. Shouts stay loud enough to clear the combat bed.
	## Separate from the hit throttle so a swing does not swallow the skill sound.
	var now := Time.get_ticks_msec()
	if now - _last_skill_sfx_msec < 70:
		return
	_last_skill_sfx_msec = now
	last_skill_voice_id = ""
	last_skill_fx_id = ""
	var fx_ids := skill_fx_ids(skill_id)
	if not fx_ids.is_empty():
		last_skill_fx_id = fx_ids[randi() % fx_ids.size()]
		_play_sfx_voice(last_skill_fx_id, SKILL_FX_VOLUME)
	var voice_ids := skill_voice_ids(member_id, job, skill_id)
	if voice_ids.is_empty():
		return
	last_skill_voice_id = voice_ids[randi() % voice_ids.size()]
	_play_sfx_voice(last_skill_voice_id, SKILL_VOICE_VOLUME)


func play_skill_target(kind: String, gap_msec: int = 80, volume: float = SKILL_TARGET_VOLUME) -> void:
	## One sound per skill, however many targets it reached in the same moment.
	## Crowded battles ask for a longer gap, which also keeps different sounds apart.
	var id := "target_%s" % kind
	if not SKILL_SFX_PATHS.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_skill_target_msec.get(id, -1000)) < gap_msec:
		return
	if gap_msec > 80 and now - int(_last_skill_target_msec.get("any", -1000)) < 150:
		return
	_last_skill_target_msec["any"] = now
	_last_skill_target_msec[id] = now
	last_skill_target_id = id
	_play_sfx_voice(id, volume)


func _play_combat_sfx(id: String, volume_scale: float) -> void:
	## Siege fields dozens of swings a second. One combat voice at a time keeps
	## the BGM stream from underrunning on the web export.
	var now := Time.get_ticks_msec()
	if now - _last_combat_sfx_msec < 90:
		return
	_last_combat_sfx_msec = now
	_play_sfx_voice(id, volume_scale)


func play_equip() -> void:
	play_sfx("equip", 0.8)


func start_combat_ambience() -> void:
	## Public alias — ensures loop without restarting if already running.
	ensure_combat_ambience()


func ensure_combat_ambience(force_restart: bool = false) -> void:
	if not force_restart and _ambience and _ambience.playing and _ambience.stream != null:
		_pending_ambience = false
		return
	var path: String = SFX_PATHS["ambience"]
	if not ResourceLoader.exists(path):
		return
	var base: AudioStream = _sfx_stream_for("ambience")
	if base == null:
		base = load(path) as AudioStream
		if base:
			_register_sample(base)
	if base == null:
		return
	var stream: AudioStream = base.duplicate()
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_register_sample(stream)
	if _ambience.playing:
		_ambience.stop()
	_ambience.stream = stream
	_ambience.volume_db = _linear_to_db(AMBIENCE_VOL_SCALE)
	if not _unlocked:
		_pending_ambience = true
		return
	_pending_ambience = false
	_ambience.play()


func stop_combat_ambience() -> void:
	_pending_ambience = false
	if _ambience:
		_ambience.stop()


func on_enter_title() -> void:
	stop_combat_ambience()
	_leave_combat_music_mode()
	play_bgm("title")


func on_enter_town() -> void:
	stop_combat_ambience()
	_leave_combat_music_mode()
	# Keep town theme position when returning from facilities (shop/blacksmith/etc.).
	# Hunt/title → town still starts from 0 because the track changes.
	# Explicit play_bgm("town", true) remains available for forced restarts.
	play_bgm("town", false)


func on_enter_castle() -> void:
	## Castle hub / castle facilities. Keep position when hopping shop → hall.
	stop_combat_ambience()
	_leave_combat_music_mode()
	play_bgm("castle", false)


func on_enter_world_map() -> void:
	stop_combat_ambience()
	_leave_combat_music_mode()
	play_bgm("world_map", true)


func on_enter_facility() -> void:
	# Village facilities keep the town bed. Castle facilities keep the castle bed.
	stop_combat_ambience()
	_leave_combat_music_mode()
	if _hub_is_castle():
		play_bgm("castle", false)
	else:
		play_bgm("town", false)


func _hub_is_castle() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	return str(tree.root.get_meta("hub_kind", "town")) == "castle"


func on_enter_siege() -> void:
	## One looping battle bed. No playlist handoff, so the track does not cut
	## every time a song ends, and facility/town music is not reused here.
	stop_combat_ambience()
	_leave_combat_music_mode()
	_combat_mode = "siege"
	if not _unlocked:
		_pending_combat_intensity = ""
		_pending_bgm = "combat"
		return
	if _current_bgm == "combat" and _bgm and (_bgm.playing or _switching):
		return
	_switch_to_track("combat", true, true, false)


## Credits screen, opened from the title.
func on_enter_credits() -> void:
	stop_combat_ambience()
	_leave_combat_music_mode()
	play_bgm("credits", true)


func on_enter_combat(restart_bgm: bool = false) -> void:
	## restart_bgm=true: town→hunt / dungeon floor entry — start BGM at 0.
	## restart_bgm=false: hunt internal room travel — keep playback position.
	## Hunt exploration and hunt-goal bosses stay on hunting_ground MP3.
	## Uncleared non-boss hunt fights use the pre-#76 battle MP3 (Tobitate).
	## Dungeon floors keep the OGG shuffle / F5 / F10 boss MP3.
	## Mission runs use the supplied mission MP3. The boss tile switches to the arena track.
	if _bgm:
		_bgm.stream_paused = false
	if _is_mission_context():
		if _mission_boss_fight_active():
			_play_mission_boss_bgm(restart_bgm)
		else:
			_play_mission_bgm(restart_bgm)
		ensure_combat_ambience(restart_bgm)
		return
	if _is_hunt_context():
		if _hunt_nonboss_fight_active():
			_play_battle_bgm(restart_bgm)
		else:
			_play_hunt_bgm(restart_bgm)
		ensure_combat_ambience(restart_bgm)
		return
	var intensity := resolve_combat_intensity()
	_apply_combat_intensity(intensity, restart_bgm)
	ensure_combat_ambience(restart_bgm)


func _is_mission_context() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	return str(tree.root.get_meta("mission_quest_id", "")) != ""


func _mission_boss_fight_active() -> bool:
	## Final mission tile carries boss_id. A cleared boss tile is no longer the fight.
	if GameState == null:
		return false
	var tile: Dictionary = GameState.mission_current_tile_def()
	if tile.is_empty() or bool(tile.get("cleared", false)):
		return false
	return str(tile.get("boss_id", "")) != ""


func _is_hunt_context() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var hunt_id := str(tree.root.get_meta("hunt_id", ""))
	var dungeon_id := str(tree.root.get_meta("dungeon_id", ""))
	return hunt_id != "" and dungeon_id == ""


func _hunt_nonboss_fight_active() -> bool:
	## Cleared rooms and missing maps are exploration. Hunt-goal bosses keep the hunt bed.
	if GameState == null:
		return false
	var room: Dictionary = GameState.get_current_hunt_room()
	if room.is_empty():
		return false
	if bool(room.get("cleared", false)):
		return false
	var rtype := str(room.get("room_type", ""))
	var kind := str(room.get("boss_kind", ""))
	if bool(room.get("boss_flag", false)) or rtype == "boss" or kind == "hunt_goal":
		return false
	return true


func _play_hunt_bgm(restart: bool) -> void:
	## Hunting grounds exploration: dedicated MP3 loop. Never fall through to OGG playlist.
	if not _unlocked:
		_pending_combat_intensity = ""
		_pending_bgm = "hunt"
		_combat_mode = "hunt"
		return
	if not restart and _combat_mode == "hunt" and _current_bgm == "hunt" and _bgm and (_bgm.playing or _switching):
		return
	_leave_combat_music_mode()
	_combat_mode = "hunt"
	_switch_to_track("hunt", true, true, restart)
	print("AudioManager: hunt BGM key=hunt path=%s restart=%s" % [BGM_PATHS["hunt"], restart])


func _play_mission_boss_bgm(restart: bool) -> void:
	## Boss tile only. Start from the top when arriving from a normal mission tile.
	if not _unlocked:
		_pending_combat_intensity = ""
		_pending_bgm = "mission_boss"
		_combat_mode = "mission_boss"
		return
	if not restart and _combat_mode == "mission_boss" and _current_bgm == "mission_boss" and _bgm and (_bgm.playing or _switching):
		return
	var start_over := restart or _current_bgm != "mission_boss"
	_leave_combat_music_mode()
	_combat_mode = "mission_boss"
	_switch_to_track("mission_boss", true, true, start_over)
	print("AudioManager: mission boss BGM key=mission_boss path=%s restart=%s" % [BGM_PATHS["mission_boss"], start_over])


func _play_mission_bgm(restart: bool) -> void:
	## Looping recorded track for normal mission tiles. Boss tiles use mission_boss.
	## Tile advances pass restart=false so the song keeps its place.
	if not _unlocked:
		_pending_combat_intensity = ""
		_pending_bgm = "mission"
		_combat_mode = "mission"
		return
	if not restart and _combat_mode == "mission" and _current_bgm == "mission" and _bgm and (_bgm.playing or _switching):
		return
	_leave_combat_music_mode()
	_combat_mode = "mission"
	_switch_to_track("mission", true, true, restart)
	print("AudioManager: mission BGM key=mission path=%s restart=%s" % [BGM_PATHS["mission"], restart])


func _play_battle_bgm(restart: bool) -> void:
	## Restored pre-#76 battle loop (tobitate_aoi_sora.mp3). Not used for bosses.
	if not _unlocked:
		_pending_combat_intensity = ""
		_pending_bgm = "combat"
		_combat_mode = "battle"
		return
	if not restart and _combat_mode == "battle" and _current_bgm == "combat" and _bgm and (_bgm.playing or _switching):
		return
	_leave_combat_music_mode()
	_combat_mode = "battle"
	_switch_to_track("combat", true, true, restart)
	print("AudioManager: battle BGM key=combat path=%s restart=%s" % [BGM_PATHS["combat"], restart])


func get_bgm_playback_position() -> float:
	if _bgm == null or not _bgm.playing:
		return -1.0
	return _bgm.get_playback_position()


## final > mid > elite > normal — uses only existing BGM_PATHS tracks.
func resolve_combat_intensity() -> String:
	var tree := get_tree()
	if tree == null:
		return "normal"
	var dungeon_id := str(tree.root.get_meta("dungeon_id", ""))
	var floor := int(tree.root.get_meta("dungeon_floor", 0))
	# --- Dungeon vertical floors ---
	if dungeon_id != "" and floor > 0 and GameState != null:
		var fdef: Dictionary = GameState.get_dungeon_floor_def(dungeon_id, floor)
		if not fdef.is_empty():
			var boss := str(fdef.get("boss", ""))
			if boss == "final":
				return "final"
			if boss == "mid":
				return "mid"
			var tier := _highest_enemy_tier(fdef.get("enemies", []))
			if tier == "boss_final":
				return "final"
			if tier == "boss_mid":
				return "mid"
			if tier == "elite":
				return "elite"
			return "normal"
	# --- Hunting maze current room (real room_type / boss_flag only) ---
	if GameState != null:
		var room: Dictionary = GameState.get_current_hunt_room()
		if not room.is_empty():
			var rtype := str(room.get("room_type", ""))
			var kind := str(room.get("boss_kind", ""))
			if bool(room.get("boss_flag", false)) or rtype == "boss" or kind == "hunt_goal":
				# Hunt goal boss = expedition finale → final intensity track.
				return "final"
			if rtype == "elite":
				return "elite"
			var hunt_tier := _highest_enemy_tier(room.get("monsters", []))
			if hunt_tier == "boss_final":
				return "final"
			if hunt_tier == "boss_mid":
				return "mid"
			if hunt_tier == "elite":
				return "elite"
	return "normal"


func _apply_combat_intensity(intensity: String, force: bool) -> void:
	match intensity:
		"final":
			start_final_boss_bgm(force)
		"mid":
			start_mid_boss_bgm(force)
		"elite":
			start_elite_combat_bgm(force)
		_:
			start_combat_playlist(force)


## Normal combat: rotate playlist; each track plays to natural end, then fades to next.
func start_combat_playlist(force: bool = false) -> void:
	if not _unlocked:
		_pending_combat_intensity = "normal"
		_pending_bgm = ""
		return
	# Same hunt-region intensity: keep current track + playback position.
	# Treat mid-fade (_switching) as still active so room travel cannot restart.
	if not force and _combat_mode == "playlist" and _bgm and (_bgm.playing or _switching):
		return
	_kill_fade()
	_combat_mode = "playlist"
	_rebuild_playlist_queue(true)
	var next := _pop_next_playlist_track()
	if next == "":
		next = "combat_hunting"
	_switch_to_track(next, false, true, force)


## Elite encounter: prefer Metal Drive (loop for the fight).
func start_elite_combat_bgm(force: bool = false) -> void:
	if not _unlocked:
		_pending_combat_intensity = "elite"
		_pending_bgm = ""
		return
	if not force and _combat_mode == "elite" and _current_bgm == "combat_metal" and _bgm.playing:
		return
	_kill_fade()
	_combat_mode = "elite"
	_playlist_queue.clear()
	_switch_to_track("combat_metal", true, true, force)


## Mid boss: Heroic Anthem loop (distinct from final boss intensity).
func start_mid_boss_bgm(force: bool = false) -> void:
	if not _unlocked:
		_pending_combat_intensity = "mid"
		_pending_bgm = ""
		return
	if not force and _combat_mode == "mid" and _current_bgm == "combat_heroic" and _bgm.playing:
		return
	_kill_fade()
	_combat_mode = "mid"
	_playlist_queue.clear()
	_switch_to_track("combat_heroic", true, true, force)


## Final boss: Boss Intensity only — no normal shuffle during the fight.
func start_final_boss_bgm(force: bool = false) -> void:
	if not _unlocked:
		_pending_combat_intensity = "final"
		_pending_bgm = ""
		return
	if not force and _combat_mode == "final" and _current_bgm == "combat_boss" and _bgm.playing:
		return
	_kill_fade()
	_combat_mode = "final"
	_playlist_queue.clear()
	_switch_to_track("combat_boss", true, true, force)


## Backward-compatible alias → final boss track.
func start_boss_combat_bgm(force: bool = false) -> void:
	start_final_boss_bgm(force)


func get_combat_mode() -> String:
	return _combat_mode


func get_current_bgm() -> String:
	return _current_bgm


func get_playlist_queue() -> Array:
	return _playlist_queue.duplicate()


# --- Internals ---------------------------------------------------------------

func _leave_combat_music_mode() -> void:
	_combat_mode = "none"
	_playlist_queue.clear()
	_last_playlist_track = ""
	clear_battle_summary_duck()


## Highest explicit catalog tier among enemy ids. Never invents elite without tier=="elite".
func _highest_enemy_tier(enemy_ids: Array) -> String:
	var best := "normal"
	var rank := {"normal": 0, "elite": 1, "boss_mid": 2, "boss_final": 3}
	for eid in enemy_ids:
		var def := _enemy_def_by_id(str(eid))
		if def.is_empty():
			continue
		var t := str(def.get("tier", "normal"))
		if int(rank.get(t, 0)) > int(rank.get(best, 0)):
			best = t
	return best


func _load_enemy_catalog() -> void:
	var f := FileAccess.open("res://data/combat/enemies.json", FileAccess.READ)
	if f == null:
		_enemy_catalog = []
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		_enemy_catalog = []
		return
	_enemy_catalog = data.get("enemies", [])


func _enemy_def_by_id(enemy_id: String) -> Dictionary:
	if _enemy_catalog.is_empty():
		_load_enemy_catalog()
	for e in _enemy_catalog:
		if str(e.get("id", "")) == enemy_id:
			return e
	return {}


func _rebuild_playlist_queue(fresh_start: bool) -> void:
	var pool: Array[String] = []
	for t in COMBAT_PLAYLIST:
		pool.append(t)
	pool.shuffle()
	if fresh_start and _last_playlist_track != "" and pool.size() > 1 and pool[0] == _last_playlist_track:
		# Avoid starting on the same track that just finished a previous fight.
		var swap_i := 1
		var tmp := pool[0]
		pool[0] = pool[swap_i]
		pool[swap_i] = tmp
	_playlist_queue = pool


func _pop_next_playlist_track() -> String:
	if _playlist_queue.is_empty():
		_rebuild_playlist_queue(false)
		# After full cycle, ensure first != last played.
		if _playlist_queue.size() > 1 and _playlist_queue[0] == _last_playlist_track:
			var tmp := _playlist_queue[0]
			_playlist_queue[0] = _playlist_queue[1]
			_playlist_queue[1] = tmp
	if _playlist_queue.is_empty():
		return ""
	var track: String = _playlist_queue.pop_front()
	# Hard guard: never consecutive identical (shouldn't happen with unique pool).
	if track == _last_playlist_track and not _playlist_queue.is_empty():
		_playlist_queue.append(track)
		track = _playlist_queue.pop_front()
	return track


func _on_bgm_finished() -> void:
	if _combat_mode != "playlist":
		return
	# Natural end: previous stream is already done — clear any stale fade lock,
	# then soft-enter the next track (no mid-track cut).
	_kill_fade()
	_switching = false
	if _bgm:
		_bgm.volume_db = 0.0
	var next := _pop_next_playlist_track()
	if next == "":
		return
	_switch_to_track(next, false, true)


func _kill_fade() -> void:
	if _fade_tween and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = null


func _switch_to_track(track: String, loop: bool, with_fade: bool, restart: bool = false) -> void:
	if not BGM_PATHS.has(track):
		push_warning("AudioManager: unknown BGM '%s'" % track)
		return
	var path: String = BGM_PATHS[track]
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing BGM %s" % path)
		return
	# Identical request while already playing: do not stop/seek/restart (unless restart).
	if (
		not restart
		and _current_bgm == track
		and _bgm
		and _bgm.playing
		and not _bgm.stream_paused
		and not _switching
	):
		return
	_kill_fade()
	_switching = true
	_bgm.stream_paused = false
	# Commit target immediately so callers / playlist bookkeeping see the new track
	# while fade-out of the previous stream is still running.
	var prev := _current_bgm
	_current_bgm = track
	if _combat_mode == "playlist":
		_last_playlist_track = track

	var do_fade_out := with_fade and not restart and _bgm.playing and prev != "" and prev != track
	if do_fade_out:
		_fade_tween = _make_audio_tween()
		_fade_tween.tween_property(_bgm, "volume_db", -40.0, FADE_SEC)
		_fade_tween.tween_callback(func():
			_apply_stream(track, path, loop, false)
			_fade_in()
		)
	else:
		# Same track without restart: keep position.
		if not restart and prev == track and _bgm.playing and _bgm.stream != null:
			_bgm.volume_db = 0.0
			_switching = false
			return
		_apply_stream(track, path, loop, false)
		if with_fade and prev != "" and prev != track and not restart:
			_bgm.volume_db = -40.0
			_fade_in()
		else:
			_bgm.volume_db = 0.0
			_switching = false


func _make_audio_tween() -> Tween:
	var tw := create_tween()
	# Godot 4.3 has no Tween.set_ignore_time_scale. Hit-stop lowers Engine.time_scale;
	# compensate so fade duration stays near wall-clock. ensure_bgm_audible() also
	# unsticks volume if a fade is left near -40 dB.
	var ts := maxf(Engine.time_scale, 0.15)
	tw.set_speed_scale(1.0 / ts)
	return tw


func _apply_stream(track: String, path: String, loop: bool, keep_position: bool = false) -> void:
	var pos_keep := 0.0
	if keep_position and _bgm.stream != null and _bgm.playing:
		pos_keep = _bgm.get_playback_position()
	_bgm.stop()
	var stream: AudioStream = (load(path) as AudioStream).duplicate()
	if stream == null:
		_switching = false
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = (
			AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		)
	_bgm.stream = stream
	if keep_position and pos_keep > 0.05:
		_bgm.play(pos_keep)
	else:
		_bgm.play(0.0)
	_current_bgm = track
	_pending_bgm = ""
	_bgm_audible_confirmed = false
	if _combat_mode == "playlist":
		_last_playlist_track = track
	if _is_web():
		# Second play on next frame — first gesture resume sometimes needs a kick.
		call_deferred("_deferred_bgm_play_kick", keep_position and pos_keep > 0.05, pos_keep)


func _deferred_bgm_play_kick(keep_pos: bool, pos_keep: float) -> void:
	if _bgm == null or _bgm.stream == null:
		return
	_bgm.stream_paused = false
	if not _bgm.playing:
		_bgm.play(pos_keep if keep_pos else 0.0)
	if not _switching:
		_bgm.volume_db = 0.0


func is_bgm_switching() -> bool:
	return _switching


func _fade_in() -> void:
	_kill_fade()
	_bgm.volume_db = -40.0
	_fade_tween = _make_audio_tween()
	_fade_tween.tween_property(_bgm, "volume_db", 0.0, FADE_SEC)
	_fade_tween.tween_callback(func():
		_switching = false
		_bgm.volume_db = 0.0
	)
