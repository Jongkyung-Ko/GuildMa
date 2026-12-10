extends SceneTree

## Dense BGM continuity probe under SFX / UI click spam.
## Catches stop/pause/seek/restart glitches that ear-less headless can still observe.
## NOT an acoustic PASS — dummy drivers have no speaker output.

var failed := 0
var passed := 0


func _pass(msg: String) -> void:
	passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	failed += 1
	print("FAIL: ", msg)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var audio: Node = root.get_node_or_null("/root/AudioManager")
	if audio == null:
		print("FAIL: AudioManager missing")
		quit(1)
		return

	audio.call("unlock_audio")
	audio.call("play_bgm", "town", true)
	await process_frame
	await process_frame
	# Let STREAM advance past zero so seek-to-start is detectable.
	for _w in 30:
		await process_frame

	var bgm: AudioStreamPlayer = audio.get("_bgm")
	if bgm == null or bgm.stream == null:
		_fail("BGM player/stream missing after town play")
		_finish()
		return
	_pass("Town BGM stream ready (playing=%s pos=%.3f)" % [bgm.playing, bgm.get_playback_position()])

	# --- Combat hit/magic spam while sampling every frame ---
	var hit_report: Dictionary = await _sample_under_sfx(
		audio, bgm, "combat_hit_magic", "hit_magic", 90, 3
	)
	_judge_sample("combat hit/magic", hit_report)

	# --- UI click spam (the reported click hitch path) ---
	var click_report: Dictionary = await _sample_under_sfx(
		audio, bgm, "ui_click", "ui_click", 120, 2
	)
	_judge_sample("ui_click", click_report)

	# --- Mixed: click + equip + hit in one frame bursts ---
	var mixed_report: Dictionary = await _sample_under_sfx(
		audio, bgm, "mixed", "mixed", 80, 2
	)
	_judge_sample("mixed SFX", mixed_report)

	# ensure_bgm_audible must stay idle while BGM is healthy during SFX.
	var kick_before: int = int(audio.get("_last_bgm_kick_msec"))
	for _i in 40:
		audio.call("play_ui_click")
		audio.call("play_hit")
	await process_frame
	await process_frame
	var kick_after: int = int(audio.get("_last_bgm_kick_msec"))
	if kick_after != kick_before:
		_fail("SFX spam advanced _last_bgm_kick_msec (%d → %d) — BGM kick path ran" % [kick_before, kick_after])
	else:
		_pass("SFX spam did not invoke ensure_bgm_audible kick timer")

	# Playback type isolation still holds after stress.
	if bgm.playback_type != AudioServer.PLAYBACK_TYPE_STREAM:
		_fail("BGM left STREAM mode")
	else:
		_pass("BGM still STREAM after stress")
	var sfx_players = audio.get("_sfx_players")
	if sfx_players is Array and sfx_players.size() > 0:
		var voice: AudioStreamPlayer = sfx_players[0]
		if voice.playback_type != AudioServer.PLAYBACK_TYPE_SAMPLE:
			_fail("SFX voice left SAMPLE mode")
		else:
			_pass("SFX still SAMPLE after stress")

	print("NOTE: No /dev/snd — acoustic ear verification NOT possible in this VM.")
	print("NOTE: Continuity probe checks track/playing/pause/seek only.")
	_finish()


func _fire_sfx(audio: Node, kind: String) -> void:
	match kind:
		"hit_magic":
			audio.call("play_hit")
			audio.call("play_magic")
		"ui_click":
			audio.call("play_ui_click")
		"mixed":
			audio.call("play_ui_click")
			audio.call("play_equip")
			audio.call("play_hit")
		_:
			audio.call("play_ui_click")


func _sample_under_sfx(
	audio: Node,
	bgm: AudioStreamPlayer,
	label: String,
	sfx_kind: String,
	frames: int,
	sfx_every: int
) -> Dictionary:
	var track0 := str(audio.call("get_current_bgm"))
	var samples: Array = []
	var back_jumps := 0
	var not_playing := 0
	var paused_hits := 0
	var hard_resets := 0
	var prev_pos := bgm.get_playback_position()
	var min_pos := prev_pos
	var max_pos := prev_pos
	for i in frames:
		if i % sfx_every == 0:
			_fire_sfx(audio, sfx_kind)
		await process_frame
		var pos := bgm.get_playback_position()
		var playing := bgm.playing
		var paused := bgm.stream_paused
		samples.append({"pos": pos, "playing": playing, "paused": paused})
		if not playing:
			not_playing += 1
		if paused:
			paused_hits += 1
		# Backward jump beyond dither (true seek/restart), ignore tiny float noise.
		if prev_pos > 0.2 and pos + 0.08 < prev_pos:
			back_jumps += 1
		if prev_pos > 0.35 and pos < 0.05:
			hard_resets += 1
		min_pos = minf(min_pos, pos)
		max_pos = maxf(max_pos, pos)
		prev_pos = pos
	var track1 := str(audio.call("get_current_bgm"))
	print(
		"SAMPLE[%s] n=%d track=%s→%s pos[%.3f..%.3f] back_jumps=%d hard_resets=%d not_playing=%d paused=%d"
		% [label, samples.size(), track0, track1, min_pos, max_pos, back_jumps, hard_resets, not_playing, paused_hits]
	)
	return {
		"label": label,
		"track0": track0,
		"track1": track1,
		"back_jumps": back_jumps,
		"hard_resets": hard_resets,
		"not_playing": not_playing,
		"paused_hits": paused_hits,
		"min_pos": min_pos,
		"max_pos": max_pos,
		"advanced": max_pos > min_pos + 0.05 or max_pos > 0.2,
	}


func _judge_sample(name: String, r: Dictionary) -> void:
	if str(r["track0"]) != str(r["track1"]):
		_fail("%s changed BGM track %s → %s" % [name, r["track0"], r["track1"]])
	else:
		_pass("%s kept BGM track=%s" % [name, r["track0"]])
	if int(r["hard_resets"]) > 0:
		_fail("%s hard-reset BGM to start x%d" % [name, int(r["hard_resets"])])
	else:
		_pass("%s no hard reset to 0" % name)
	if int(r["back_jumps"]) > 0:
		_fail("%s BGM position jumped backward x%d" % [name, int(r["back_jumps"])])
	else:
		_pass("%s no backward position jumps" % name)
	if int(r["paused_hits"]) > 0:
		_fail("%s left BGM stream_paused x%d" % [name, int(r["paused_hits"])])
	else:
		_pass("%s never paused BGM" % name)
	if int(r["not_playing"]) > 0:
		_fail("%s BGM not playing for %d frames" % [name, int(r["not_playing"])])
	else:
		_pass("%s BGM stayed playing every sampled frame" % name)
	# Under dummy driver position may stall; only warn.
	if not bool(r["advanced"]):
		print("WARN: %s position barely advanced (dummy driver may stall clocks)" % name)
	else:
		_pass("%s playback position advanced during SFX" % name)


func _finish() -> void:
	print("=== BGM/SFX CONTINUITY: pass=%d fail=%d ===" % [passed, failed])
	if failed == 0:
		print("=== BGM/SFX CONTINUITY VALIDATE: PASS ===")
		quit(0)
	else:
		print("=== BGM/SFX CONTINUITY VALIDATE: FAIL ===")
		quit(1)
