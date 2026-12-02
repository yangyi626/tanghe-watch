extends SceneTree
## Playback integration: real Theora fixture, input, pause, fallback, one-shot completion.
const Player = preload("res://scripts/yongchang/cinematic_player.gd")
var checks := 0
var failures := 0
var completions: Array = []

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var release := InputEventKey.new()
	release.physical_keycode = code
	Input.parse_input_event(release)
	await process_frame

func make_player(path: String):
	var player = Player.new()
	root.add_child(player)
	player.finished.connect(func(skipped: bool): completions.append(skipped))
	player.start({"duration": 2.5, "movie": path, "cues": [
		{"at": 0.0, "until": 2.5, "text": "验收字幕", "audio": "res://assets/yongchang/sound/tally.wav", "effect": true}
	]})
	return player

func _run() -> void:
	root.size = Vector2i(1440, 810)
	var player = make_player("res://missing-film.ogv")
	check(not player.using_movie and player.caption.text == "验收字幕", "missing film immediately uses scored scene")
	await key(KEY_ESCAPE)
	var before: float = player.elapsed
	await create_timer(0.15).timeout
	check(player.paused and player.elapsed == before, "focused pause button does not consume Escape")
	check(player.effects.stream_paused, "pause also pauses cue audio")
	await key(KEY_SPACE)
	await create_timer(0.1).timeout
	check(not player.paused and player.elapsed > before, "Space resumes playback")
	await key(KEY_ENTER)
	player.skip()
	check(completions == [true], "Enter with focused button finishes once")
	player.queue_free()
	await process_frame
	completions.clear()
	var fixture := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
	check(not fixture.is_empty() and ResourceLoader.exists(fixture), "local Theora fixture supplied")
	if not fixture.is_empty() and ResourceLoader.exists(fixture):
		player = make_player(fixture)
		check(player.using_movie, "Theora stream starts")
		await create_timer(0.25).timeout
		check(player.movie.stream_position > 0.0, "real decoder advances")
		player.set_paused(true)
		var position: float = player.movie.stream_position
		await create_timer(0.15).timeout
		check(is_equal_approx(player.movie.stream_position, position), "real movie pauses")
		player.set_paused(false)
		await create_timer(1.05).timeout
		check(not player.using_movie and not player.done, "early movie ending continues camera score")
		check(player.fired.size() == 1, "fallback does not replay cue")
		await create_timer(2.0).timeout
		check(completions == [false] and player.done, "fallback completes once naturally")
		player.queue_free()
		await process_frame
	print("CINEMATIC PLAYER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
