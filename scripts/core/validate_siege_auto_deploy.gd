extends SceneTree

## Functional check for siege auto-deploy job mix. Not visual QA.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_siege_auto_deploy.gd

const BattleScript := preload("res://scripts/ui/siege_battle.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle = BattleScript.new()
	battle.setup()
	var note: String = battle.auto_deploy()
	print(note)
	var ok := true
	var seen: Dictionary = {}
	var lo := 99
	var hi := 0
	for gate in battle.GATES:
		var n: int = battle.attackers[gate].size()
		lo = mini(lo, n)
		hi = maxi(hi, n)
		print(gate, " ", n, " ", battle.job_deployed_counts(gate))
		if n <= 0 or n > battle.MAX_PER_GATE:
			push_error("bad count at %s: %d" % [gate, n])
			ok = false
		var counts: Dictionary = battle.job_deployed_counts(gate)
		for job in ["tank", "healer", "mage", "dps"]:
			if int(counts.get(job, 0)) < 1:
				push_error("%s missing %s" % [gate, job])
				ok = false
		for u in battle.attackers[gate]:
			var sid := str(u.get("source_id", ""))
			if seen.has(sid):
				push_error("duplicate %s" % sid)
				ok = false
			seen[sid] = true
			if battle.is_incapacitated(sid):
				push_error("incapacitated deployed %s" % sid)
				ok = false
	if hi - lo > 2:
		push_error("gate counts too uneven: %d..%d" % [lo, hi])
		ok = false
	## A member already on a gate stays there when auto-deploy runs again.
	var held := ""
	var held_gate := "동문"
	if battle.attackers[held_gate].size() > 0:
		held = str(battle.attackers[held_gate][0].get("source_id", ""))
	battle.deploy(held_gate, held)
	battle.deploy("서문", held)
	battle.auto_deploy()
	if battle.gate_of(held) != "서문":
		push_error("manual placement moved: %s at %s" % [held, battle.gate_of(held)])
		ok = false
	print("AUTO_DEPLOY ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
