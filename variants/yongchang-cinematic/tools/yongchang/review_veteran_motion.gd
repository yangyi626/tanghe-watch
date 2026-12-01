extends SceneTree

# Run with --script and pass a writable directory after --.
func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var palace = load("res://scripts/yongchang/palace.gd").new()
	root.add_child(palace)
	var anim: AnimationPlayer = palace.veteran_animation
	var cam: Camera3D = palace.stage_camera
	cam.make_current()
	var out := OS.get_cmdline_user_args()[0]
	var standing: Transform3D = palace.veteran.transform
	var shots := [
		["grip", "Tighten", 75, Vector3(-.16,1.3,.59), Vector3(.065,1.23,.18), 39],
		["sleeve", "Tighten", 75, Vector3(.49,1.36,.52), Vector3(.065,1.23,.18), 44],
		["mouth", "Speak", 52, Vector3(.09,1.57,.7), Vector3(0,1.53,.075), 36],
		["walk", "Walk", 33, Vector3(1.25,.92,1.77), Vector3(0,.86,0), 50],
		["lower", "SitDown", 39, Vector3(1.36,.93,1.5), Vector3(0,.81,0), 55],
		["sit", "Sit", 65, Vector3(-1.31,.71,1.35), Vector3(0,.73,0), 53],
		["rise", "StandUp", 41, Vector3(1.36,.93,1.5), Vector3(0,.81,0), 55],
		["distance", "Wait", 70, Vector3.ZERO, Vector3(0,.94,0), 48],
		["turn", "GlanceAside", 48, Vector3(.09,1.57,.7), Vector3(0,1.53,.075), 36],
	]
	for shot in shots:
		palace.veteran.transform = standing
		if shot[0] in ["lower", "sit", "rise"]:
			palace.veteran.rotation.y = 0
			palace.veteran.position = Vector3(-6.95,.14,6.18)
		anim.play(shot[1], 0)
		anim.pause()
		cam.global_position = palace.veteran.to_global(shot[3])
		cam.look_at(palace.veteran.to_global(shot[4]))
		cam.fov = shot[5]
		var dir := out.path_join(str(shot[0]))
		DirAccess.make_dir_recursive_absolute(dir)
		for f in range(1, shot[2]+1):
			if shot[0] == "distance":
				var target: Vector3 = palace.veteran.to_global(shot[4])
				var distance := lerpf(1.6, 5.3, (f-1)/69.0)
				cam.global_position = target + Vector3(0,.08,1).normalized()*distance
				cam.look_at(target)
			anim.seek(f/24.0, true)
			await RenderingServer.frame_post_draw
			var err := root.get_texture().get_image().save_png(dir.path_join("%03d.png" % f))
			if err != OK:
				printerr(error_string(err))
				quit(1)
				return
	palace.free()
	quit()
