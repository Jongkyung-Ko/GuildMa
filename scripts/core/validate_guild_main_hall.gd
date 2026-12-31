extends SceneTree

## Guild main hall: whole guild at hunting size, lord's party on the dais, up to
## four 60% bubbles about the current duty, and the hover summary. Not a visual PASS.
## Set OUT_DIR to save screenshots.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_guild_main_hall.gd

const SIZES := [Vector2i(1366, 768), Vector2i(1920, 945), Vector2i(844, 390)]

var _failed := 0
var _out := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", msg])
	if not ok:
		_failed += 1


func _wait(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	if _out != "" and DisplayServer.get_name() != "headless":
		await _wait(3)
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _hover(c: Control) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = root.get_final_transform() * c.get_global_rect().get_center()
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	var gs: Node = root.get_node("/root/GameState")
	for sz in SIZES:
		gs.call("new_game")
		root.get_window().size = sz
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		await _wait(3)
		var tag := "%dx%d" % [sz.x, sz.y]
		gs.call("set_party_duty", "p2", "hunt", "")
		gs.call("start_party_duty", "p2")
		gs.call("set_party_duty", "p3", "dungeon", "")
		gs.call("start_party_duty", "p3")
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _wait(20)
		var stage: Control = current_scene.get("_main_hall")
		var ids: Array = stage.call("member_ids")
		_check(ids.size() == gs.get("members").size(), "%s all %d members gather" % [tag, ids.size()])
		_check_layout(stage, gs, tag)
		var breathing: Array = ids.filter(func(mid): return stage.call("actor_for", mid).get_node("Sprite").material != null)
		breathing.sort()
		var lords: Array = gs.call("get_guild_party", "p1")
		lords.sort()
		_check(breathing == lords, "%s only the lord's party breathes (%d)" % [tag, breathing.size()])
		_check(stage.call("talk_kind", "p1") == "lord" and stage.call("talk_kind", "p2") == "hunt" and stage.call("talk_kind", "p3") == "dungeon", tag + " talk follows the duty")

		## Watch the chatter for a while.
		var most := 0
		var overlaps := 0
		var out_of_view := 0
		var hidden := 0
		var shot := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 24000:
			await process_frame
			var live: Array = stage.get("_bubbles")
			most = maxi(most, live.size())
			for i in live.size():
				var a := Rect2(live[i].node.position, live[i].node.size)
				if not Rect2(Vector2.ZERO, stage.size).encloses(a):
					out_of_view += 1
				for mid in ids:
					var who: Control = stage.call("actor_for", mid)
					if a.intersects(Rect2(who.position + Vector2(-12, -50), Vector2(24, 48))):
						hidden += 1
				for j in range(i + 1, live.size()):
					if a.intersects(Rect2(live[j].node.position, live[j].node.size)):
						overlaps += 1
			if live.size() == 4 and not shot:
				shot = true
				await create_timer(0.3).timeout
				await _shot("talk_" + tag)
		_check(most == 4, "%s at most four bubbles, saw %d" % [tag, most])
		_check(overlaps == 0 and out_of_view == 0, "%s bubbles stay apart and inside (%d, %d)" % [tag, overlaps, out_of_view])
		_check(hidden == 0, "%s bubbles hide nobody (%d)" % [tag, hidden])
		for b in stage.get("_bubbles"):
			var sb := (b.node as Control).get_theme_stylebox("panel") as StyleBoxFlat
			_check(is_equal_approx(sb.bg_color.a, 0.6), tag + " bubble is 60% opaque")
			break

		## A clock tick must not cut the talk short or rebuild the crowd.
		var actor: Control = stage.call("actor_for", "m_orin")
		var n: int = stage.call("bubble_count")
		gs.emit_signal("state_changed")
		_check(stage.call("actor_for", "m_orin") == actor and int(stage.call("bubble_count")) == n, tag + " refresh keeps members and bubbles")

		_hover(actor.get_node("Hit"))
		await _wait(2)
		var card := stage.get("_card") as Control
		_check(card != null and card.visible and card.modulate.a < 1.0, tag + " summary starts faded")
		await create_timer(0.4).timeout
		_check(card != null and is_equal_approx(card.modulate.a, 1.0), tag + " summary fades in")
		var text := ""
		for l in card.find_children("*", "Label", true, false):
			text += (l as Label).text + " "
		var ok := true
		for want in ["Orin", "Tank", "Lv.", "CP", "HP", "MP", "ATK", "DEF"]:
			ok = ok and text.contains(want)
		_check(ok, "%s summary: %s" % [tag, text])
		var korean := RegEx.create_from_string("[\\x{AC00}-\\x{D7A3}]")
		_check(korean.search(text) == null, tag + " summary is English only")
		_check(card.find_children("*", "ProgressBar", true, false).is_empty() and card.size.y < 110.0, "%s summary is compact text %s" % [tag, card.size])
		_check(Rect2(Vector2.ZERO, stage.size).encloses(Rect2(card.position, card.size)), tag + " summary inside the hall")
		await _shot("hover_" + tag)
		_hover(current_scene.get("_top_bar"))
		await create_timer(0.4).timeout
		_check(not card.visible, tag + " summary goes away")

		## Full guild of 50: several parties and many without one.
		var base: Array = gs.get("members")
		var many: Array = base.duplicate()
		while many.size() < 50:
			var c: Dictionary = base[5 + many.size() % (base.size() - 5)].duplicate(true)
			c["id"] = "x_%d" % many.size()
			many.append(c)
		gs.set("members", many)
		gs.emit_signal("state_changed")
		await _wait(6)
		_check(stage.call("member_ids").size() == 50, tag + " fifty members")
		_check_layout(stage, gs, tag + " fifty")
		var crossed := 0
		t0 = Time.get_ticks_msec()
		var fifty_shot := false
		while Time.get_ticks_msec() - t0 < 12000:
			await process_frame
			var live: Array = stage.get("_bubbles")
			for x in live:
				for y in live:
					if x.node != y.node and (stage.call("_tail_rect", x.node.position, x.node.size, x.node.position + x.node.get_meta("tip")) as Rect2).intersects(Rect2(y.node.position, y.node.size)):
						crossed += 1
			if live.size() == 4 and not fifty_shot and Time.get_ticks_msec() - t0 > 6000:
				fifty_shot = true
				await create_timer(0.3).timeout
				await _shot("fifty_" + tag)
		_check(crossed == 0, "%s tails cross no bubble (%d)" % [tag, crossed])
	print("=== validate_guild_main_hall fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _check_layout(stage: Control, gs: Node, tag: String) -> void:
	var view := Rect2(Vector2.ZERO, stage.size)
	var inside := true
	var spots := {}
	var dais_low := 0.0
	var floor_high := INF
	for mid in stage.call("member_ids"):
		var a: Control = stage.call("actor_for", mid)
		inside = inside and view.encloses(Rect2(a.position + Vector2(-18, -56), Vector2(36, 58)))
		spots[a.position.round()] = true
		if gs.call("get_guild_party", gs.get("expedition_party_id")).has(mid):
			dais_low = maxf(dais_low, a.position.y)
		else:
			floor_high = minf(floor_high, a.position.y)
	_check(inside, tag + " everyone inside the hall")
	_check(spots.size() == stage.call("member_ids").size(), tag + " nobody shares a spot")
	_check(dais_low < floor_high, tag + " lord's party stands above the others")
	var spr := stage.call("actor_for", "m_lord").get_node("Sprite") as AnimatedSprite2D
	_check(is_equal_approx(spr.scale.y, float(load("res://scripts/combat/character_base.gd").get_script_constant_map()["BASE_SPRITE_SCALE"])), tag + " hunting ground size")
