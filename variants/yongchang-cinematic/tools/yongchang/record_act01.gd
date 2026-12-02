extends SceneTree
## Scripted playthrough: actual keyboard/mouse input, collisions and UI.
## Run with --verify --route=surrender (or petition_before_surrender).
## --response-only records an explicitly staged alternate-response excerpt.
const ACT = preload("res://scenes/yongchang/act01.tscn")
var act
var route := "surrender"
var marks: Array = []

func _initialize() -> void:
	_run.call_deferred()

func hold(seconds: float) -> void:
	await create_timer(seconds).timeout

func hear(minimum: float) -> void:
	await hold(minimum)
	while act.voice.playing:
		await process_frame
	await hold(0.65)

func mark(label: String) -> void:
	marks.append({"frame": Engine.get_frames_drawn(), "label": label, "screen": act.screen})
	print("WALKTHROUGH: ", label)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func tap(code: Key) -> void:
	key(code, true)
	await process_frame
	key(code, false)
	await process_frame

func press(label: String) -> void:
	var found: Button
	for child in act.ui.get_children():
		if child is Button and child.text == label and not child.disabled:
			found = child
			break
	if not found:
		fail("Missing enabled button: " + label)
		return
	# Exercise real GUI input, including the button's click sound.
	found.grab_focus()
	await process_frame
	await tap(KEY_ENTER)
	await process_frame

func fail(message: String) -> void:
	push_error(message)
	key(KEY_W, false)
	quit(1)

func steer(angles: Vector2, step := 0.045) -> void:
	var change := Vector2(wrapf(angles.x - act.world.look.x, -PI, PI), angles.y - act.world.look.y)
	change = change.limit_length(step)
	var event := InputEventMouseMotion.new()
	event.relative = -change / (0.0022 * act.world.sensitivity)
	Input.parse_input_event(event)

func turn(angles: Vector2) -> void:
	for i in range(220):
		var error := Vector2(wrapf(angles.x - act.world.look.x, -PI, PI), angles.y - act.world.look.y)
		if error.length() < 0.012:
			return
		steer(angles)
		await physics_frame
	fail("Mouse look did not reach target")

func walk_to(target: Vector3) -> void:
	var delta: Vector3 = target - act.world.body.position
	await turn(Vector2(atan2(-delta.x, -delta.z), 0))
	key(KEY_W, true)
	var reached := false
	for i in range(950):
		delta = target - act.world.body.position
		delta.y = 0
		if delta.length() < 0.20:
			reached = true
			break
		steer(Vector2(atan2(-delta.x, -delta.z), 0))
		await physics_frame
	key(KEY_W, false)
	await hold(0.15)
	if not reached:
		fail("Walk blocked at " + str(act.world.body.position))

func interact(id: String) -> void:
	var delta: Vector3 = act.world.points[id] - act.world.camera.global_position
	await turn(Vector2(atan2(-delta.x, -delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length())))
	await hold(0.5)
	if act.world.focus_id != id:
		fail("Expected focus " + id + ", got " + act.world.focus_id)
		return
	await tap(KEY_E)
	await process_frame
	mark(id)

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--verify"):
		fail("--verify is required; never record into a player's save")
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="):
			route = arg.trim_prefix("--route=")
	if route not in ["surrender", "petition_before_surrender"]:
		fail("Unknown route")
		return
	# Software capture keeps resolution, materials and shadows. Compatibility
	# has no screen-space AA; disable only MSAA for this recording session.
	if OS.get_cmdline_user_args().has("--capture-no-msaa"):
		root.msaa_3d = Viewport.MSAA_DISABLED
	act = ACT.instantiate()
	root.add_child(act)
	await hold(0.5)
	if OS.get_cmdline_user_args().has("--response-only"):
		# An alternate excerpt, deliberately staged rather than a second full run.
		act._start_fresh()
		act.state.begin_dialogue()
		for i in range(act.state.content.dialogue.size()):
			act.state.reply(0)
			act.state.advance_line()
		act._show_decision()
		mark("staged alternate decision")
	else:
		mark("title")
		await hold(1.5)
		await press("走入宫门  →")
		if act.screen == "new_confirm":
			await press("从头开始")
		await hold(3)
		await press("进入雨中  →")
		mark("arrival: real-time 3D")
		while act.screen == "cinematic":
			await process_frame
		await hold(0.8)
		await walk_to(Vector3(-5.5, 0, 5.7))
		await interact("veteran")
		await hear(6)
		await press("继续走走  →")
		await walk_to(Vector3(0, 0, 7.7))
		await walk_to(Vector3(0, 0, 0.6))
		await walk_to(Vector3(6.5, 0, -0.5))
		await interact("chess")
		await hear(3)
		await press("收起这枚棋子")
		await hear(2)
		await press("继续走走  →")
		await walk_to(Vector3(0, 0, 0.6))
		await walk_to(Vector3(0, 0, -5))
		await walk_to(Vector3(0, 0, -9.8))
		await interact("tally")
		await hear(4)
		await press("继续走走  →")
		await walk_to(Vector3(0, 0, -11.7))
		await interact("emperor")
		for i in range(act.state.content.dialogue.size()):
			await hear(6)
			await press("回应这句话  →")
			await hold(2)
			await press(act.state.content.dialogue[i].replies[i % 2].label)
			await hear(4)
			await press("把话说下去  →")
	mark("decision")
	await hold(3)
	await press(act.state.content.choices[0 if route == "surrender" else 1].label)
	await hold(2)
	await press("就这样说")
	mark(route + (": local generated film" if act.cinematic.using_movie else ": real-time 3D"))
	while act.screen == "cinematic":
		await process_frame
	await hold(2)
	if not OS.get_cmdline_user_args().has("--response-only"):
		await press("起身告退  →")
		await walk_to(Vector3(0, 0, 10.5))
		await interact("exit")
		await hear(7)
		await press("把伞移过去，走出宫门  →")
		await hold(3)
	mark("end")
	var path := "res://.local/walkthrough-" + route + ".json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"route": route, "staged_excerpt": OS.get_cmdline_user_args().has("--response-only"), "marks": marks}, "  "))
	file.close()
	act._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
