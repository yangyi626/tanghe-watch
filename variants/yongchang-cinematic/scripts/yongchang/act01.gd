extends Node
## First act: spatial exploration, readable conversation, a persistent consequence.
const Story = preload("res://scripts/yongchang/story_state.gd")
const Palace = preload("res://scripts/yongchang/palace.gd")
const LaterActs = preload("res://scripts/yongchang/later_acts.gd")
const Cinematic = preload("res://scripts/yongchang/cinematic_player.gd")
const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const UI_CLICK = preload("res://assets/yongchang/sound/ui_click.wav")
const INK := Color("0c171b")
const CREAM := Color("e4ddca")
const MUTED := Color("a5b2ae")
const GOLD := Color("cbb78b")
const SETTINGS := "user://shouwang_yongchang/settings.cfg"
var state = Story.new()
var world: YongchangPalace
var layer: CanvasLayer
var ui: Control
var screen := "title"
var previous_screen := "explore"
var hint: Label
var objective: Label
var subtitle: Label
var reveal := 0.0
var text_speed := 28.0
var volume := 0.65
var sensitivity := 1.0
var music: AudioStreamPlayer
var voice: AudioStreamPlayer
var rain: AudioStreamPlayer
var footsteps: AudioStreamPlayer
var ui_click: AudioStreamPlayer
var autosave := 0.0
var save_error := ""
var current_object := ""
var pending_choice := ""
var inspect_collected := false
var log_entries: Array[String] = []
var menu_note := ""
var viewport_size := Vector2(1440, 810)
var overlay_parents: Array[String] = []
var voiced_line := -1
var first_button := true
var suspended_stream: AudioStream
var suspended_position := 0.0
var test_mode := false
var story_started := false
var fullscreen := false
var quitting := false
var cinematic: Control
var cinematic_mix_active := false
var cinematic_world_mode := Node.PROCESS_MODE_INHERIT
var cinematic_music_db := 0.0
var cinematic_rain_db := 0.0

func _ready() -> void:
	get_tree().auto_accept_quit = false
	test_mode = OS.get_cmdline_user_args().has("--smoke") or OS.get_cmdline_user_args().has("--verify")
	state = _new_state()
	_load_settings()
	_apply_volume()
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 20
	layer = CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = theme
	layer.add_child(ui)
	music = _audio("res://assets/yongchang/music/theme.ogg", -15)
	voice = _audio("", -1)
	voice.finished.connect(_voice_finished)
	rain = _audio("res://assets/yongchang/sound/rain.ogg", -19)
	footsteps = _audio("res://assets/yongchang/sound/step.ogg", -15)
	ui_click = _audio("", -8)
	ui_click.stream = UI_CLICK
	ui_click.max_polyphony = 4
	if music.stream:
		music.play()
	_load_world()
	_show_title()
	if OS.get_cmdline_user_args().has("--smoke"):
		_smoke_preview.call_deferred()

func _audio(path: String, db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = db
	if not path.is_empty() and ResourceLoader.exists(path):
		player.stream = load(path)
		if player.stream is AudioStreamOggVorbis:
			player.stream.loop = path.ends_with("theme.ogg") or path.ends_with("rain.ogg")
	add_child(player)
	return player

func _load_world() -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.free()
	if state.act == 0:
		world = Palace.new()
	else:
		world = LaterActs.new(state.act,state.history,state.inventory)
	add_child(world)
	world.sensitivity = sensitivity
	world.restore(state.player_position, state.camera_angles)
	world.sync_state(state.inventory, state.decision)
	world.focused.connect(_focus)
	world.interacted.connect(_interact)
	if state.act == 0 and not rain.playing:
		rain.play()
	elif state.act > 0:
		rain.stop()

func _chapter_title() -> String:
	return "第%s幕 · %s" % [["一","二","三","四","五"][state.act],state.content.title]

func _speaker_shot() -> String:
	return "emperor" if state.act == 0 else "lead"

func _exit_tree() -> void:
	_stop_audio()

func _stop_audio() -> void:
	suspended_stream = null
	for player in [music, voice, rain, footsteps, ui_click]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))

