class_name PartyTactics
extends RefCounted

## Party-wide orders on where to stand and whom to hit. Personal stances still pick
## skills and healing. Rules: Design_Documents/GuildMaster_Party_Tactics_v1.0.md

const BALANCED := "balanced"
const TANK_PUSH := "tank_push"
const FIRE_RUN := "fire_run"
const FOCUS_LOW := "focus_low"
const ORDER := [BALANCED, TANK_PUSH, FIRE_RUN, FOCUS_LOW]

const LABELS := {
	BALANCED: "TACTIC_BALANCED",
	TANK_PUSH: "TACTIC_TANK_PUSH",
	FIRE_RUN: "TACTIC_FIRE_RUN",
	FOCUS_LOW: "TACTIC_FOCUS_LOW",
}
const HINTS := {
	BALANCED: "TACTIC_BALANCED_HINT",
	TANK_PUSH: "TACTIC_TANK_PUSH_HINT",
	FIRE_RUN: "TACTIC_FIRE_RUN_HINT",
	FOCUS_LOW: "TACTIC_FOCUS_LOW_HINT",
}
## [who counts, how many, what to say when there are too few]
const NEEDS := {
	TANK_PUSH: [["tank"], 1, "TACTIC_NEEDS_TANK"],
	FIRE_RUN: [["mage", "archer"], 2, "TACTIC_NEEDS_RANGED"],
	FOCUS_LOW: [["dps", "archer", "mage"], 2, "TACTIC_NEEDS_DAMAGE"],
}


static func valid(id: String) -> String:
	return id if ORDER.has(id) else BALANCED


## "archer" for bow users, the job otherwise.
static func kind(job: String, sub_job: String) -> String:
	return "archer" if job == "dps" and sub_job == "archer" else job


static func member_kind(member: Dictionary) -> String:
	var sub := str(member.get("sub_job", ""))
	## Same guess as CombatCharacter.setup_from_member for older saves.
	if sub == "" and str(member.get("sprite_dir", "")).contains("dps_soren"):
		sub = "archer"
	return kind(str(member.get("job", "")), sub)


## Translation key of what the party lacks. Empty when it can use the tactic.
static func block_reason(id: String, kinds: Array) -> String:
	if not NEEDS.has(id):
		return ""
	var need: Array = NEEDS[id]
	var have := kinds.filter(func(k): return need[0].has(k)).size()
	return "" if have >= int(need[1]) else str(need[2])


## Fills a menu with every tactic. The ones this party cannot use are greyed out and say why.
static func fill_menu(menu: PopupMenu, kinds: Array, chosen: String, tr_of: Callable) -> void:
	menu.clear()
	for i in ORDER.size():
		var id: String = ORDER[i]
		var why := block_reason(id, kinds)
		var text := str(tr_of.call(LABELS[id]))
		if why != "":
			text += " (%s)" % tr_of.call(why)
		menu.add_radio_check_item(text, i)
		menu.set_item_checked(i, id == chosen)
		menu.set_item_disabled(i, why != "")
		menu.set_item_tooltip(i, str(tr_of.call(HINTS[id])))
