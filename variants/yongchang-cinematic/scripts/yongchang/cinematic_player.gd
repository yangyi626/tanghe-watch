extends Control
## Offline film playback, with the same timed camera score when no film is available.
signal finished(skipped: bool)
signal pause_changed(value: bool)
signal frame_requested(time: float)
signal feedback_requested
const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var elapsed := 0.0
var duration := 0.0
var paused := false
var done := false
var using_movie := false
var score: Dictionary = {}
var fired: Dictionary = {}
var movie: VideoStreamPlayer
var speech: AudioStreamPlayer
var effects: AudioStreamPlayer
var caption: Label
var pause_button: Button
var shade: ColorRect
var resume_button: Button
var film_clock := 0.0
var stall_time := 0.0

func start(data: Dictionary) -> void:
	score = data
	duration = float(data.duration)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 19
	self.theme = theme
	movie = VideoStreamPlayer.new()
	movie.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	movie.expand = true
	movie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(movie)
	# A missing or unsupported local film takes the camera path immediately.
	var path: String = data.get("movie", "")
	if not path.is_empty() and ResourceLoader.exists(path):
		var resource = load(path)
		if resource is VideoStreamTheora:
			movie.stream = resource
			using_movie = true
			movie.play()
	movie.visible = using_movie
	movie.finished.connect(_movie_finished)
	for y in [0, 715]:
		var bar := ColorRect.new()
		bar.color = Color("080e10")
		bar.position = Vector2(0, y)
		bar.size = Vector2(1440, 95)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	caption = Label.new()
	caption.position = Vector2(210, 731)
	caption.size = Vector2(1020, 67)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 27)
	caption.add_theme_color_override("font_color", Color("e4ddca"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	pause_button = _button("暂停 · Esc", Rect2(1058, 35, 160, 48), toggle_pause)
	_button("跳过 · Enter", Rect2(1232, 35, 170, 48), skip)
	shade = ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.03, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	add_child(shade)
	resume_button = _button("继续观看 · Esc", Rect2(570, 345, 300, 60), toggle_pause)
	resume_button.hide()
	var paused_skip := _button("跳过这一段 · Enter", Rect2(570, 425, 300, 55), skip)
	paused_skip.name = "PausedSkip"
	paused_skip.hide()
	speech = AudioStreamPlayer.new()
	effects = AudioStreamPlayer.new()
	for player in [speech, effects]:
		add_child(player)
	speech.volume_db = -1
	effects.volume_db = -9
	pause_button.grab_focus()
	_update_score()

func _button(text: String, rect: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color("162628")
	style.border_color = Color("cbb78b")
	style.border_width_bottom = 1
	button.add_theme_stylebox_override("normal", style)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func():
		feedback_requested.emit()
		action.call()
	)
	add_child(button)
	return button

func _process(delta: float) -> void:
	if done or paused or score.is_empty():
		return
	if using_movie:
		var position := movie.stream_position
		stall_time = stall_time + delta if position <= film_clock else 0.0
		film_clock = position
		# Corrupt/empty/stalled streams must never trap the player.
		if stall_time > 1.5:
			_fallback()
		else:
			elapsed = position
	else:
		elapsed += delta
	_update_score()
	if elapsed >= duration:
		_finish(false)

func _update_score() -> void:
	frame_requested.emit(minf(elapsed, duration))
	caption.text = ""
	for i in range(score.get("cues", []).size()):
		var cue: Dictionary = score.cues[i]
		if elapsed >= float(cue.at) and elapsed < float(cue.until):
			caption.text = cue.get("text", "")
		if elapsed >= float(cue.at) and not fired.has(i):
			fired[i] = true
			var path: String = cue.get("audio", "")
			if not path.is_empty() and ResourceLoader.exists(path):
				var player := effects if cue.get("effect", false) else speech
				player.stream = load(path)
				player.play()

func _movie_finished() -> void:
	if done:
		return
	if elapsed < duration - 0.4:
		_fallback()
	else:
		_finish(false)

func _fallback() -> void:
	using_movie = false
	movie.stop()
	movie.hide()
	# Continue from the current score time; never replay dialogue or choices.

func toggle_pause() -> void:
	set_paused(not paused)

func set_paused(value: bool) -> void:
	if done or paused == value:
		return
	paused = value
	movie.paused = value
	speech.stream_paused = value
	effects.stream_paused = value
	shade.visible = value
	resume_button.visible = value
	get_node("PausedSkip").visible = value
	pause_button.text = "继续 · Esc" if value else "暂停 · Esc"
	if value:
		resume_button.grab_focus()
	else:
		pause_button.grab_focus()
	pause_changed.emit(value)

func _input(event: InputEvent) -> void:
	if done or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE, KEY_SPACE:
			feedback_requested.emit()
			toggle_pause()
		KEY_ENTER:
			feedback_requested.emit()
			skip()
		_:
			return
	get_viewport().set_input_as_handled()

func skip() -> void:
	_finish(true)

func _finish(skipped: bool) -> void:
	if done:
		return
	cancel()
	finished.emit(skipped)

func cancel() -> void:
	if done:
		return
	if paused:
		set_paused(false)
	done = true
	movie.stop()
	speech.stop()
	effects.stop()
	set_process(false)
	set_process_input(false)

func _exit_tree() -> void:
	for player in [speech, effects]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
