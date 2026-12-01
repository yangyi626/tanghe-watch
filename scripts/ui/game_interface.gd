class_name TangheInterface
extends CanvasLayer
## Declarative UI built entirely in GDScript — no .tscn dependency.

signal new_game_requested
signal resume_requested
signal primary_requested
signal probe_requested
signal choice_requested(id: String)
signal close_requested
signal menu_requested
signal return_to_dialogue_requested

var root: Control
var menu: PanelContainer
var continue_button: Button
var chapter: Label
var objective: Label
var inventory: Label
var save_status: Label
var dialogue: PanelContainer
var speaker: Label
var speech: Label
var hint: Label
var actions: VBoxContainer
var hold_panel: PanelContainer
var hold_bar: ProgressBar
var hold_label: Label
var return_button: Button
var menu_message: Label
var is_menu := true

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var theme := Theme.new()
	theme.default_font = load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	theme.default_font_size = 19
	theme.set_color("font_color", "Label", Color("e2ddd0"))
	theme.set_color("font_color", "Button", Color("ede6d5"))
	theme.set_color("font_disabled_color", "Button", Color("6f7378"))
	for s_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("28313e") if s_name == "normal" else Color("3c4854")
		if s_name == "disabled": s.bg_color = Color("1a222e")
		s.border_color = Color("826e47") if s_name == "focus" else Color("59606a")
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		s.content_margin_left = 18
		s.content_margin_right = 18
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		theme.set_stylebox(s_name, "Button", s)
	root.theme = theme

	# HUD (top-left)
	var header := VBoxContainer.new()
	header.position = Vector2(32, 24)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(header)
	chapter = _label("守望 · 汤和", 25)
	header.add_child(chapter)
	objective = _label("", 17)
	header.add_child(objective)
	inventory = _label("", 15)
	inventory.modulate = Color("c5ab74")
	header.add_child(inventory)
	save_status = _label("", 14)
	save_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	save_status.position = Vector2(-270, 29)
	save_status.size.x = 180
	root.add_child(save_status)
	var menu_button := Button.new()
	menu_button.text = "菜单"
	menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_button.position = Vector2(-95, 20)
	menu_button.pressed.connect(func(): menu_requested.emit())
	root.add_child(menu_button)

	# Return to dialogue (bottom-left)
	return_button = Button.new()
	return_button.text = "继续对话"
	return_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	return_button.position = Vector2(32, -68)
	return_button.pressed.connect(func(): return_to_dialogue_requested.emit())
	root.add_child(return_button)
	return_button.hide()

	# Dialogue panel (bottom-wide)
	dialogue = _panel()
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue.offset_left = 170
	dialogue.offset_right = -170
	dialogue.offset_top = -352
	dialogue.offset_bottom = -24
	root.add_child(dialogue)
	var stack := _padded_stack(dialogue)
	speaker = _label("", 22)
	speaker.modulate = Color("d3b677")
	stack.add_child(speaker)
	speech = _label("", 21)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(speech)
	hint = _label("", 15)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color("b2b8c0")
	stack.add_child(hint)
	actions = VBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	stack.add_child(actions)
	dialogue.hide()

	# Hold panel (act 4)
	hold_panel = _panel()
	hold_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hold_panel.offset_left = 300
	hold_panel.offset_right = -300
	hold_panel.offset_top = -150
	hold_panel.offset_bottom = -32
	root.add_child(hold_panel)
	var hold_stack := _padded_stack(hold_panel)
	hold_label = _label("按住空格或鼠标左键 · 守住", 22)
	hold_stack.add_child(hold_label)
	hold_bar = ProgressBar.new()
	hold_bar.custom_minimum_size.y = 18
	hold_bar.show_percentage = false
	hold_stack.add_child(hold_bar)
	hold_panel.hide()

	# Title / main menu
	menu = _panel()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menu.offset_left = 70
	menu.offset_right = 580
	menu.offset_top = -260
	menu.offset_bottom = 260
	root.add_child(menu)
	var ms := _padded_stack(menu, 32)
	ms.add_theme_constant_override("separation", 18)
	ms.add_child(_label("望秦社  /  2026 OSGJ", 17))
	var title := _label("守望 · 汤和", 48)
	title.modulate = Color("e5ca8d")
	ms.add_child(title)
	ms.add_child(_label("你守住了什么，你就是什么人。", 22))
	var desc := _label("从南京的一道宫门，走到宁村所的万家灯火。\n每一个等你的人，都有一个值得停下的理由。", 18)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ms.add_child(desc)
	menu_message = _label("WASD 移动  ·  右键拖动视角\n走近人物与旧物，自动触发。", 16)
	menu_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ms.add_child(menu_message)
	continue_button = add_button(ms, "继续守望", func(): resume_requested.emit())
	add_button(ms, "开始新故事", func(): new_game_requested.emit())
	ms.add_child(_label("叙事原型 0.1  ·  场景、人物与声音仍在制作", 14))

