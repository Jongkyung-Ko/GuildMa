extends SceneTree

## Fights the same rooms with each party make-up and tactic, and prints time, HP lost and falls.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/simulate_party_tactics.gd
## ONLY=balanced,fire_run: just these tactics. DETAIL=1: attacks per second of every member. RUNS: battles per row (default 10). HUNT: hunt id. PRESSURE: enemy attack and HP multiplier.

const PARTIES := {
	"탱1 근딜1 마1 힐1": ["tank", "rogue", "mage", "healer"],
	"탱1 근딜2 힐1": ["tank", "rogue", "rogue", "healer"],
	"궁1 마2 힐1": ["archer", "mage", "mage", "healer"],
	"탱1 궁1 마1 힐1": ["tank", "archer", "mage", "healer"],
	"근딜3 힐1": ["rogue", "rogue", "rogue", "healer"],
}

var gs: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	gs = root.get_node("/root/GameState")
	var runs := maxi(1, int(OS.get_environment("RUNS"))) if OS.has_environment("RUNS") else 10
	var hunt := OS.get_environment("HUNT") if OS.has_environment("HUNT") else "beginner_forest"
	var pressure := float(OS.get_environment("PRESSURE")) if OS.has_environment("PRESSURE") else 1.0
	print("| 조합(군주 포함 5명) | 작전 | 승 | 시간(초) | 잃은 HP | 쓰러짐 |\n|---|---|---:|---:|---:|---:|")
	for party: String in PARTIES:
		for tactic: String in PartyTactics.ORDER:
			if OS.has_environment("ONLY") and not OS.get_environment("ONLY").split(",").has(tactic):
				continue
			if PartyTactics.block_reason(tactic, PARTIES[party].map(func(k): return "dps" if k == "rogue" else k)) != "":
				continue
			var sum := [0, 0.0, 0.0, 0]
			for i in runs:
				var got := await _fight(PARTIES[party], tactic, hunt, pressure, i + 1)
				for k in 4:
					sum[k] += got[k]
			print("| %s | %s | %d/%d | %.1f | %.0f%% | %.1f |" % [party, tr(PartyTactics.LABELS[tactic]), sum[0], runs, sum[1] / runs, sum[2] / runs * 100.0, float(sum[3]) / runs])
	quit()


## [won, seconds, share of the party's HP lost, members fallen]
func _fight(kinds: Array, tactic: String, hunt: String, pressure: float, number: int) -> Array:
	seed(number)
	gs.new_game()
	var level := int(gs.get_hunt_def(hunt).get("rec_level", 1))
	var ids: Array = []
	for m in gs.members:
		m["level"] = level
		if m["job"] == "lord":
			ids.append(m["id"])
	## Same people for every row: only the job differs.
	var spare: Array = gs.members.filter(func(m): return m["job"] != "lord")
	for i in kinds.size():
		var donor: Dictionary = spare.filter(func(m): return m["job"] == ("dps" if kinds[i] in ["archer", "rogue"] else kinds[i]) and not ids.has(m["id"]))[0]
		if donor["job"] == "dps":
			donor["sub_job"] = kinds[i]
		donor["grade"] = "B"
		ids.append(donor["id"])
	gs.set_guild_party("p1", ids)
	gs.set_party_tactic("p1", tactic)
	root.get_node("/root/SceneRouter").go_hunt(hunt, true)
	await process_frame
	await process_frame
	var combat := current_scene
	for e in combat.get_enemies():
		e.hp_max *= pressure
		e.hp = e.hp_max
		e.atk *= pressure
		e.matk *= pressure
	var lost := 0.0
	var total := 0.0
	var last := {}
	for a in combat.get_allies():
		total += a.hp_max
		last[a] = a.hp
	var frames := 0
	while combat.get_phase_name() == "fighting" and frames < 60 * 180:
		await process_frame
		frames += 1
		for a in last:
			lost += maxf(0.0, last[a] - a.hp)
			last[a] = a.hp
	if OS.has_environment("DETAIL"):
		for a in last:
			print("  %s %s 공격 %.2f회/초, 남은 HP %.0f%%, MP %.0f%%" % [tactic, PartyTactics.kind(a.job, a.sub_job), a.attacks_started / (frames / 60.0), 100.0 * a.hp / a.hp_max, 100.0 * a.mp / maxf(1.0, a.mp_max)])
	var fallen := 0
	for a in last:
		fallen += int(a.is_dead)
	return [int(combat.get_phase_name() == "victory"), frames / 60.0, lost / total, fallen]
