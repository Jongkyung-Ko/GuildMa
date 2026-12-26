extends SceneTree

## Headless check: half-size combat slots, picker lists owned usable items, use spends one.
## godot4 --path . --headless -s res://scripts/core/validate_combat_item_slots.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.add_item("potion_hp_s", 4)
	gs.add_item("potion_mp_s", 2)
	gs.add_item("potion_hp_party", 2)
	gs.add_item("potion_mp_party", 2)
	gs.add_item("ore_iron", 3)
	sr.go_combat()
	var combat: Node = null
	for _i in 40:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("get_allies") and combat.has_method("toggle_pause"):
			break
	if combat == null or not combat.has_method("get_allies"):
		push_error("FAIL no combat scene")
		quit(1)
		return
	if str(combat.get_phase_name()) == "fighting":
		combat.toggle_pause()
	var bar := _find(combat, "CombatItemSlots")
	if bar == null:
		push_error("FAIL missing CombatItemSlots")
		quit(1)
		return
	var slot: Button = _find(bar, "ItemSlot0")
	var slot9: Button = _find(bar, "ItemSlot9")
	if slot == null or slot9 == null or int(slot.custom_minimum_size.x) != int(bar.slot_size()) or int(bar.slot_size()) != 32:
		push_error("FAIL slot size %s" % str(slot.custom_minimum_size if slot else Vector2.ZERO))
		quit(1)
		return
	var tray: Control = _find(bar, "ItemTray")
	if tray == null or tray.size.x < 250.0 or tray.size.x > 270.0:
		push_error("FAIL tray width %s" % str(tray.size.x if tray else -1))
		quit(1)
		return
	bar.open_slot(0)
	await process_frame
	if not bar.is_picker_open():
		push_error("FAIL picker did not open")
		quit(1)
		return
	var ids: Array = bar.picker_item_ids()
	if not ids.has("potion_hp_s") or not ids.has("potion_mp_s") or ids.has("ore_iron"):
		push_error("FAIL picker ids %s" % str(ids))
		quit(1)
		return
	var allies: Array = combat.get_allies()
	if allies.is_empty():
		push_error("FAIL no allies")
		quit(1)
		return
	var ally: Node = allies[0]
	if float(ally.mp_max) <= 0.0:
		push_error("FAIL ally has no MP pool")
		quit(1)
		return
	ally.hp = maxf(1.0, float(ally.hp_max) * 0.4)
	var hp_before := float(ally.hp)
	var hp_qty_before := int(gs.inventory_qty("potion_hp_s"))
	bar.assign_slot(0, "potion_hp_s")
	if bar.assigned_id(0) != "potion_hp_s" or bar.is_picker_open():
		push_error("FAIL assign did not stick")
		quit(1)
		return
	var used: Dictionary = bar.use_assigned(0)
	if not bool(used.get("ok", false)) or float(ally.hp) <= hp_before:
		push_error("FAIL hp potion %s hp %s -> %s" % [str(used), hp_before, ally.hp])
		quit(1)
		return
	if int(gs.inventory_qty("potion_hp_s")) != hp_qty_before - 1:
		push_error("FAIL hp qty %s" % str(gs.inventory_qty("potion_hp_s")))
		quit(1)
		return
	ally.hp = float(ally.hp_max)
	var hp_qty_full := int(gs.inventory_qty("potion_hp_s"))
	var blocked: Dictionary = bar.use_assigned(0)
	if bool(blocked.get("ok", false)) or int(gs.inventory_qty("potion_hp_s")) != hp_qty_full:
		push_error("FAIL full-hp potion was spent %s" % str(blocked))
		quit(1)
		return
	ally.mp = 0.0
	var mp_qty_before := int(gs.inventory_qty("potion_mp_s"))
	bar.assign_slot(1, "potion_mp_s")
	var mp_used: Dictionary = bar.use_assigned(1)
	if not bool(mp_used.get("ok", false)) or float(ally.mp) <= 0.0:
		push_error("FAIL mp potion %s mp %s" % [str(mp_used), ally.mp])
		quit(1)
		return
	if int(gs.inventory_qty("potion_mp_s")) != mp_qty_before - 1:
		push_error("FAIL mp qty %s" % str(gs.inventory_qty("potion_mp_s")))
		quit(1)
		return
	# Party HP potion heals every living ally below max HP.
	for a in allies:
		if a != null and is_instance_valid(a) and not bool(a.is_dead):
			a.hp = maxf(1.0, float(a.hp_max) * 0.5)
	var hp_before_party: Array = []
	for a in allies:
		hp_before_party.append(float(a.hp))
	var party_hp_qty := int(gs.inventory_qty("potion_hp_party"))
	bar.assign_slot(2, "potion_hp_party")
	var party_hp: Dictionary = bar.use_assigned(2)
	if not bool(party_hp.get("ok", false)):
		push_error("FAIL party hp potion %s" % str(party_hp))
		quit(1)
		return
	for i in allies.size():
		var a2: Node = allies[i]
		if a2 == null or not is_instance_valid(a2) or bool(a2.is_dead):
			continue
		if float(a2.hp) <= float(hp_before_party[i]):
			push_error("FAIL party hp did not heal %s" % str(a2.display_name))
			quit(1)
			return
	if int(gs.inventory_qty("potion_hp_party")) != party_hp_qty - 1:
		push_error("FAIL party hp qty %s" % str(gs.inventory_qty("potion_hp_party")))
		quit(1)
		return
	# Party MP potion heals every living ally below max MP.
	for a3 in allies:
		if a3 != null and is_instance_valid(a3) and not bool(a3.is_dead) and float(a3.mp_max) > 0.0:
			a3.mp = 0.0
	var party_mp_qty := int(gs.inventory_qty("potion_mp_party"))
	bar.assign_slot(3, "potion_mp_party")
	var party_mp: Dictionary = bar.use_assigned(3)
	if not bool(party_mp.get("ok", false)):
		push_error("FAIL party mp potion %s" % str(party_mp))
		quit(1)
		return
	for a4 in allies:
		if a4 == null or not is_instance_valid(a4) or bool(a4.is_dead) or float(a4.mp_max) <= 0.0:
			continue
		if float(a4.mp) <= 0.0:
			push_error("FAIL party mp did not heal %s" % str(a4.display_name))
			quit(1)
			return
	if int(gs.inventory_qty("potion_mp_party")) != party_mp_qty - 1:
		push_error("FAIL party mp qty %s" % str(gs.inventory_qty("potion_mp_party")))
		quit(1)
		return
	ally.hp = maxf(1.0, float(ally.hp_max) * 0.4)
	var hp_click_before := float(ally.hp)
	var qty_before_click := int(gs.inventory_qty("potion_hp_s"))
	bar.open_slot(0)
	await process_frame
	if bar.is_picker_open():
		push_error("FAIL registered slot opened the picker")
		quit(1)
		return
	if float(ally.hp) <= hp_click_before or int(gs.inventory_qty("potion_hp_s")) != qty_before_click - 1:
		push_error("FAIL registered click did not use potion")
		quit(1)
		return
	var qty_before_clear := int(gs.inventory_qty("potion_hp_s"))
	bar.clear_slot(0)
	if bar.assigned_id(0) != "" or int(gs.inventory_qty("potion_hp_s")) != qty_before_clear:
		push_error("FAIL clear spent or kept the shortcut")
		quit(1)
		return
	bar.open_slot(0)
	await process_frame
	if not bar.is_picker_open():
		push_error("FAIL cleared slot did not reopen the picker")
		quit(1)
		return
	bar.assign_slot(0, "potion_hp_s")
	bar.assign_slot(1, "potion_mp_s")
	bar.assign_slot(9, "potion_hp_party")
	gs.save_game()
	gs.combat_item_shortcuts = ["", "", "", "", "", "", "", "", "", ""]
	if not gs.load_game():
		push_error("FAIL reload shortcuts")
		quit(1)
		return
	if str(gs.combat_item_shortcut(0)) != "potion_hp_s" or str(gs.combat_item_shortcut(1)) != "potion_mp_s" or str(gs.combat_item_shortcut(9)) != "potion_hp_party":
		push_error("FAIL shortcuts did not persist in save")
		quit(1)
		return
	sr.go_combat()
	var combat2: Node = null
	for _j in 40:
		await process_frame
		combat2 = current_scene
		if combat2 != null and combat2.has_method("get_allies"):
			break
	var bar2 := _find(combat2, "CombatItemSlots")
	if bar2 == null or bar2.assigned_id(0) != "potion_hp_s" or bar2.assigned_id(1) != "potion_mp_s" or bar2.assigned_id(9) != "potion_hp_party":
		push_error("FAIL next combat did not restore shortcuts")
		quit(1)
		return
	print("PASS combat item slots size=32 count=10 picker=%s party potions ok" % str(ids))
	quit(0)


func _find(n: Node, wanted: String) -> Node:
	if n == null:
		return null
	if str(n.name) == wanted:
		return n
	for c in n.get_children():
		var hit := _find(c, wanted)
		if hit != null:
			return hit
	return null
