extends SceneTree

## Smoke-capture painted arrow projectile sprites in combat.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_arrow_projectile.gd

const OUT_DIR := "artifacts/arrow_projectile"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := DirAccess.open("res://")
	if dir:
		dir.make_dir_recursive(OUT_DIR)

	# Still-frame strip of the three arrow textures.
	for i in range(3):
		var path := "res://assets/sprites/vfx/arrow/frame_%02d.png" % i
		if not ResourceLoader.exists(path):
			printerr("MISSING %s" % path)
			quit(1)
			return
		var tex := load(path) as Texture2D
		if tex == null:
			printerr("LOAD FAIL %s" % path)
			quit(1)
			return
		print("OK arrow frame_%02d size=%sx%s" % [i, tex.get_width(), tex.get_height()])

	var root := Node2D.new()
	root.name = "ArrowCaptureRoot"
	get_root().add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.14, 0.18, 1.0)
	bg.size = Vector2(844, 390)
	root.add_child(bg)

	for i in range(3):
		var spr := Sprite2D.new()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.texture = load("res://assets/sprites/vfx/arrow/frame_%02d.png" % i) as Texture2D
		spr.position = Vector2(220 + i * 200, 160)
		spr.scale = Vector2(1.6, 1.6)
		root.add_child(spr)

		# Also show tip-forward flight pose (angled).
		var flight := Sprite2D.new()
		flight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flight.centered = true
		flight.texture = spr.texture
		flight.position = Vector2(220 + i * 200, 260)
		flight.rotation = deg_to_rad(-18.0)
		flight.scale = Vector2(1.35, 1.35)
		root.add_child(flight)

	DisplayServer.window_set_size(Vector2i(844, 390))
	await process_frame
	await process_frame
	await create_timer(0.15).timeout

	var img := get_root().get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		printerr("FAIL empty capture")
		quit(1)
		return
	var out_path := "%s/arrow_strip_844x390.png" % OUT_DIR
	var err := img.save_png(out_path)
	if err != OK:
		printerr("FAIL save %s err=%s" % [out_path, err])
		quit(1)
		return
	print("SAVED %s" % out_path)

	# Live projectile node smoke: build visual via CombatProjectile API.
	var bolt_script := load("res://scripts/combat/projectile.gd") as Script
	if bolt_script == null:
		printerr("FAIL load projectile.gd")
		quit(1)
		return
	for i in range(3):
		var bolt: Node2D = bolt_script.new()
		root.add_child(bolt)
		bolt.setup(Vector2(80, 320), null, 1.0, null, null, 0.35, "arrow")
		bolt.position = Vector2(120 + i * 220, 340)
		bolt.rotation = 0.0
	await process_frame
	await create_timer(0.1).timeout
	img = get_root().get_viewport().get_texture().get_image()
	out_path = "%s/arrow_projectile_nodes.png" % OUT_DIR
	img.save_png(out_path)
	print("SAVED %s" % out_path)
	print("=== capture_arrow_projectile PASS ===")
	quit(0)
