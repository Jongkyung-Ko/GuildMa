extends SceneTree

## Capture siege GUI: default camera + panned camera.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_layout.gd

const OUT_DIR := "res://docs/reviews/siege-gui/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.5).timeout

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var img: Image = root.get_texture().get_image()
	var path := "%s/siege_layout_1648x928.png" % OUT_DIR
	img.save_png(path)
	print("WROTE ", path)

	# Full plate overview (zoom fits the whole 4288×3104 map in the center view).
	if scene.has_method("_apply_camera"):
		scene.set("_zoom", 0.25)
		scene.set("_cam", Vector2.ZERO)
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.3).timeout
		var img_full: Image = root.get_texture().get_image()
		var path_full := "%s/siege_map_full_1648x928.png" % OUT_DIR
		img_full.save_png(path_full)
		print("WROTE ", path_full)
		# Restore a usable default before other crops.
		scene.set("_zoom", 1.0)
		scene.call("_camera_center_on", Vector2(2144, 1552))
		scene.call("_apply_camera")
		await process_frame

	# Pan camera to another region and capture again.
	if scene.has_method("_apply_camera"):
		scene.set("_cam", Vector2(1800, 400))
		scene.set("_zoom", 1.0)
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.25).timeout
		var img2: Image = root.get_texture().get_image()
		var path2 := "%s/siege_layout_panned_1648x928.png" % OUT_DIR
		img2.save_png(path2)
		print("WROTE ", path2)

	# Side-panel interaction state (buff on + member detail).
	var side = scene.get("_side_panels")
	if side != null:
		side.call("_on_buff_clicked", "atk")
		side.call("_on_buff_clicked", "rally")
		side.call("_on_member_clicked", 0)
		side.call("_on_gate_clicked", "서문")
		await process_frame
		await create_timer(0.25).timeout
		var img3: Image = root.get_texture().get_image()
		var path3 := "%s/siege_panels_interact_1648x928.png" % OUT_DIR
		img3.save_png(path3)
		print("WROTE ", path3)

	# Zoom onto the west gate so portraits and nameplates are readable.
	var battle = scene.get("_battle")
	if battle != null:
		var roster: Array = battle.roster
		var placed := 0
		for src in roster:
			if placed >= 4:
				break
			var err := str(battle.deploy("서문", str(src.get("id", ""))))
			if err == "":
				placed += 1
		scene.call("_sync_tokens")
		scene.call("_camera_center_on", battle.ANCHOR["서문"])
		scene.set("_zoom", 1.2)
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.35).timeout
		var img4: Image = root.get_texture().get_image()
		var path4 := "%s/siege_gate_portraits_1648x928.png" % OUT_DIR
		img4.save_png(path4)
		print("WROTE ", path4)

		scene.call("_camera_center_on", battle.ANCHOR["서문"])
		scene.set("_zoom", 1.35)
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.25).timeout
		var img_w: Image = root.get_texture().get_image()
		var path_w := "%s/siege_gate_west_1648x928.png" % OUT_DIR
		img_w.save_png(path_w)
		print("WROTE ", path_w)

		scene.call("_camera_center_on", battle.ANCHOR["동문"])
		await process_frame
		await create_timer(0.2).timeout
		var img_e: Image = root.get_texture().get_image()
		var path_e := "%s/siege_gate_east_1648x928.png" % OUT_DIR
		img_e.save_png(path_e)
		print("WROTE ", path_e)

		scene.call("_camera_center_on", battle.ANCHOR["중문"])
		await process_frame
		await create_timer(0.2).timeout
		var img_c: Image = root.get_texture().get_image()
		var path_c := "%s/siege_gate_center_1648x928.png" % OUT_DIR
		img_c.save_png(path_c)
		print("WROTE ", path_c)

	if scene.has_method("_open_deploy"):
		scene.call("_open_deploy")
		await process_frame
		await create_timer(0.35).timeout
		var deploy = scene.get("_deploy")
		if deploy != null:
			var panel = deploy.get("_panel")
			print("DEPLOY_PANEL_POS ", panel.position if panel else "missing", " SIZE ", panel.size if panel else "")
		var img5: Image = root.get_texture().get_image()
		var path5 := "%s/siege_deploy_dialog_1648x928.png" % OUT_DIR
		img5.save_png(path5)
		print("WROTE ", path5)

	# Death FX: bleach → white flash → vanish (mid-bleach + after gone).
	var field = scene.get("_field")
	if field != null and battle != null:
		var deploy_overlay = scene.get("_deploy")
		if deploy_overlay != null:
			deploy_overlay.visible = false
		scene.call("_camera_center_on", battle.ANCHOR["중문"])
		scene.set("_zoom", 1.35)
		scene.call("_apply_camera")
		var victim = null
		# Prefer a colorful named 중문 defender (mage) so bleach reads clearly.
		for f in field.fighters.values():
			if f == null or not is_instance_valid(f) or f.is_dead:
				continue
			if str(f.siege_side) != "def" or str(f.gate_id) != "중문":
				continue
			if str(f.job) == "mage":
				victim = f
				break
		if victim == null:
			for f in field.fighters.values():
				if f == null or not is_instance_valid(f) or f.is_dead:
					continue
				if str(f.siege_side) != "def" or str(f.gate_id) != "중문":
					continue
				if str(f.job) == "dps" and str(f.sub_job) == "archer":
					continue
				victim = f
				break
		if victim == null:
			for f in field.fighters.values():
				if f != null and is_instance_valid(f) and str(f.siege_side) == "def" and not f.is_dead:
					victim = f
					break
		if victim != null:
			print("DEATH_VICTIM ", victim.display_name, " at ", victim.position)
			scene.call("_camera_center_on", victim.position)
			scene.set("_zoom", 2.0)
			scene.call("_apply_camera")
			await process_frame
			await create_timer(0.2).timeout
			victim.hp = 0.0
			victim._die()
			# Near end of bleach, just before the hard flash.
			await create_timer(0.48).timeout
			var img_d1: Image = root.get_texture().get_image()
			var path_d1 := "%s/siege_death_bleach_1648x928.png" % OUT_DIR
			img_d1.save_png(path_d1)
			print("WROTE ", path_d1, " modulate=", victim.modulate if is_instance_valid(victim) else "gone")
			# After flash + fade completes.
			await create_timer(0.7).timeout
			var img_d2: Image = root.get_texture().get_image()
			var path_d2 := "%s/siege_death_gone_1648x928.png" % OUT_DIR
			img_d2.save_png(path_d2)
			print("WROTE ", path_d2)

	quit(0)
