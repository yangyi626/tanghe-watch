extends Node
## Connects TangheWorld, TangheInterface and TangheCampaign.
## This is the only file that talks to all three; world and UI never talk to each other.

var world: TangheWorld
var ui: TangheInterface
var campaign: TangheCampaign
var hold_progress := 0.0
var last_hold_second := -1
var note_open := false
var has_save := false
var session_started := false

func _ready() -> void:
	_configure_input()
	campaign = CampaignState.campaign
	world = TangheWorld.new()
	add_child(world)
	ui = TangheInterface.new()
	add_child(ui)

	world.approached.connect(_on_approached)
	ui.new_game_requested.connect(_new_game)
	ui.resume_requested.connect(_resume_game)
	ui.primary_requested.connect(_primary)
	ui.probe_requested.connect(_probe)
	ui.choice_requested.connect(_choose)
	ui.close_requested.connect(_close_note)
	ui.menu_requested.connect(_open_menu)
	ui.return_to_dialogue_requested.connect(_render)

	world.build(campaign.current_act(), campaign)
	has_save = FileAccess.file_exists(CampaignState.SAVE_PATH)
	ui.update_hud(campaign)
	ui.show_menu(has_save)

func _configure_input() -> void:
	var keys := {"move_left": KEY_A, "move_right": KEY_D, "move_forward": KEY_W, "move_back": KEY_S, "hold_watch": KEY_SPACE}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("hold_watch", mouse)

# ── game flow ─────────────────────────────────────────────────────────────────

func _new_game() -> void:
	if has_save and not ui.continue_button.disabled:
		ui.hide_menu()
		ui.show_note("开始新故事？", "当前进度会被新故事替换。", "保留旧故事")
		ui.add_button(ui.actions, "确认，重新开始", _start_fresh)
		note_open = true
		return
	_start_fresh()

func _start_fresh() -> void:
	campaign.reset()
	session_started = true
	hold_progress = 0.0
	world.build(campaign.current_act(), campaign)
	ui.hide_menu()
	_save()
	_show_intro()

func _resume_game() -> void:
	if not session_started:
		if not CampaignState.load_game():
			ui.show_menu(false, "存档暂时无法读取，原文件已保留。\n你可以开始一个新故事。")
			return
		session_started = true
		world.build(campaign.current_act(), campaign)
	ui.hide_menu()
	note_open = false
	_render()

func _show_intro() -> void:
	note_open = true
	world.input_enabled = false
	var act := campaign.current_act()
	var prompt := "走进这一夜" if int(campaign.state["act_index"]) == 0 else "往前走"
	ui.show_note("第%s幕 · %s" % [act["number"], act["title"]], act["intro"], prompt)
	ui.update_hud(campaign)

func _on_approached(id: String) -> void:
	var point := campaign.find_interaction(id)
	if point.is_empty():
		return
	world.input_enabled = false
	if point["kind"] in ["clue", "memory"]:
		if not campaign.collect(id):
			_render()
			return
		world.mark_found(id)
		_save()
	elif point["kind"] == "story":
		campaign.begin_dialogue()
		_save()
		_render()
		return
	note_open = true
	ui.show_note(point["label"], point["text"], "记下，继续走")

func _close_note() -> void:
	note_open = false
	if not session_started:
		_open_menu()
		return
	ui.dialogue.hide()
	if _should_auto_begin_dialogue():
		campaign.begin_dialogue()
		_save()
		_render()
		return
	world.input_enabled = campaign.state["phase"] in ["explore", "dialogue", "decision"]
	ui.return_button.visible = campaign.state["phase"] in ["dialogue", "decision"]
	ui.update_hud(campaign)

func _render() -> void:
	note_open = false
	world.input_enabled = campaign.state["phase"] == "explore"
	ui.show_campaign(campaign)
	ui.update_hud(campaign)

func _primary() -> void:
	if campaign.state["phase"] == "dialogue":
		campaign.next_line()
	elif campaign.state["phase"] == "result":
		if campaign.advance():
			world.build(campaign.current_act(), campaign)
			_save()
			_show_intro()
			return
	_save()
	_render()

func _probe() -> void:
	var reply := campaign.ask()
	if reply.is_empty():
		return
	_save()
	_render()
	ui.speech.text += "\n\n" + reply

func _choose(id: String) -> void:
	if not campaign.choose(id):
		return
	hold_progress = 0.0
	last_hold_second = -1
	_save()
	_render()

func _save() -> void:
	var result := CampaignState.save_game()
	has_save = has_save or result == OK
	ui.update_hud(campaign, "已保存" if result == OK else "保存失败，请勿退出")

func _open_menu() -> void:
	world.input_enabled = false
	world.shake = 0.0
	ui.show_menu(has_save or session_started)

# ── helpers ───────────────────────────────────────────────────────────────────

## In act 5, once all accessible memory relics have been collected, the visitor
## should arrive automatically — the player does not need to walk to the story
## point. Returns true only after the last collectible relic is marked.
func _should_auto_begin_dialogue() -> bool:
	if int(campaign.state["act_index"]) != 4:
		return false
	if campaign.state["phase"] != "explore":
		return false
	var act := campaign.current_act()
	var accessible := 0
	var collected := 0
	for point in act["interactions"]:
		if point["kind"] != "memory":
			continue
		var accessible_now := true
		if point.has("requires_memory") and not campaign.state["memories"].has(point["requires_memory"]):
			accessible_now = false
		if accessible_now:
			accessible += 1
			if point["id"] in campaign.state["clues"]:
				collected += 1
	return accessible > 0 and collected >= accessible

# ── input / hold mechanic ─────────────────────────────────────────────────────

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if ui.is_menu and session_started:
			_resume_game()
		elif note_open or (ui.dialogue.visible and campaign.state["phase"] in ["dialogue", "decision"]):
			_close_note()
		else:
			_open_menu()

func _process(delta: float) -> void:
	if ui == null or ui.is_menu or campaign.state["phase"] != "hold":
		return
	var hold_secs: float = float(campaign.current_act().get("hold_seconds", 10))
	var holding := Input.is_action_pressed("hold_watch")
	hold_progress = clampf(hold_progress + delta * (1.0 if holding else -1.5), 0.0, hold_secs)
	ui.hold_bar.value = hold_progress / hold_secs * 100.0
	world.shake = 0.025 if holding else 0.0
	var second := int(hold_progress)
	if holding and second != last_hold_second:
		last_hold_second = second
		var tween := create_tween()
		tween.tween_property(world.camera, "fov", 54.0, 0.15)
		tween.tween_property(world.camera, "fov", 56.0, 0.3)
	if hold_progress >= hold_secs:
		world.shake = 0.0
		campaign.finish_watch()
		_save()
		_render()

