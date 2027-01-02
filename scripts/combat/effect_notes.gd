class_name EffectNotes
extends RefCounted

## What just changed on a fighter, shown for a moment on its entry in the member list:
## "HP +79", "6초간 방어력 +15%". One colour per kind.
## CombatCharacter.note_effect() adds them. The list ticks and draws them: CombatUI, GuildwarHud
## and the siege side panel.

const I18n = preload("res://scripts/core/i18n.gd")
const SHOW_SEC := 2.5
const BUSY_SEC := 1.0 ## When another note waits.
const FADE_SEC := 0.3
## kind -> [text key, colour, short label key]. Keys with a time take it first.
const LOOK := {
	"heal": ["EFFECT_HP", Color(0.45, 0.92, 0.52), "HP"],
	"mana": ["EFFECT_MP", Color(0.5, 0.74, 1.0), "MP"],
	"attack": ["EFFECT_ATTACK", Color(1.0, 0.58, 0.3), "EFFECT_S_ATTACK"],
	"attack_flat": ["EFFECT_ATTACK_FLAT", Color(1.0, 0.58, 0.3), "EFFECT_S_ATTACK"],
	"defense": ["EFFECT_DEFENSE", Color(1.0, 0.82, 0.38), "EFFECT_S_DEFENSE"],
	"guard": ["EFFECT_GUARD", Color(1.0, 0.66, 0.84), "EFFECT_S_GUARD"],
	"invuln": ["EFFECT_INVULNERABLE", Color(1.0, 0.97, 0.8), "EFFECT_S_INVULNERABLE"],
	"shield": ["EFFECT_SHIELD", Color(0.5, 0.9, 1.0), "EFFECT_S_SHIELD"],
	"taunt": ["EFFECT_TAUNT", Color(1.0, 0.9, 0.3), "EFFECT_S_TAUNT"],
	"slow": ["EFFECT_SLOW", Color(0.8, 0.6, 1.0), "EFFECT_S_SLOW"],
	"damage": ["EFFECT_HP", Color(1.0, 0.47, 0.44), "HP"],
}
const TIMED := ["attack", "defense", "guard", "invuln", "shield", "taunt", "slow"]
const PERCENT := ["attack", "defense", "guard", "slow"]
const NO_AMOUNT := ["invuln", "taunt"]
const SUMMED := ["heal", "mana", "damage"]

## [{kind, amount, sec, t}], the first one is on screen.
var _list: Array = []


func add(kind: String, amount: int, sec: float = 0.0) -> void:
	for n in _list:
		if n.kind == kind:
			## Hits and heals in quick succession add up; a renewed buff just starts over.
			n.amount = n.amount + amount if kind in SUMMED else amount
			n.sec = sec
			n.t = 0.0
			return
	var note := {"kind": kind, "amount": amount, "sec": sec, "t": 0.0}
	if kind != "damage" and not _list.is_empty() and _list[0].kind == "damage":
		_list.push_front(note) ## In a big fight damage never stops, so anything else goes first.
	else:
		_list.append(note)


func tick(delta: float) -> void:
	if _list.is_empty():
		return
	_list[0].t += delta
	if _list[0].t >= (SHOW_SEC if _list.size() == 1 else BUSY_SEC):
		_list.pop_front()


func clear() -> void:
	_list.clear()


func is_empty() -> bool:
	return _list.is_empty()


func text() -> String:
	if _list.is_empty():
		return ""
	var n: Dictionary = _list[0]
	var args: Array = []
	if n.kind in TIMED:
		args.append(String.num(n.sec, 1).trim_suffix(".0"))
	if not n.kind in NO_AMOUNT:
		args.append(n.amount)
	return I18n.t(LOOK[n.kind][0]) % args


## The same note for a small card: {label, value, sec}. Value or sec can be "".
func short() -> Dictionary:
	if _list.is_empty():
		return {}
	var n: Dictionary = _list[0]
	return {
		"label": I18n.t(LOOK[n.kind][2]),
		"value": "" if n.kind in NO_AMOUNT else ("%+d%%" if n.kind in PERCENT else "%+d") % n.amount,
		"sec": I18n.t("EFFECT_SEC") % String.num(n.sec, 1).trim_suffix(".0") if n.kind in TIMED else "",
	}


func color() -> Color:
	if _list.is_empty():
		return Color.WHITE
	var n: Dictionary = _list[0]
	var left: float = (SHOW_SEC if _list.size() == 1 else BUSY_SEC) - n.t
	return Color(LOOK[n.kind][1], clampf(left / FADE_SEC, 0.0, 1.0) if _list.size() == 1 else 1.0)
