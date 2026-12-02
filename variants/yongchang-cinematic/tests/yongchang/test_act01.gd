extends SceneTree
## Real scene integration, isolated from player progress. Optional rendered captures.
const ACT = preload("res://scenes/yongchang/act01.tscn")
var act
var checks := 0
var failures := 0
var captures := false

func _init() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func frames(count := 3) -> void:
	for i in range(count):
		await physics_frame

func capture(name: String) -> void:
	if not captures:
		return
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://.local/yongchang-review")
	DirAccess.make_dir_recursive_absolute(dir)
	check(root.get_texture().get_image().save_png(dir.path_join(name + ".png")) == OK, "capture " + name)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func press(label: String) -> void:
	for child in act.ui.get_children():
		if child is Button and child.text == label:
			check(not child.disabled, "enabled button: " + label)
			child.pressed.emit()
			return
	check(false, "missing button: " + label)

func overlays(expected: String) -> void:
	act._pause()
	act._journal()
	check(act.screen == "journal", "journal opened from pause")
	act._back_overlay()
	check(act.screen == "pause", "journal returns to pause")
	act._settings(false)
	check(act.screen == "settings", "settings opened from pause")
	act._back_overlay()
	check(act.screen == "pause", "settings returns to pause")
	act._back_overlay()
	check(act.screen == expected, "pause restores " + expected)
	check(act.overlay_parents.is_empty(), "overlay stack drained")

func walk_to(target: Vector3) -> void:
	# Exercise the real keyboard controller and collisions, not teleports.
	var world = act.world
	var reached := false
	key(KEY_W, true)
	for i in range(850):
		var delta: Vector3 = target - world.body.position
		delta.y = 0
		if delta.length() < 0.18:
			reached = true
			break
		world.look = Vector2(atan2(-delta.x, -delta.z), 0)
		await physics_frame
	key(KEY_W, false)
	await frames(12)
	check(reached, "walk reached " + str(target) + " actual " + str(world.body.position))

func focus(id: String) -> void:
	var world = act.world
	var delta: Vector3 = world.points[id] - world.camera.global_position
	world.look = Vector2(atan2(-delta.x, -delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length()))
	await frames(5)
	check(world.focus_id == id, "focus " + id + ": actual " + world.focus_id + " at " + str(world.camera.global_position))
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	world._unhandled_input(event)
	await frames()