func _play_ui_click() -> void:
	_apply_volume()
	if volume > 0.0 and not quitting:
		ui_click.play()

func _process(delta: float) -> void:
	_apply_volume()
	if subtitle and is_instance_valid(subtitle) and subtitle.visible_ratio < 1:
		reveal += delta * text_speed
		subtitle.visible_characters = int(reveal)
	if screen == "explore":
		state.elapsed += delta
		autosave += delta
		if autosave > 12:
			_checkpoint()
			autosave = 0
		if world.body.velocity.length() > 0.5 and world.body.is_on_floor() and not footsteps.playing:
			footsteps.pitch_scale = randf_range(0.92, 1.08)
			if footsteps.stream:
				footsteps.play()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if screen == "cinematic" and event.physical_keycode != KEY_F11:
		return
	if event.physical_keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_ESCAPE:
		if screen in ["pause", "settings", "journal"]:
			_back_overlay()
		elif screen in ["about", "new_confirm"]:
			_show_title()
		elif screen == "inspect":
			_show_explore()
		elif screen == "choice_confirm":
			_show_decision()
		elif screen != "title":
			_pause()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_J and screen == "explore":
		_journal()
	elif event.physical_keycode == KEY_SPACE and screen == "dialogue":
		_play_ui_click()
		_next_line()
		get_viewport().set_input_as_handled()

func _clear(next_screen: String) -> void:
	if is_instance_valid(cinematic):
		cinematic.cancel()
		cinematic = null
	_restore_cinematic_mix()
	screen = next_screen
	first_button = true
	subtitle = null
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	world.set_active(false)
	world.end_presentation()
	voice.stop()

func _at(control: Control, rect: Rect2) -> Control:
	control.position = rect.position
	control.size = rect.size
	ui.add_child(control)
	return control

