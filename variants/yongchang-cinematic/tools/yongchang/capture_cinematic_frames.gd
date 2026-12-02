extends SceneTree
## Capture production references from the actual playable scene, without UI.
const Palace = preload("res://scripts/yongchang/palace.gd")

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1440, 810)
	var world = Palace.new()
	root.add_child(world)
	world.restore(Vector3(0, 0.1, 9), Vector2.ZERO)
	var folder := "res://assets/yongchang/cinematics/references"
	DirAccess.make_dir_recursive_absolute(folder)
	await snap(folder + "/v01_end_3d.png")
	world.restore(Vector3(0, 0.1, 12), Vector2.ZERO)
	await snap(folder + "/v01_start_3d.png")
	world.set_consequence("surrender")
	world.present("surrender", false)
	await create_timer(2.5).timeout
	await snap(folder + "/v02_layout_3d.png")
	world.present("emperor", false)
	await snap(folder + "/emperor_layout_3d.png")
	world.set_consequence("petition_before_surrender")
	world.present("petition_before_surrender", false)
	await snap(folder + "/v03_layout_3d.png")
	quit()

func snap(path: String) -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("Captured " + path)
