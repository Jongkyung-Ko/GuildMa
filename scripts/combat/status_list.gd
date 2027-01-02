class_name StatusList
extends RefCounted

## Every buff and debuff a fighter is under right now, read from the fighter itself.
## EffectNotes tells what has just changed; this tells what still holds.

const I18n = preload("res://scripts/core/i18n.gd")


## [{key, n, sec, good}]. n is null when there is no number. sec is -1 for as long as the lord stands.
static func of(who, lord_command = null) -> Array:
	var out: Array = []
	if who == null or not is_instance_valid(who) or who.is_dead:
		return out
	_add_stats(who, out)
	if who._barrier >= 1.0 and who._barrier_t > 0.0:
		out.append(_row("STATUS_SHIELD", int(round(who._barrier)), who._barrier_t, true))
	if who._socket_regen_t > 0.0:
		out.append(_row("STATUS_REGEN", null, who._socket_regen_t, true))
	if lord_command != null and is_instance_valid(lord_command):
		for r in lord_command._regen:
			if is_same(r.who, who) and r.left > 0.0:
				out.append(_row("STATUS_REGEN", null, r.left, true))
	if who._stun_t > 0.0:
		out.append(_row("STATUS_STUN", null, who._stun_t, false))
	if who._move_slow_t > 0.0 and who._move_slow_mult < 1.0:
		out.append(_row("STATUS_MOVE", _pct(who._move_slow_mult - 1.0), who._move_slow_t, false))
	if who._aspd_slow_t > 0.0 and who._aspd_slow_mult < 1.0:
		out.append(_row("STATUS_ASPD", _pct(who._aspd_slow_mult - 1.0), who._aspd_slow_t, false))
	if who._atk_debuff_t > 0.0 and who._atk_debuff_frac > 0.0:
		out.append(_row("STATUS_ATTACK", _pct(-who._atk_debuff_frac), who._atk_debuff_t, false))
	if who._socket_dot_t > 0.0 and who._socket_dot_dps > 0.0:
		out.append(_row("STATUS_DOT", null, who._socket_dot_t, false))
	return out


static func _add_stats(who, out: Array) -> void:
	## A lord command and the lord's aura never add up, so only the stronger one is listed.
	var aura: Dictionary = who.lord_aura
	var best := {"atk": float(aura.get("atk", 0.0)), "def": float(aura.get("def", 0.0)), "dr": float(aura.get("guard", 0.0))}
	var best_sec := {"atk": -1.0, "def": -1.0, "dr": -1.0}
	for b in who._buffs:
		var sec := float(b.get("t", 0.0))
		if sec <= 0.0:
			continue
		var command: bool = str(b.get("id", "")) in who.LORD_COMMANDS
		if bool(b.get("invuln", false)):
			out.append(_row("STATUS_INVULNERABLE", null, sec, true))
		for stat in [["atk", "STATUS_ATTACK"], ["def", "STATUS_DEFENSE"], ["dr", "STATUS_TAKEN"]]:
			var v := float(b.get("dr" if stat[0] == "dr" else stat[0] + "_bonus", 0.0))
			if v == 0.0:
				continue
			if command:
				if v >= best[stat[0]]:
					best[stat[0]] = v
					best_sec[stat[0]] = sec
			else:
				out.append(_row(stat[1], _pct(-v if stat[0] == "dr" else v), sec, v > 0.0))
		for stat in [["move_bonus", "STATUS_MOVE"], ["aspd_bonus", "STATUS_ASPD"]]:
			var v := float(b.get(stat[0], 0.0))
			if v != 0.0:
				out.append(_row(stat[1], _pct(v), sec, v > 0.0))
		if bool(b.get("slow_immune", false)):
			out.append(_row("STATUS_SLOW_IMMUNE", null, sec, true))
	for stat in [["dr", "STATUS_TAKEN", -1.0], ["def", "STATUS_DEFENSE", 1.0], ["atk", "STATUS_ATTACK", 1.0]]:
		if best[stat[0]] > 0.0:
			out.push_front(_row(stat[1], _pct(best[stat[0]] * stat[2]), best_sec[stat[0]], true))
	if float(aura.get("weaken", 0.0)) > 0.0:
		out.append(_row("STATUS_ATTACK", _pct(-float(aura.weaken)), -1.0, false))


static func _pct(v: float) -> String:
	return "%+d%%" % int(round(v * 100.0))


static func _row(key: String, n, sec: float, good: bool) -> Dictionary:
	return {"key": key, "n": n, "sec": sec, "good": good}


static func text(row: Dictionary) -> String:
	return I18n.t(row.key) + ("" if row.n == null else " %s" % str(row.n))


static func time_text(row: Dictionary) -> String:
	return I18n.t("STATUS_ALWAYS") if row.sec < 0.0 else I18n.t("EFFECT_SEC") % str(maxi(1, int(ceil(row.sec))))


## [{who: name or "" for the whole party, rows}]. An effect everyone shares is listed once.
static func groups(units: Array, lord_command = null) -> Array:
	var living: Array = units.filter(func(u): return u != null and is_instance_valid(u) and not u.is_dead)
	var members: Array = living.filter(func(u): return not u.is_summon)
	var lists := {}
	for u in living:
		lists[u] = of(u, lord_command)
	var shared: Array = []
	if members.size() > 1:
		for row in lists[members[0]].duplicate():
			var same: Array = []
			for u in members:
				for r in lists[u]:
					if _alike(r, row):
						same.append([u, r])
						break
			if same.size() < members.size():
				continue
			shared.append(row)
			for pair in same:
				lists[pair[0]].erase(pair[1])
			## Summons carry party effects too; those need no line of their own.
			for u in living:
				if u.is_summon:
					lists[u] = lists[u].filter(func(r): return not _alike(r, row))
	var out: Array = []
	if not shared.is_empty():
		out.append({"who": "", "rows": _sorted(shared)})
	for u in living:
		if not lists[u].is_empty():
			out.append({"who": str(u.display_name), "rows": _sorted(lists[u])})
	return out


static func _alike(a: Dictionary, b: Dictionary) -> bool:
	return a.key == b.key and a.n == b.n and a.good == b.good and absf(a.sec - b.sec) < 0.6


static func _sorted(rows: Array) -> Array:
	## Debuffs first, then what ends soonest; lasting ones close the list.
	var out := rows.duplicate()
	out.sort_custom(func(a, b):
		if a.good != b.good:
			return b.good
		return (a.sec if a.sec >= 0.0 else 1e9) < (b.sec if b.sec >= 0.0 else 1e9))
	return out