func _run() -> void:
	check(OS.get_cmdline_user_args().has("--verify"), "--verify is required for save isolation")
	if failures:
		quit(1)
		return
	captures = OS.get_cmdline_user_args().has("--screenshots")
	root.size = Vector2i(1440, 810)
	act = ACT.instantiate()
	root.add_child(act)
	await frames()
	check(act.state.save_path.ends_with("verify.json"), "test progress isolated")
	await capture("01-title")
	act._start_fresh()
	press("进入雨中  →")
	check(act.screen == "cinematic" and not act.world.enabled, "arrival controls locked during camera passage")
	check(not act.cinematic.using_movie, "missing arrival movie uses real-time scene")
	act.cinematic.skip()
	await frames(30)
	await capture("02-courtyard")
	var old_look: Vector2 = act.world.look
	key(KEY_LEFT, true)
	await frames(15)
	key(KEY_LEFT, false)
	check(act.world.look.x > old_look.x + 0.05, "arrow key looking")
	# Headless DisplayServer cannot capture a mouse; check this on X11 as well.
	if DisplayServer.get_name() != "headless":
		var mouse_look_before: Vector2 = act.world.look
		var mouse_motion := InputEventMouseMotion.new()
		mouse_motion.position = Vector2(720, 405)
		mouse_motion.relative = Vector2(40, 0)
		Input.parse_input_event(mouse_motion)
		await frames()
		check(act.world.look.x < mouse_look_before.x - 0.05, "mouse motion reaches exploration through HUD")
	else:
		print("SKIP: captured mouse requires a windowed DisplayServer")

	# The courtyard route must really reach every clue and the audience.
	await walk_to(Vector3(-5.5, 0, 5.7))
	await focus("veteran")
	check(act.screen == "inspect", "E opens veteran")
	var position_before: Vector3 = act.world.body.position
	var look_before: Vector2 = act.world.look
	overlays("inspect")
	await capture("03-veteran")
	press("继续走走  →")
	check(act.world.camera.current, "exploration camera restored")
	check(act.world.body.position.distance_to(position_before) < 0.02, "inspection preserves body position")
	check(act.world.look.is_equal_approx(look_before), "inspection preserves look")
	await walk_to(Vector3(0, 0, 7.7))
	await walk_to(Vector3(0, 0, 0.6))
	await walk_to(Vector3(6.5, 0, -0.5))
	await focus("chess")
	await capture("04-hidden-box")
	press("收起这枚棋子")
	check(act.state.inventory == ["old_chess_piece"], "hidden item collected once")
	check(not act.world.hidden_piece.visible, "collected piece removed from world")
	press("继续走走  →")
	await walk_to(Vector3(0, 0, 0.6))
	await walk_to(Vector3(0, 0, -5))
	await walk_to(Vector3(0, 0, -9.8))
	await focus("tally")
	check(act.current_object == "tally", "tally inspection")
	await capture("05-tally")
	press("继续走走  →")
	await walk_to(Vector3(2.6, 0, -11.6))
	await focus("chairs")
	await capture("06-two-chairs")
	press("继续走走  →")
	await walk_to(Vector3(0, 0, -11.7))
	await focus("emperor")
	check(act.screen == "dialogue", "E begins audience")
	overlays("dialogue")
	act._inquire()
	overlays("inquiry")
	press("把话听下去  →")
	check(act.state.inquiries == [0], "optional implication recorded")
	act.subtitle.visible_characters = -1
	press("回应这句话  →")
	overlays("reply_choice")
	await capture("07-reply-choices")
	press(act.state.content.dialogue[0].replies[1].label)
	check(act.state.replies == [1], "normal reply recorded")
	overlays("reply_response")
	act._show_title()
	press("继续上次的故事")
	check(act.screen == "reply_response", "resume answered line without repeating choice")
	check(act.state.save_path.ends_with("verify.json"), "resume remains isolated")
	await capture("08-reply-reaction")
	press("把话说下去  →")
	for i in range(1, act.state.content.dialogue.size()):
		act.subtitle.visible_characters = -1
		press("回应这句话  →")
		press(act.state.content.dialogue[i].replies[i % 2].label)
		press("把话说下去  →")
	check(act.screen == "decision", "all normal replies reach decision without inquiry")
	overlays("decision")
	await capture("09-decision")
	act._confirm_choice("petition_before_surrender")
	overlays("choice_confirm")
	press("再想一想")
	check(act.state.decision.is_empty(), "cancelled choice has no consequence")
	for route: String in ["surrender", "petition_before_surrender"]:
		if route == "petition_before_surrender":
			act._start_fresh()
			act.state.begin_dialogue()
			for i in range(act.state.content.dialogue.size()):
				act.state.reply(0)
				act.state.advance_line()
			act._show_decision()
		act._confirm_choice(route)
		press("就这样说")
		check(act.screen == "cinematic", route + " cinematic follows committed choice")
		var saved = act._new_state()
		check(saved.load_save() and saved.phase == "response" and saved.decision == route, route + " choice saved before cinematic")
		var sequence = act.cinematic
		var before: float = sequence.elapsed
		var clock: float = act.world.time
		sequence.set_paused(true)
		await frames(5)
		check(sequence.elapsed == before and act.world.time == clock, route + " pause freezes score and scene")
		check(act.music.stream_paused and act.rain.stream_paused, route + " pause freezes ambient audio")
		sequence.set_paused(false)
		# The decoder needs real time even when headless frames are batched.
		var resume_deadline := Time.get_ticks_msec() + 1500
		while (sequence.elapsed <= before or act.world.time <= clock) and Time.get_ticks_msec() < resume_deadline:
			await process_frame
		check(sequence.elapsed > before and act.world.time > clock, route + " resume advances once")
		check(act.state.inventory == saved.inventory, route + " cinematic preserves collected objects")
		if route == "surrender":
			sequence.skip()
			sequence.skip()
		else:
			sequence.elapsed = sequence.duration - 0.001
			sequence._process(0.01)
		check(act.screen == "response", route + " response")
		check(act.world.gesture_actor == null, route + " response does not repeat handover")
		check(not act.music.stream_paused and not act.rain.stream_paused and not act.cinematic_mix_active, route + " mix restored on exit")
		check(act.world.surrendered_tally.visible == (route == "surrender"), route + " tally on emperor desk")
		check(not act.world.carried_tally.visible, route + " tally removed from side tray")
		check(act.world.attendant.visible == (route == "petition_before_surrender"), route + " attendant consequence")
		act._show_title()
		act._continue_game()
		check(act.screen == "response" and act.state.decision == route, route + " persistent response")
		await capture("10-" + route)
		press("起身告退  →")
		if route == "surrender":
			await walk_to(Vector3(0, 0, 10.5))
			await focus("exit")
		else:
			act._interact("veteran")
		check(act.screen == "departure", route + " departure")
		overlays("departure")
		await capture("11-" + route + "-gate")
		press("把伞移过去，走出宫门  →")
		check(act.screen == "complete", route + " complete")
		act._show_title()
		act._continue_game()
		check(act.screen == "complete" and act.state.decision == route, route + " persistent completion")
		await capture("12-" + route + "-complete")
	# Closing settings on a fresh launch must not overwrite existing story progress.
	act.state = act._new_state()
	act._show_title()
	act._settings(true)
	act._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var persisted = act._new_state()
	check(persisted.load_save(), "progress readable after closing title settings")
	check(persisted.phase == "complete" and persisted.decision == "petition_before_surrender", "title settings never overwrite progress")
	print("YONGCHANG SCENE: %d checks, %d failures" % [checks, failures])
	if failures:
		quit(1)
	# On success, let the real window-close path finish its audio cleanup and quit.