func _label(text: String, rect: Rect2, size_px := 20, color := CREAM) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size_px)
	node.add_theme_color_override("font_color", color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(node, rect)
	return node

func _solid(rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(node, rect)
	return node

func _style(color: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.border_width_bottom = 1
	style.content_margin_left = 22
	style.content_margin_right = 22
	return style

func _button(text: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(Color(0.13,0.20,0.21,0.88) if primary else Color(0.08,0.14,0.16,0.76), Color(0.67,0.61,0.44,0.55)))
	button.add_theme_stylebox_override("hover", _style(Color("2b3f3e"), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color("3b4f49"), GOLD))
	var focus_style := _style(Color(0,0,0,0), GOLD)
	focus_style.border_width_left = 2
	button.add_theme_stylebox_override("focus", focus_style)
	button.pressed.connect(func():
		_play_ui_click()
		callback.call()
	)
	_at(button, rect)
	if first_button:
		first_button = false
		_focus_button.call_deferred(button.get_instance_id())
	return button

func _focus_button(instance_id: int) -> void:
	var button = instance_from_id(instance_id)
	if is_instance_valid(button) and button is Button and button.is_inside_tree():
		button.grab_focus()

func _image(path: String, rect: Rect2, faded := false) -> TextureRect:
	var node := TextureRect.new()
	if ResourceLoader.exists(path):
		node.texture = load(path)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(node, rect)
	if faded:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment(){vec4 c=texture(TEXTURE,UV); c.a*=smoothstep(0.0,0.16,UV.x)*smoothstep(1.0,0.86,UV.x)*smoothstep(1.0,0.68,UV.y); COLOR=c;}"
		var material := ShaderMaterial.new()
		material.shader = shader
		node.material = material
	return node

func _gradient() -> void:
	var rect := _solid(Rect2(0,0,1440,810), Color.WHITE)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){float left=1.0-smoothstep(0.0,0.87,UV.x); float bottom=smoothstep(0.35,1.0,UV.y); COLOR=vec4(0.025,0.055,0.065,max(left*0.96,bottom*0.78));}"
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material

func _backdrop(portrait := "") -> void:
	_image("res://assets/yongchang/visuals/palace_rain.png", Rect2(0,0,1440,810))
	_solid(Rect2(0,0,1440,810), Color(0.025,0.05,0.06,0.65))
	if not portrait.is_empty():
		_image("res://assets/yongchang/visuals/"+portrait+".png", Rect2(780,30,570,780), true)
	_gradient()

func _in_scene(shot: String) -> void:
	world.visible = true
	world.present(shot)
	_gradient()
	_solid(Rect2(0,0,1440,19),INK)
	_solid(Rect2(0,790,1440,20),INK)

func _chapter(eyebrow: String) -> void:
	_label("守望 · 永昌", Rect2(64,35,350,30), 16, GOLD)
	_label(eyebrow, Rect2(64,78,750,45), 28)
	_solid(Rect2(64,135,40,2), GOLD)

func _new_state() -> YongchangStoryState:
	# Every creation/resume path shares the same isolated test save.
	var path: String = Story.SAVE_PATH
	if test_mode:
		path = "user://shouwang_yongchang/verify.json" if OS.get_cmdline_user_args().has("--verify") else "user://shouwang_yongchang/smoke.json"
	return Story.new(path)

func _show_title() -> void:
	story_started = false
	overlay_parents.clear()
	_clear("title")
	world.visible = false
	_backdrop()
	_label("一 段 关 于 守 住 的 故 事", Rect2(84,140,500,32), 17, GOLD)
	_label("守望·永昌", Rect2(78,200,800,110), 76)
	_label("你守住了什么，你就是什么人。", Rect2(87,322,650,45), 24)
	_label("南京宫门至永昌堡", Rect2(87,392,500,35), 20, MUTED)
	_button("走入宫门  →", Rect2(84,458,360,58), _new_game, true)
	var saved = _new_state()
	if saved.load_save():
		_button("继续上次的故事", Rect2(84,532,360,58), _continue_game)
	else:
		_label("首次体验 · 建议佩戴耳机", Rect2(90,541,540,35), 18, MUTED)
	_button("声音与操作", Rect2(84,606,170,48), func(): _settings(true))
	_button("关于本作", Rect2(270,606,174,48), _about)
	_button("退出游戏", Rect2(1170,704,186,48), _quit_story)
	if not menu_note.is_empty():
		_label(menu_note, Rect2(84,746,950,28), 15, MUTED)

func _new_game() -> void:
	if FileAccess.file_exists(state.save_path):
		_clear("new_confirm")
		_backdrop()
		_chapter("重新走入宫门")
		_label("新的故事会替换本机的故事进度。", Rect2(90,250,780,70), 27)
		_button("从头开始", Rect2(90,400,380,58), _start_fresh, true)
		_button("保留进度，返回", Rect2(90,480,380,58), _show_title)
	else:
		_start_fresh()

func _start_fresh() -> void:
	state = _new_state()
	story_started = true
	voiced_line = -1
	state.player_position = Story.START[0]
	_load_world()
	log_entries.clear()
	_checkpoint()
	_intro()

func _intro() -> void:
	_clear("intro")
	_backdrop()
	_chapter("第一幕 · 雨入宫门")
	_label("你来交还兵权。\n也来问一问，跟了你三十年的人，往后去哪里。", Rect2(90,260,760,150), 30)
	_label("WASD 走动 · 鼠标或方向键观察 · E 交谈与查看", Rect2(90,470,880,70), 20, MUTED)
	_button("进入雨中  →", Rect2(90,620,390,60), func(): _play_cinematic("arrival", _show_explore), true)

func _play_cinematic(id: String, after: Callable) -> void:
	_clear("cinematic")
	world.visible = true
	world.begin_cinematic(id)
	cinematic_world_mode = world.process_mode
	cinematic_music_db = music.volume_db
	cinematic_rain_db = rain.volume_db
	cinematic_mix_active = true
	music.volume_db -= 5.0
	rain.volume_db -= 3.0
	cinematic = Cinematic.new()
	ui.add_child(cinematic)
	cinematic.frame_requested.connect(func(time: float): world.cinematic_frame(id, time))
	cinematic.feedback_requested.connect(_play_ui_click)
	cinematic.pause_changed.connect(_pause_cinematic)
	cinematic.finished.connect(func(_skipped: bool): after.call())
	var scores: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/yongchang/act01_cinematics.json"))
	cinematic.start(scores[id])

func _pause_cinematic(value: bool) -> void:
	world.process_mode = Node.PROCESS_MODE_DISABLED if value else cinematic_world_mode
	music.stream_paused = value
	rain.stream_paused = value

func _restore_cinematic_mix() -> void:
	if not cinematic_mix_active:
		return
	_pause_cinematic(false)
	music.volume_db = cinematic_music_db
	rain.volume_db = cinematic_rain_db
	cinematic_mix_active = false

func _continue_game() -> void:
	var restored = _new_state()
	if not restored.load_save():
		menu_note = "这份进度无法读取。可以从头开始新的故事。"
		_show_title()
		return
	state = restored
	story_started = true
	voiced_line = -1
	_load_world()
	_resume_phase()

func _resume_phase() -> void:
	match state.phase:
		"dialogue": _show_line()
		"decision": _show_decision()
		"response": _show_response()
		"complete": _show_complete()
		_: _show_explore()

func _show_explore() -> void:
	_clear("explore")
	world.visible = true
	world.set_active(true)
	_label(_chapter_title(), Rect2(42,30,550,35), 20, CREAM)
	var task: String = state.content.get("objective","去正殿见朱元璋。也可以先在檐下走走。")
	objective = _label("回到宫门，看看等在那里的人。" if state.phase == "departure" else task, Rect2(42,74,840,40), 18, MUTED)
	_label("W A S D 走动     鼠标 / 方向键 环顾     E 察看     J 手记     Esc 暂停", Rect2(42,756,1250,28), 16, CREAM)
	var crosshair := _label("·", Rect2(711,388,20,28), 23, Color(0.9,0.88,0.78,0.6))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint = _label("", Rect2(460,624,520,65), 22)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not save_error.is_empty():
		_label(save_error, Rect2(42,702,1100,40), 16, Color("e8b98f"))
	_focus(world.focus_id)

func _focus(id: String) -> void:
	if not hint or not is_instance_valid(hint):
		return
	var title := ""
	if id == "emperor":
		title = "上前告退" if state.phase == "departure" else "朱元璋 · 上前说话"
	elif id == "exit":
		title = "宫门 · 离开" if state.phase == "departure" else "宫门 · 还不是离开的时候"
	elif id == "lead":
		title = state.content.lead
	elif state.content.objects.has(id):
		title = state.content.objects[id].title
	hint.text = "E   "+title if not title.is_empty() else ""

func _interact(id: String) -> void:
	if screen != "explore":
		return
	_checkpoint()
	if id == "exit":
		if state.phase == "departure":
			_departure()
		return
	if state.phase == "departure":
		if id == "veteran":
			_departure()
		return
	if id == _speaker_shot():
		state.begin_dialogue()
		_checkpoint()
		_show_line()
	elif state.observe(id):
		current_object = id
		inspect_collected = false
		_checkpoint()
		_inspect()

func _inspect() -> void:
	_clear("inspect")
	var data: Dictionary = state.content.objects[current_object]
	if state.act == 0 and current_object == "veteran":
		_inspect_veteran(data)
		return
	_in_scene(current_object)
	if current_object == "veteran":
		world.play_veteran_dialogue()
		_play_voice("veteran_01")
	_chapter(data.title)
	_label(data.speaker, Rect2(90,234,600,35), 19, GOLD)
	_label(data.after if inspect_collected else data.text, Rect2(90,297,680,220), 27)
	var can_collect: bool = data.has("item_id") and not state.inventory.has(data.get("item_id"))
	if can_collect:
		_button("收起这枚棋子" if state.act == 0 else "收起" + data.title, Rect2(90,590,560,58), _collect, true)
	elif data.has("item_id"):
		_label("旧棋子已收入袖中。" if state.act == 0 else "已收好。", Rect2(90,552,680,40), 20, GOLD)
	elif not inspect_collected:
		_button("再看一眼", Rect2(90,575,560,55), func(): inspect_collected = true; _inspect())
	_button("继续走走  →", Rect2(90,674,560,55), _show_explore)

func _inspect_veteran(data: Dictionary) -> void:
	world.visible = true
	world.present("veteran")
	# Keep the portrait clear; speech belongs below the actor, never across his face.
	_solid(Rect2(0,0,1440,19),INK)
	_solid(Rect2(0,790,1440,20),INK)
	_solid(Rect2(0,492,1440,298),Color(0.015,0.025,0.03,0.88))
	_label(data.title,Rect2(72,38,1000,34),24,GOLD)
	_label(data.speaker,Rect2(80,532,1000,34),19,GOLD)
	_label(data.after if inspect_collected else data.text,Rect2(80,575,1270,112),26)
	if not inspect_collected:
		_play_voice("veteran_01")
	world.play_veteran_dialogue("",voice.playing)
	_button("再看一眼",Rect2(80,718,250,48),func(): inspect_collected=true; _inspect())
	_button("继续走走  →",Rect2(1030,718,330,48),_show_explore)

func _voice_finished() -> void:
	if state.act == 0 and is_instance_valid(world):
		world.finish_veteran_speech()

func _collect() -> void:
	var picked := state.collect(current_object)
	if picked:
		inspect_collected = true
		world.hide_chess()
		_checkpoint()
	_inspect()
	if picked:
		world.start_gesture(true)

func _show_line() -> void:
	if state.has_reply():
		_show_reply_response()
		return
	_clear("dialogue")
	var line: Dictionary = state.content.dialogue[state.line_index]
	_in_scene(_speaker_shot())
	_chapter("正殿 · 故人与君臣" if state.act == 0 else state.content.place)
	_label(line.speaker, Rect2(90,270,660,40), 24, GOLD)
	subtitle = _label(line.text, Rect2(90,332,670,160), 31)
	subtitle.visible_characters = 0 if voiced_line != state.line_index else -1
	reveal = 0
	var asked: bool = state.inquiries.has(state.line_index)
	_button("已留意 · “"+line.phrase+"”" if asked else "留意这句话 · “"+line.phrase+"”", Rect2(90,542,650,56), _inquire)
	_button("回应这句话  →", Rect2(90,625,650,58), _next_line, true)
	_button("先回檐下走走" if state.act == 0 else "再走走", Rect2(90,714,265,44), _return_explore)
	_label("Space 继续 / 显示全句", Rect2(390,724,430,28), 16, MUTED)
	if voiced_line != state.line_index:
		_play_voice(line.voice)
		voiced_line = state.line_index

func _inquire() -> void:
	state.inquire()
	_checkpoint()
	var line: Dictionary = state.content.dialogue[state.line_index]
	_clear("inquiry")
	_in_scene(_speaker_shot())
	_chapter("话里的停顿 · “"+line.phrase+"”")
	_label(line.subtext, Rect2(90,235,660,145), 26, MUTED)
	_label(line.followup, Rect2(90,410,660,180), 26)
	_button("把话听下去  →", Rect2(90,662,650,58), _show_line, true)

func _next_line() -> void:
	if subtitle and subtitle.visible_ratio < 1:
		subtitle.visible_characters = -1
		return
	_show_reply_choices()

func _show_reply_choices() -> void:
	_clear("reply_choice")
	_in_scene(_speaker_shot())
	_chapter("你准备怎样回应")
	var line: Dictionary = state.content.dialogue[state.line_index]
	_label(line.speaker + "：“" + line.text + "”", Rect2(90,250,650,150), 27, MUTED)
	for i in range(line.replies.size()):
		_button(line.replies[i].label, Rect2(90,455+i*90,650,70), func(): _reply(i), i == 0)
	_button("再听一遍这句话", Rect2(90,698,650,50), _show_line)

func _reply(index: int) -> void:
	if state.reply(index):
		_checkpoint()
		_show_reply_response()

func _show_reply_response() -> void:
	_clear("reply_response")
	_in_scene(_speaker_shot())
	_chapter("话已出口")
	var index: int = state.replies[state.line_index]
	if index >= 0:
		var reply: Dictionary = state.content.dialogue[state.line_index].replies[index]
		_label(reply.label, Rect2(90,258,650,115), 28, GOLD)
		_label(reply.response, Rect2(90,406,650,200), 28)
	else:
		_label("那句话，已经留在了殿中。", Rect2(90,320,650,120), 30)
	_button("把话说下去  →", Rect2(90,662,650,60), _advance_replied_line, true)

func _advance_replied_line() -> void:
	if not state.advance_line():
		return
	_checkpoint()
	if state.phase == "decision":
		_show_decision()
	else:
		_show_line()

func _return_explore() -> void:
	state.return_to_exploration()
	_checkpoint()
	_show_explore()

func _show_decision() -> void:
	_clear("decision")
	_in_scene(_speaker_shot())
	_chapter("这一刻，你守的是什么？")
	_label("兵符就在眼前。\n他在等你的回答。" if state.act == 0 else state.content.question, Rect2(90,224,640,130), 34)
	if state.act == 0:
		_label("说出口的话，会随你一起出宫。", Rect2(90,380,650,42), 21, MUTED)
	for i in range(state.content.choices.size()):
		var option: Dictionary = state.content.choices[i]
		_button(option.label, Rect2(90,468+i*88,650,65), func(): _confirm_choice(option.id), i == 0)
	_button("还想在檐下想一想" if state.act == 0 else "再走走", Rect2(90,719,650,48), _return_explore)

func _confirm_choice(id: String) -> void:
	pending_choice = id
	_clear("choice_confirm")
	_in_scene("tally" if state.act == 0 else "lead")
	_chapter("你准备这样开口")
	for option: Dictionary in state.content.choices:
		if option.id == id:
			_label(option.label, Rect2(90,257,680,90), 32)
			_label(option.intent, Rect2(90,382,650,110), 25, MUTED)
	_button("就这样说", Rect2(90,574,650,60), _commit_choice, true)
	_button("再想一想", Rect2(90,662,650,55), _show_decision)

func _commit_choice() -> void:
	if state.choose(pending_choice):
		world.set_consequence(state.decision)
		_checkpoint()
		if state.act == 0:
			_play_cinematic(state.decision, func(): _show_response(false))
		else:
			_show_response()

func _show_response(play_audio := true) -> void:
	_clear("response")
	_in_scene("response" if state.act == 0 else state.decision)
	_chapter("御案前" if state.act == 0 else state.content.place)
	if state.act == 0:
		var surrendered: bool = state.decision == "surrender"
		_label("回去吧。路上，慢些走。" if surrendered else "先回去。等朕的旨意。", Rect2(90,265,670,160), 32)
		_label("兵符留在御案。" if surrendered else "兵符仍在你手中。", Rect2(90,470,650,70), 22, MUTED)
		if play_audio:
			_play_voice("emperor_surrender" if surrendered else "emperor_petition")
		_button("起身告退  →", Rect2(90,650,650,60), _leave_hall, true)
	else:
		_label(state.chosen().response, Rect2(90,265,670,290), 29)
		_button("继续  →", Rect2(90,650,650,60), _finish, true)

func _leave_hall() -> void:
	state.phase = "departure"
	_checkpoint()
	_show_explore()

func _departure() -> void:
	_clear("departure")
	_in_scene("veteran")
	world.play_veteran_dialogue(state.decision)
	_chapter("宫门外 · 还在等的人")
	_label(state.chosen().departure, Rect2(90,252,680,310), 29)
	_play_voice("veteran_departure")
	_button("把伞移过去，走出宫门  →", Rect2(90,662,650,60), _finish, true)

func _finish() -> void:
	state.phase = "complete"
	_checkpoint()
	_show_complete()

func _show_complete() -> void:
	_clear("complete")
	_in_scene("ending" if state.act == 4 else ("veteran" if state.act == 0 else state.decision))
	_chapter(_chapter_title() + "  /  幕落")
	if state.act == 4 and state.inventory.size() == Story.ITEMS.size():
		var caption := _label("他守住了城，也守住了这段情义。",Rect2(90,525,820,88),31)
		caption.modulate.a = 0
		var fade := caption.create_tween()
		fade.tween_interval(5.5)
		fade.tween_property(caption,"modulate:a",1.0,1.0)
	else:
		_label(state.chosen().echo, Rect2(90,292,660,180), 31)
	if state.act < 4:
		_button("下一幕 · " + state.chapter(state.act+1).title, Rect2(90,604,500,64), _next_act, true)
	_button("回到片首", Rect2(90,710,390,55), _show_title)
	_button("保存并退出", Rect2(504,710,260,55), _quit_story)

func _next_act() -> void:
	if state.advance_act():
		voiced_line = -1
		_load_world()
		_checkpoint()
		_show_explore()

func _pause() -> void:
	_checkpoint()
	_push_overlay()
	_clear("pause")
	_solid(Rect2(0,0,1440,810), Color(0.02,0.04,0.05,0.92))
	_chapter("雨声还在" if state.act == 0 else _chapter_title())
	_button("继续故事", Rect2(90,240,560,60), _back_overlay, true)
	_button("翻看手记", Rect2(90,328,560,60), _journal)
	_button("声音与操作", Rect2(90,416,560,60), func(): _settings(false))
	_button("保存并回片首", Rect2(90,504,560,60), _show_title)
	_button("保存并退出", Rect2(90,592,560,60), _quit_story)
	_label(save_error if not save_error.is_empty() else "进度已保存。", Rect2(90,690,1000,45), 19, MUTED)

func _journal() -> void:
	_push_overlay()
	_clear("journal")
	_solid(Rect2(0,0,1440,810), Color(0.02,0.04,0.05,0.96))
	_chapter("汤和手记")
	var text := ""
	for id in state.observations:
		var object: Dictionary = state.content.objects[id]
		var collected: bool = not object.has("item_id") or state.inventory.has(object.get("item_id"))
		text += object.title+"\n"+(object.after if collected else object.text)+"\n\n"
	for i in range(state.replies.size()):
		if state.replies[i] >= 0:
			text += state.content.place + " · " + state.content.dialogue[i].replies[state.replies[i]].label + "\n\n"
	if not state.decision.is_empty():
		text += state.chosen().echo + "\n\n"
	if text.is_empty():
		text = "靠近物件、看向它，按 E 察看。"
	var scroll := ScrollContainer.new()
	_at(scroll, Rect2(90,210,1070,415))
	var entry := Label.new()
	entry.text = text
	entry.custom_minimum_size.x = 1010
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_theme_font_size_override("font_size", 24)
	entry.add_theme_color_override("font_color", CREAM)
	scroll.add_child(entry)
	_button("返回", Rect2(90,700,560,55), _back_overlay, true)

func _settings(from_title: bool) -> void:
	_push_overlay()
	_clear("settings")
	_backdrop()
	_chapter("声音与操作")
	_label("总音量", Rect2(90,224,220,35), 22)
	_slider(Rect2(340,232,420,30), 0, 1, volume, func(v): volume = v; _save_settings())
	_label("字幕速度", Rect2(90,312,220,35), 22)
	_slider(Rect2(340,320,420,30), 12, 70, text_speed, func(v): text_speed = v; _save_settings())
	_label("鼠标灵敏度", Rect2(90,400,250,35), 22)
	_slider(Rect2(340,408,420,30), 0.35, 2, sensitivity, func(v): sensitivity = v; world.sensitivity = v; _save_settings())
	_button("切换全屏  ·  F11", Rect2(900,224,370,56), _toggle_fullscreen)
	_label("可随时切换窗口与全屏。\n进度保存在本机，退出后可续玩。", Rect2(900,312,430,90), 19, MUTED)
	_label("W A S D 走动，鼠标或方向键环顾。靠近并看向物件，按 E 察看。\nSpace 显示全句 / 继续对话。J 手记，Esc 暂停，F11 全屏。\n每句可直接选回应；也可以先留意话里的停顿。", Rect2(90,500,1150,120), 21, MUTED)
	_button("返回", Rect2(90,697,560,55), _back_overlay, true)

func _push_overlay() -> void:
	if overlay_parents.is_empty():
		suspended_stream = voice.stream if voice.playing else null
		suspended_position = voice.get_playback_position()
	overlay_parents.append(screen)

func _back_overlay() -> void:
	if overlay_parents.is_empty():
		_resume_phase()
		return
	var parent: String = overlay_parents.pop_back()
	match parent:
		"title": _show_title()
		"intro": _intro()
		"inspect": _inspect()
		"dialogue": _show_line()
		"inquiry": _inquire()
		"reply_choice": _show_reply_choices()
		"reply_response": _show_reply_response()
		"decision": _show_decision()
		"choice_confirm": _confirm_choice(pending_choice)
		"response": _show_response()
		"departure": _departure()
		"complete": _show_complete()
		"pause":
			# Rebuild the menu without pushing another parent.
			var saved_parents := overlay_parents.duplicate()
			_pause()
			overlay_parents.assign(saved_parents)
		_: _show_explore()
	if overlay_parents.is_empty() and suspended_stream:
		voice.stream = suspended_stream
		voice.play(suspended_position)
		suspended_stream = null

func _slider(rect: Rect2, low: float, high: float, value: float, changed: Callable) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = (high-low)/100
	slider.value = value
	slider.value_changed.connect(changed)
	_at(slider, rect)

func _about() -> void:
	_clear("about")
	_backdrop()
	_chapter("关于本作")
	_label(state.chapter(0).historical_note, Rect2(90,230,1020,150), 25)
	_label("画面：MiniMax 生成的叙事图像与 Godot 实时场景。\n声音：MiniMax 角色配音，Suno 生成音乐，程序合成环境声。", Rect2(90,440,1020,150), 22, MUTED)
	_button("返回片首", Rect2(90,697,560,55), _show_title, true)

func _play_voice(id: String) -> void:
	if id.is_empty():
		return
	var path := "res://assets/yongchang/voice/"+id+".mp3"
	if ResourceLoader.exists(path):
		voice.stream = load(path)
		voice.play()

func _checkpoint() -> void:
	if world and world.body:
		state.player_position = world.body.position
		state.camera_angles = world.look
	var error: Error = state.save()
	save_error = "进度暂时无法写入本机（错误 %s）。请保留当前窗口。" % error if error != OK else ""

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		volume = clampf(float(config.get_value("experience", "volume", 0.65)), 0, 1)
		text_speed = clampf(float(config.get_value("experience", "text_speed", 28)), 12, 70)
		sensitivity = clampf(float(config.get_value("experience", "sensitivity", 1)), 0.35, 2)
		fullscreen = bool(config.get_value("experience", "fullscreen", false))
	if not test_mode and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func _toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_save_settings()

func _save_settings() -> void:
	if test_mode:
		return
	var config := ConfigFile.new()
	config.set_value("experience", "volume", volume)
	config.set_value("experience", "text_speed", text_speed)
	config.set_value("experience", "sensitivity", sensitivity)
	config.set_value("experience", "fullscreen", fullscreen)
	DirAccess.make_dir_recursive_absolute(SETTINGS.get_base_dir())
	config.save(SETTINGS)

func _notification(what: int) -> void:
	if not test_mode and what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == "cinematic" and is_instance_valid(cinematic):
		cinematic.set_paused(true)
	if not test_mode and what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(world) and screen in ["explore", "dialogue", "inquiry", "reply_choice", "reply_response", "decision", "choice_confirm", "response", "departure", "inspect"]:
		_pause()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_story()

func _quit_story() -> void:
	if quitting:
		return
	quitting = true
	if is_instance_valid(cinematic):
		cinematic.cancel()
	_restore_cinematic_mix()
	if story_started:
		_checkpoint()
	world.set_active(false)
	set_process(false)
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	# The exit button's feedback must finish before releasing its audio stream.
	if ui_click.playing:
		await get_tree().create_timer(UI_CLICK.get_length() + 0.02).timeout
	_stop_audio()
	# Let the audio thread release its playback references before tree shutdown.
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()

func _smoke_preview() -> void:
	# Explicit local visual review mode, never touches the player's save.
	state.save_path = "user://shouwang_yongchang/smoke.json"
	await get_tree().create_timer(2).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/yongchang-title.png")
	_show_explore()
	await get_tree().create_timer(2).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/yongchang-court.png")
	world.restore(Vector3(0,0.25,-9.4), Vector2.ZERO)
	await get_tree().create_timer(1).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/yongchang-hall.png")
	state.begin_dialogue()
	_show_line()
	await get_tree().create_timer(3).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/yongchang-dialogue.png")
	await _quit_story()
