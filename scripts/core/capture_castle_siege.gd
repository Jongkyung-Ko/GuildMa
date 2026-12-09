extends SceneTree

## Capture castle siege hub at landscape QA sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_castle_siege.gd

const OUT_ART := "/opt/cursor/artifacts/castle_siege"
const OUT_DOCS := "res://docs/reviews/castle-siege/captures"
const SIZES := [
	Vector2i(844, 390),
	Vector2i(1366, 768),
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if gs == null or sr == null:
		push_error("Missing autoloads")
		quit(1)
		return
	gs.new_game()
	DirAccess.make_dir_recursive_absolute(OUT_ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DOCS))

	for sz in SIZES:
		DisplayServer.window_set_size(sz)
		await process_frame
		await process_frame
		sr.go_castle("eldria")
		await process_frame
		await process_frame
		await process_frame
		var img: Image = get_root().get_viewport().get_texture().get_image()
		if img == null or img.get_width() < 2:
			push_error("Null capture at %dx%d" % [sz.x, sz.y])
			continue
		var name := "eldria_%dx%d.png" % [sz.x, sz.y]
		img.save_png(OUT_ART + "/" + name)
		img.save_png(ProjectSettings.globalize_path(OUT_DOCS + "/" + name))
		print("SAVED ", name)

	print("=== capture_castle_siege done ===")
	quit(0)
