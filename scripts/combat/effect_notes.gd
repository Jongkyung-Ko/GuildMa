class_name EffectNotes
extends RefCounted

## What just changed on a fighter, shown for a moment beside its name in the right-hand list:
## "HP +79", "6초간 방어력 +15%". One colour per kind. Hunts, dungeons and missions only.
## CombatCharacter.note_effect() adds them, CombatUI draws and ticks them.

const I18n = preload("res://scripts/core/i18n.gd")
const SHOW_SEC := 2.5
const BUSY_SEC := 1.0 ## When another note waits.
const FADE_SEC := 0.3
## kind -> [text key, colour]. Keys with a time take it first.
const LOOK := {
	"heal": ["EFFECT_HP", Color(0.45, 0.92, 0.52)],
	"mana": ["EFFECT_MP", Color(0.5, 0.74, 1.0)],
	"attack": ["EFFECT_ATTACK", Color(1.0, 0.58, 0.3)],
	"attack_flat": ["EFFECT_ATTACK_FLAT", Color(1.0, 0.58, 0.3)],
	"defense": ["EFFECT_DEFENSE", Color(1.0, 0.82, 0.38)],
	"guard": ["EFFECT_GUARD", Color(1.0, 0.66, 0.84)],
	"invuln": ["EFFECT_INVULNERABLE", Color(1.0, 0.97, 0.8)],
	"shield": ["EFFECT_SHIELD", Color(0.5, 0.9, 1.0)],
	"taunt": ["EFFECT_TAUNT", Color(1.0, 0.9, 0.3)],
	"slow": ["EFFECT_SLOW", Color(0.8, 0.6, 1.0)],
	"damage": ["EFFECT_HP", Color(1.0, 0.47, 0.44)],
}
const TIMED := ["attack", "defense", "guard", "invuln", "shield", "taunt", "slow"]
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
	_list.append({"kind": kind, "amount": amount, "sec": sec, "t": 0.0})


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


func color() -> Color:
	if _list.is_empty():
		return Color.WHITE
	var n: Dictionary = _list[0]
	var left: float = (SHOW_SEC if _list.size() == 1 else BUSY_SEC) - n.t
	return Color(LOOK[n.kind][1], clampf(left / FADE_SEC, 0.0, 1.0) if _list.size() == 1 else 1.0)