# ── helpers ───────────────────────────────────────────────────────────────────

func _panel() -> PanelContainer:
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.055, 0.075, 0.105, 0.96)
	s.border_color = Color("82704d")
	s.border_width_top = 2
	s.set_corner_radius_all(4)
	pc.add_theme_stylebox_override("panel", s)
	return pc

func _padded_stack(parent: Control, pad: int = 22) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, pad)
	parent.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	return vbox

func _label(text: String, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl

func add_button(parent: Control, text: String, callback: Callable, gold: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.pressed.connect(callback)
	if gold:
		btn.add_theme_color_override("font_color", Color("f4cf75"))
	parent.add_child(btn)
	return btn

func clear_actions() -> void:
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()

# ── public API ────────────────────────────────────────────────────────────────

func show_menu(has_save: bool, message: String = "") -> void:
	is_menu = true
	menu.show()
	continue_button.disabled = not has_save
	dialogue.hide()
	hold_panel.hide()
	return_button.hide()
	if not message.is_empty():
		menu_message.text = message

func hide_menu() -> void:
	is_menu = false
	menu.hide()

func update_hud(campaign: TangheCampaign, save_msg: String = "") -> void:
	var act := campaign.current_act()
	chapter.text = "第%s幕  %s" % [act["number"], act["title"]]
	objective.text = act["place"] + "  /  " + act["objective"]
	inventory.text = "旧物 %d / 4   ·   WASD 行走  /  右键拖动视角  /  Esc 菜单" % campaign.state["memories"].size()
	if not save_msg.is_empty():
		save_status.text = save_msg

func show_note(title: String, text: String, button_text: String = "收好，继续走") -> void:
	dialogue.show()
	hold_panel.hide()
	return_button.hide()
	speaker.text = title
	speech.text = text
	hint.text = ""
	clear_actions()
	add_button(actions, button_text, func(): close_requested.emit())

func show_campaign(campaign: TangheCampaign) -> void:
	clear_actions()
	hold_panel.hide()
	return_button.hide()
	dialogue.show()
	hint.text = ""
	match campaign.state["phase"]:
		"explore":
			dialogue.hide()
		"dialogue":
			var line := campaign.current_line()
			speaker.text = line["speaker"]
			# Act 5: if Zhu Yuanzhang personally attends, replace "使者" with his name.
			if int(campaign.state["act_index"]) == 4 and campaign.state["flags"].get("imperial_aid", false):
				speaker.text = "朱元璋"
			speech.text = line["text"]
			hint.text = line.get("hint", "")
			var key := "%s:%s" % [campaign.current_act()["id"], campaign.state["line"]]
			if line.has("probe") and key not in campaign.state["asked"]:
				add_button(actions, "追问 · " + line["probe"], func(): probe_requested.emit(), true)
			add_button(actions, "继续听", func(): primary_requested.emit())
			add_button(actions, "先看看四周", func(): close_requested.emit())
			return_button.show()
		"decision":
			speaker.text = "这一刻，你守的是什么？"
			speech.text = "三个缺口，你只能亲自守一个。" if int(campaign.state["act_index"]) == 3 \
				else "你可以先看看四周，再回来作决定。"
			for choice in campaign.current_act()["choices"]:
				var cid: String = choice["id"]
				var btn := add_button(actions, choice["label"],
					func(): choice_requested.emit(cid), choice.get("gold", false))
				btn.disabled = not campaign.choice_available(choice)
				if btn.disabled:
					btn.text = "尚未解锁 · " + choice["label"]
			add_button(actions, "先看看四周", func(): close_requested.emit())
			return_button.show()
		"hold":
			dialogue.hide()
			hold_panel.show()
			hold_label.text = "按住空格或鼠标左键 · 守住" + {
				"east": "东门", "south": "南门", "north": "北门"
			}.get(campaign.state["selected_gate"], "")
		"result":
			speaker.text = "天亮之后" if int(campaign.state["act_index"]) == 3 \
				else "这句话，留在了他们心里"
			speech.text = campaign.result_text()
			add_button(actions, "往前走", func(): primary_requested.emit())
		"ending":
			var ending: Dictionary = TangheCampaign.ENDINGS[campaign.state["ending"]]
			speaker.text = ending["title"]
			speech.text = ending["text"]
			hint.text = "你望见了他们，你就有责任守住他们。"
			add_button(actions, "回到标题", func(): menu_requested.emit())



