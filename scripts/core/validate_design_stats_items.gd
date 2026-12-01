extends SceneTree

## Validates design v1.2 member/monster/item data wiring.
## Run: godot4 --headless --path . -s res://scripts/core/validate_design_stats_items.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== DESIGN STATS/ITEMS RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== DESIGN v1.2 VALIDATION ===")
	var MemberStatCalculator = load("res://scripts/combat/member_stat_calculator.gd")
	var MonsterStatCalculator = load("res://scripts/combat/monster_stat_calculator.gd")
	var ItemRegistry = load("res://scripts/combat/item_registry.gd")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")

	# --- Member job L1 C-grade ---
	var tank: Dictionary = MemberStatCalculator.compute_member({"job": "tank", "level": 1, "grade": "C"})
	if int(round(float(tank.get("hp", 0)))) != 260:
		_fail("tank L1 C HP want 260 got %s" % tank.get("hp"))
	else:
		_pass("tank L1 C HP=260")
	var dps_s: Dictionary = MemberStatCalculator.compute_member({"job": "dps", "level": 1, "grade": "S"})
	if absf(float(dps_s.get("hp", 0)) - 198.0) > 0.01:
		_fail("S DPS L1 HP want 198 got %s" % dps_s.get("hp"))
	else:
		_pass("S DPS L1 HP=198")
	var dps_s_lv2: Dictionary = MemberStatCalculator.compute_member({"job": "dps", "level": 2, "grade": "S"})
	var growth: float = float(dps_s_lv2.get("hp", 0)) - float(dps_s.get("hp", 0))
	if absf(growth - 13.2) > 0.01:
		_fail("S DPS HP growth want 13.2 got %s" % growth)
	else:
		_pass("S DPS growth HP=+13.2")

	var lord: Dictionary = MemberStatCalculator.compute_member({
		"job": "lord", "level": 1,
		"stats": {"str": 10, "int": 10, "vit": 10, "agi": 10, "wis": 10},
	})
	if int(round(float(lord.get("hp", 0)))) != 220 or int(round(float(lord.get("atk", 0)))) != 20:
		_fail("lord base hp/atk want 220/20 got %s/%s" % [lord.get("hp"), lord.get("atk")])
	else:
		_pass("lord base HP=220 ATK=20")

	# Starting party uses design grades
	var members: Array = gs.get("members")
	var jobs_ok := true
	for m in members:
		var job := str(m.get("job", ""))
		if job == "lord":
			continue
		if str(m.get("grade", "")) != "C":
			_fail("starter %s grade should be C" % m.get("id"))
			jobs_ok = false
		var preview: Dictionary = gs.call("compute_combat_preview", m)
		if int(preview.get("hp", 0)) <= 0 or int(preview.get("atk", 0)) <= 0:
			_fail("starter %s preview stats invalid" % m.get("id"))
			jobs_ok = false
	if jobs_ok:
		_pass("starter party grades + combat preview ok")

	# Rare chance clamp
	var p: float = float(MemberStatCalculator.rare_acquire_chance(0.6, "S"))
	if absf(p - 1.0) > 0.001:
		_fail("rare chance clamp want 1.0 got %s" % p)
	else:
		_pass("rare chance clamped at 100%")

	# --- Monster type formula ---
	var mob: Dictionary = MonsterStatCalculator.compute_from_type("melee", 1, "normal")
	if absf(float(mob.get("hp", 0)) - 120.0) > 0.01:
		_fail("melee L1 HP want 120 got %s" % mob.get("hp"))
	else:
		_pass("melee L1 HP=120")
	var elite: Dictionary = MonsterStatCalculator.compute_from_type("melee", 1, "elite")
	if absf(float(elite.get("hp", 0)) - 480.0) > 0.01:
		_fail("elite melee L1 HP want 480 got %s" % elite.get("hp"))
	else:
		_pass("elite melee L1 HP=480")

	# --- Boss overlay ---
	var fenrir: Dictionary = gs.call("get_boss_def", "fenrir") if gs.has_method("get_boss_def") else {}
	if fenrir.is_empty():
		# fallback list
		for b in gs.call("list_bosses"):
			if str(b.get("id")) == "fenrir":
				fenrir = b
				break
	if fenrir.is_empty():
		_fail("fenrir boss missing")
	else:
		if str(fenrir.get("name", "")).find("펜리르") < 0:
			_fail("fenrir name not design: %s" % fenrir.get("name"))
		elif absf(float(fenrir.get("hp", 0)) - 1800.0) > 0.1:
			_fail("fenrir HP want 1800 got %s" % fenrir.get("hp"))
		else:
			_pass("fenrir design HP/name ok")
		var skills: Dictionary = fenrir.get("skills", {})
		if not skills.has("SK_BOS_V01_01"):
			_fail("missing SK_BOS_V01_01")
		else:
			_pass("boss skill id SK_BOS_V01_01 present")
		var phases: Array = fenrir.get("phases", [])
		if phases.size() < 3 or absf(float(phases[1].get("hp_ratio_min", 0)) - 0.4) > 0.001:
			_fail("phase2 threshold should be 0.4")
		else:
			_pass("boss phase thresholds 0.7/0.4")

	# --- Official items ---
	var official: Array = ItemRegistry.all_official_items()
	if official.size() != 16:
		_fail("official items want 16 got %d" % official.size())
	else:
		_pass("official registry size=16")
	var ids: Dictionary = {}
	var icon_ok: bool = true
	for it in official:
		var iid: String = str(it.get("item_id", ""))
		if ids.has(iid):
			_fail("duplicate item_id %s" % iid)
			icon_ok = false
		ids[iid] = true
		var cat: Dictionary = gs.call("get_item", iid)
		if cat.is_empty():
			_fail("catalog missing %s" % iid)
			icon_ok = false
		var icon_path: String = str(it.get("icon_path", ""))
		var res: String = "res://" + icon_path
		if not FileAccess.file_exists(res) and not ResourceLoader.exists(res):
			_fail("icon missing %s" % res)
			icon_ok = false
	if icon_ok:
		_pass("16 item ids unique + catalog + icons")

	var rusty: Dictionary = gs.call("get_item", "ITM_WPN_SWD_001")
	if int(rusty.get("atk", 0)) != 5:
		_fail("rusty sword ATK want 5 got %s" % rusty.get("atk"))
	else:
		_pass("ITM_WPN_SWD_001 ATK+5")
	if rusty.get("price", null) != null:
		_fail("official item price should remain null/미정")
	else:
		_pass("official item price left unset")

	# Shop must not invent prices for draft registry items.
	var shop_weapons: Array = gs.call("shop_items_by_category", "weapon")
	var shop_leak: bool = false
	for it2 in shop_weapons:
		if str(it2.get("id", "")).begins_with("ITM_"):
			_fail("shop listed unpriced official item %s" % it2.get("id"))
			shop_leak = true
	if not shop_leak:
		_pass("shop excludes unpriced official items")

	# Equipment bonus from design modifiers
	var bonus: Dictionary = gs.call("get_equipment_bonuses", {
		"equipment": {"weapon": {"id": "ITM_WPN_SWD_003", "enhance": 0}, "armor": "", "accessory": ""},
	})
	if int(round(float(bonus.get("atk", 0)))) != 12 or int(round(float(bonus.get("crit", 0)))) != 2:
		_fail("gem sword bonus want atk12 crit2 got %s" % bonus)
	else:
		_pass("stat_modifiers ATK/CRIT applied")

	# --- Sprint-1: combat formula + EXP + distinct equip slots ---
	var CombatFormula = load("res://scripts/combat/combat_formula.gd")
	var exp1: int = int(CombatFormula.exp_to_next_level(1))
	var exp2: int = int(CombatFormula.exp_to_next_level(2))
	var exp2_want: int = int(round(100.0 * pow(2.0, 1.65)))
	if exp1 != 100:
		_fail("EXP L1 want 100 got %d" % exp1)
	else:
		_pass("EXP curve L1=100")
	if exp2 != exp2_want:
		_fail("EXP L2 want %d got %d" % [exp2_want, exp2])
	else:
		_pass("EXP curve L2=round(100*2^1.65)")

	var red: float = float(CombatFormula.defense_reduction(100.0, 1))
	if red <= 0.0 or red > 0.65:
		_fail("defense_reduction out of range: %s" % red)
	else:
		_pass("defense_reduction in (0,0.65]")
	if absf(float(CombatFormula.clamp_crit(0.9)) - 0.60) > 0.001:
		_fail("crit cap want 0.60")
	else:
		_pass("crit chance cap 0.60")
	if absf(float(CombatFormula.clamp_dodge(0.9)) - 0.35) > 0.001:
		_fail("dodge cap want 0.35")
	else:
		_pass("dodge chance cap 0.35")

	var shield: Dictionary = gs.call("get_item", "ITM_ARM_SHD_001")
	var helm: Dictionary = gs.call("get_item", "ITM_ARM_HLM_001")
	var body: Dictionary = gs.call("get_item", "ITM_ARM_BDY_001")
	if str(shield.get("slot", "")) != "off":
		_fail("shield slot want off got %s" % shield.get("slot"))
	elif str(helm.get("slot", "")) != "head":
		_fail("helm slot want head got %s" % helm.get("slot"))
	elif str(body.get("slot", "")) != "body":
		_fail("body slot want body got %s" % body.get("slot"))
	else:
		_pass("OFF/HEAD/BODY map to distinct slots")

	var multi: Dictionary = gs.call("get_equipment_bonuses", {
		"equipment": {
			"weapon": {"id": "ITM_WPN_SWD_001", "enhance": 0},
			"off": {"id": "ITM_ARM_SHD_001", "enhance": 0},
			"head": {"id": "ITM_ARM_HLM_001", "enhance": 0},
			"body": {"id": "ITM_ARM_BDY_001", "enhance": 0},
			"accessory": "",
		},
	})
	# Rusty sword ATK+5; shield/helm/body should each contribute DEF (or HP) so total DEF > single-slot era.
	if float(multi.get("atk", 0)) < 5.0:
		_fail("multi-slot atk missing sword: %s" % multi)
	elif float(multi.get("def", 0)) <= 0.0:
		_fail("multi-slot should stack DEF from OFF/HEAD/BODY got %s" % multi)
	else:
		_pass("multi-slot MAIN+OFF+HEAD+BODY bonuses stack")

	# Legacy armor → body migration
	var mig_m := {
		"equipment": {"weapon": "", "armor": {"id": "ITM_ARM_BDY_001", "enhance": 0}, "accessory": ""},
	}
	gs.call("_migrate_member_equipment", mig_m)
	var mig_eq: Dictionary = mig_m.get("equipment", {})
	var body_e: Dictionary = gs.call("_normalize_equip_entry", mig_eq.get("body", ""))
	if str(body_e.get("id", "")) != "ITM_ARM_BDY_001":
		_fail("legacy armor migrate → body failed: %s" % mig_eq)
	else:
		_pass("legacy armor slot migrates to body")

	_finish()
