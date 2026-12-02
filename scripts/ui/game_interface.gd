class_name TangheInterface
extends CanvasLayer
## Minimal scene HUD, recoverable reading, keyboard-friendly choices and journal.
signal new_game_requested
signal resume_requested
signal primary_requested
signal previous_requested
signal probe_requested
signal choice_requested(id: String)
signal close_requested
signal menu_requested
signal return_to_dialogue_requested
signal journal_requested
signal volume_changed(value: float)
signal motion_changed(value: bool)
signal credits_requested
signal assist_changed(value: bool)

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
var journal_panel: PanelContainer
var journal_body: VBoxContainer
var scrim: ColorRect
var toast_label: Label
var is_menu := true
var journal_open := false
var controls: Array[Button] = []
var typing := false
var characters := 0.0
var current_phase := "explore"
var current_text := ""
var page: Label
var reading_box: ScrollContainer
var menu_title: Label
var battle_still: TextureRect
var still_tween: Tween
var new_button: Button
var scene_hud: VBoxContainer
var scene_header: HBoxContainer
var dialogue_shade: ColorRect
var menu_shade: ColorRect
var story_font: Font
var combat_panel: PanelContainer
var combat_task: Label
var health_bar: ProgressBar
var stamina_bar: ProgressBar
var barrier_bar: ProgressBar
var ally_status: Label
var rescue_bar: ProgressBar
var combat_controls: Label
var assist_toggle: CheckButton
var work_meter: ProgressBar
var work_subtitle: Label
var layout_frames := 0
var dragon_panel: Control
var dragon_char_label: Label
var dragon_target_label: Label
var dragon_progress_label: Label

func _ready() -> void:
	root=Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; add_child(root)
	battle_still=TextureRect.new();battle_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);battle_still.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;battle_still.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;battle_still.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(battle_still);battle_still.hide()
	story_font=load("res://assets/fonts/TangHeStorySerif.otf")
	var fallbacks:Array[Font]=[load("res://assets/fonts/NotoSansCJKsc-Regular.otf")]
	story_font.fallbacks=fallbacks
	var atmosphere:=ColorRect.new();atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);atmosphere.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var frame_shader:=Shader.new();frame_shader.code="shader_type canvas_item; void fragment(){vec2 p=UV*2.0-1.0;float a=smoothstep(0.35,1.45,length(p*vec2(0.85,1.0)))*0.33;COLOR=vec4(0.015,0.024,0.035,a);}"
	var frame_material:=ShaderMaterial.new();frame_material.shader=frame_shader;atmosphere.material=frame_material;root.add_child(atmosphere)
	var theme:=Theme.new(); theme.default_font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); theme.default_font_size=19
	theme.set_color("font_color","Label",Color("e4ded0")); theme.set_color("font_color","Button",Color("e8dfcd")); theme.set_color("font_disabled_color","Button",Color("777f85"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var s:=StyleBoxFlat.new(); s.bg_color=Color("24303b") if state=="normal" else Color("394550")
		if state=="disabled": s.bg_color=Color("1b252d")
		s.bg_color=Color(0.20,0.22,0.23,0.18) if state=="normal" else Color(0.49,0.42,0.28,0.20)
		if state=="disabled":s.bg_color=Color(0.05,0.07,0.08,0.12)
		s.border_color=Color("c4ad7c") if state in ["focus","hover"] else Color(0.59,0.61,0.59,0.18)
		s.border_width_bottom=1
		s.content_margin_left=14; s.content_margin_right=14; s.content_margin_top=7; s.content_margin_bottom=7
		theme.set_stylebox(state,"Button",s)
	root.theme=theme
	scene_hud=VBoxContainer.new();scene_hud.position=Vector2(50,35);scene_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(scene_hud)
	chapter=_label("",20);chapter.add_theme_font_override("font",story_font);chapter.modulate=Color("d4cbb7");scene_hud.add_child(chapter)
	inventory=_label("",12);inventory.modulate=Color("a4b2b9");scene_hud.add_child(inventory)
	objective=_label("",14);objective.modulate=Color("c1c8c7");scene_hud.add_child(objective)
	var header:=HBoxContainer.new();scene_header=header;header.add_theme_constant_override("separation",14);header.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);header.position=Vector2(-300,35);root.add_child(header)
	save_status=_label("",14);save_status.custom_minimum_size.x=110;header.add_child(save_status)
	add_button(header,"行记 J",func():journal_requested.emit())
	add_button(header,"暂停",func():menu_requested.emit())
	return_button=Button.new();return_button.text="回到对话  Tab";return_button.pressed.connect(func():return_to_dialogue_requested.emit());root.add_child(return_button);return_button.hide()
	toast_label=_label("",17);toast_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;root.add_child(toast_label)
	dialogue_shade=_shade("shader_type canvas_item;void fragment(){float a=smoothstep(0.0,0.55,UV.y)*0.89;COLOR=vec4(0.018,0.031,0.042,a);}")
	dialogue=_panel();dialogue.add_theme_stylebox_override("panel",StyleBoxEmpty.new());root.add_child(dialogue)
	var stack:=_padded_stack(dialogue,8)
	var heading:=HBoxContainer.new();stack.add_child(heading)
	speaker=_label("",23);speaker.add_theme_font_override("font",story_font);speaker.modulate=Color("d9c19a");speaker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(speaker)
	page=_label("",14);page.modulate=Color("9ba9ad");heading.add_child(page)
	reading_box=ScrollContainer.new();reading_box.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;reading_box.size_flags_vertical=Control.SIZE_EXPAND_FILL;stack.add_child(reading_box)
	speech=_label("",22);speech.add_theme_constant_override("line_spacing",10);speech.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;speech.size_flags_horizontal=Control.SIZE_EXPAND_FILL;reading_box.add_child(speech)
	hint=_label("",16);hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hint.modulate=Color("b5b5a9");stack.add_child(hint)
	actions=VBoxContainer.new();actions.add_theme_constant_override("separation",7);stack.add_child(actions);dialogue.hide()
	hold_panel=_panel();root.add_child(hold_panel);var hs:=_padded_stack(hold_panel,22)
	hold_label=_label("",22);hs.add_child(hold_label);hold_bar=ProgressBar.new();hold_bar.show_percentage=false;hold_bar.custom_minimum_size.y=12;hs.add_child(hold_bar)
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("c5a25d");hold_bar.add_theme_stylebox_override("fill",fill);hold_panel.hide()
	combat_panel=_panel();combat_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new());root.add_child(combat_panel)
	var cs:=_padded_stack(combat_panel,4);cs.add_theme_constant_override("separation",5)
	health_bar=_combat_meter(cs,"汤和",100,"b8bdb0")
	stamina_bar=_combat_meter(cs,"气力",100,"bd9e62")
	barrier_bar=_combat_meter(cs,"挡板",120,"899fa5")
	ally_status=_label("",14);ally_status.modulate=Color("d9c59f");cs.add_child(ally_status)
	rescue_bar=ProgressBar.new();rescue_bar.show_percentage=false;rescue_bar.custom_minimum_size=Vector2(190,5);cs.add_child(rescue_bar);rescue_bar.hide()
	combat_panel.hide()
	combat_task=_label("",18);combat_task.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;combat_task.add_theme_font_override("font",story_font);root.add_child(combat_task);combat_task.hide()
	combat_controls=_label("",14);combat_controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;combat_controls.modulate=Color("abb5b7");root.add_child(combat_controls);combat_controls.hide()
	work_meter=ProgressBar.new();work_meter.show_percentage=false;work_meter.custom_minimum_size=Vector2(240,7);root.add_child(work_meter);work_meter.hide()
	work_subtitle=_label("",18);work_subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;work_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	work_subtitle.add_theme_constant_override("outline_size",3);work_subtitle.add_theme_color_override("font_outline_color",Color(0.02,0.035,0.05,0.95))
	root.add_child(work_subtitle);work_subtitle.hide()
	scrim=ColorRect.new();scrim.color=Color(0.02,0.035,0.05,0.46);scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_child(scrim)
	menu_shade=_shade("shader_type canvas_item;void fragment(){float a=(1.0-smoothstep(0.25,0.78,UV.x))*0.88;COLOR=vec4(0.012,0.024,0.037,a);}")
	menu=_panel();menu.add_theme_stylebox_override("panel",StyleBoxEmpty.new());root.add_child(menu)
	var menu_scroll:=ScrollContainer.new();menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;menu.add_child(menu_scroll)
	var ms:=_padded_stack(menu_scroll,12);ms.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ms.add_theme_constant_override("separation",18)
	var imprint:=_label("望 秦 社  呈 献",13);imprint.modulate=Color("a5b4b9");ms.add_child(imprint)
	menu_title=_label("守 望",100);menu_title.add_theme_font_override("font",story_font);menu_title.modulate=Color("e4d9bc");ms.add_child(menu_title)
	var subtitle:=_label("汤 和  /  一段留下来的故事",23);subtitle.add_theme_font_override("font",story_font);subtitle.modulate=Color("c1b59c");ms.add_child(subtitle)
	var line:=HSeparator.new();line.modulate=Color(0.72,0.64,0.46,0.50);ms.add_child(line)
	var desc:=_label("一道宫门，一夜海潮。\n你守住了什么，你就是什么人。",18);desc.add_theme_font_override("font",story_font);desc.add_theme_constant_override("line_spacing",9);desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ms.add_child(desc)
	menu_message=_label("WASD 行走  ·  走近交谈  ·  Enter 继续",13);menu_message.modulate=Color("99aab0");menu_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ms.add_child(menu_message)
	continue_button=add_button(ms,"继续守望",func():resume_requested.emit())
	new_button=add_button(ms,"开始新故事",func():new_game_requested.emit())
	var links:=HBoxContainer.new();ms.add_child(links)
	var options:=VBoxContainer.new();options.hide()
	add_button(links,"设置",func():options.visible=not options.visible)
	add_button(links,"史实与署名",func():credits_requested.emit())
	ms.add_child(options)
	var volume_row:=HBoxContainer.new();options.add_child(volume_row);volume_row.add_child(_label("音量",14))
	var volume:=HSlider.new();volume.min_value=0;volume.max_value=1;volume.step=0.05;volume.value=0.65;volume.size_flags_horizontal=Control.SIZE_EXPAND_FILL;volume.value_changed.connect(func(v):volume_changed.emit(v));volume_row.add_child(volume)
	var motion:=CheckButton.new();motion.text="减少镜头晃动";motion.toggled.connect(func(v):motion_changed.emit(v));options.add_child(motion)
	assist_toggle=CheckButton.new();assist_toggle.text="宽容战斗（更宽的格挡时机，减轻来敌伤害）";assist_toggle.toggled.connect(func(v):assist_changed.emit(v));options.add_child(assist_toggle)
	journal_panel=_panel();root.add_child(journal_panel);var js:=_padded_stack(journal_panel,28)
	var jh:=HBoxContainer.new();js.add_child(jh);var jt:=_label("行记 · 留下的话",26);jt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;jh.add_child(jt)
	add_button(jh,"返回 Esc",func():journal_requested.emit())
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;js.add_child(scroll)
	journal_body=VBoxContainer.new();journal_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;journal_body.add_theme_constant_override("separation",18);scroll.add_child(journal_body);journal_panel.hide()
	# Dragon dance HUD: char display + walk-to-target hint. Built before the first _layout() call.
	dragon_panel=Control.new();dragon_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(dragon_panel)
	dragon_char_label=_label("",64);dragon_char_label.add_theme_font_override("font",story_font);dragon_char_label.modulate=Color("f5d87a");dragon_panel.add_child(dragon_char_label)
	dragon_target_label=_label("",18);dragon_target_label.modulate=Color("e0c185");dragon_panel.add_child(dragon_target_label)
	dragon_progress_label=_label("",17);dragon_progress_label.modulate=Color("a09070");dragon_panel.add_child(dragon_progress_label)
	dragon_panel.hide()
	get_viewport().size_changed.connect(_layout);_layout()

func _panel() -> PanelContainer:
	var result:=PanelContainer.new();var s:=StyleBoxFlat.new();s.bg_color=Color(0.025,0.043,0.055,0.94);s.border_color=Color("9d8b68");s.border_width_top=1;result.add_theme_stylebox_override("panel",s);return result

func _shade(code:String)->ColorRect:
	var rect:=ColorRect.new();rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader:=Shader.new();shader.code=code
	var material:=ShaderMaterial.new();material.shader=shader;rect.material=material
	root.add_child(rect);return rect

func _padded_stack(parent:Control,padding:int)->VBoxContainer:
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,padding)
	parent.add_child(margin);var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",10);margin.add_child(stack);return stack

func _label(text:String,size:int)->Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);label.mouse_filter=Control.MOUSE_FILTER_IGNORE;return label

func _combat_meter(parent: Control, title: String, maximum: float, color: String) -> ProgressBar:
	var row:=HBoxContainer.new();parent.add_child(row)
	var caption:=_label(title,13);caption.custom_minimum_size.x=44;row.add_child(caption)
	var meter:=ProgressBar.new();meter.max_value=maximum;meter.show_percentage=false;meter.custom_minimum_size=Vector2(190,7);meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var fill:=StyleBoxFlat.new();fill.bg_color=Color(color);meter.add_theme_stylebox_override("fill",fill)
	var background:=StyleBoxFlat.new();background.bg_color=Color(0.12,0.17,0.19,0.85);meter.add_theme_stylebox_override("background",background)
	row.add_child(meter);return meter

func add_button(parent:Control,text:String,callback:Callable,gold:bool=false)->Button:
	var button:=Button.new();button.text=text;button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.pressed.connect(callback)
	if gold:button.add_theme_color_override("font_color",Color("efd18d"))
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	if parent==actions:controls.append(button)
	return button

func clear_actions()->void:
	controls.clear()
	for child in actions.get_children():actions.remove_child(child);child.queue_free()

func _layout()->void:
	if root==null:return
	var v:=get_viewport().get_visible_rect().size
	var margin:=maxf(24,v.x*0.065)
	var width:=minf(1100,v.x-margin*2)
	var height:=350 if current_phase=="decision" else 285 if current_phase=="result" else 295 if current_phase=="ending" else 260 if current_phase=="note" else 245
	dialogue.position=Vector2((v.x-width)/2,v.y-height-28);dialogue.size=Vector2(width,height)
	dialogue_shade.position=Vector2(0,v.y-height-120);dialogue_shade.size=Vector2(v.x,height+120)
	menu_shade.position=Vector2.ZERO;menu_shade.size=v
	hold_panel.position=Vector2((v.x-minf(760,width))/2,v.y-155);hold_panel.size=Vector2(minf(760,width),120)
	var menu_height:=minf(700,v.y-64)
	menu.position=Vector2(margin,maxf(25,(v.y-menu_height)/2));menu.size=Vector2(minf(470,v.x-margin*2),menu_height)
	journal_panel.position=Vector2(margin,25);journal_panel.size=Vector2(v.x-margin*2,v.y-50)
	return_button.position=Vector2(margin,v.y-74)
	toast_label.position=Vector2(margin,v.y-205 if current_phase=="hold" else v.y-105);toast_label.size=Vector2(v.x-margin*2,40)
	objective.custom_minimum_size.x=minf(850,v.x-340)
	combat_panel.position=Vector2(margin,v.y-177);combat_panel.size=Vector2(265,130)
	combat_task.position=Vector2(margin,30);combat_task.size=Vector2(v.x-margin*2,35)
	combat_controls.position=Vector2(margin,v.y-42);combat_controls.size=Vector2(v.x-margin*2,28)
	if current_phase=="combat":toast_label.position.y=v.y-95
	work_meter.position=Vector2((v.x-240)/2,v.y-62);work_meter.size=Vector2(240,7)
	var subtitle_width:=minf(width,880)
	work_subtitle.position=Vector2((v.x-subtitle_width)/2,v.y-202);work_subtitle.size=Vector2(subtitle_width,90)
	dragon_char_label.position=Vector2((v.x-90)/2,26);dragon_char_label.size=Vector2(90,96)
	dragon_target_label.position=Vector2((v.x-720)/2,v.y-88);dragon_target_label.size=Vector2(720,34)
	dragon_progress_label.position=Vector2((v.x-720)/2,v.y-54);dragon_progress_label.size=Vector2(720,30)

func show_menu(has_save:bool,message:String="")->void:
	is_menu=true;scrim.show();menu.show();continue_button.disabled=not has_save;dialogue.hide();hold_panel.hide();return_button.hide();toast_label.hide()
	combat_panel.hide();combat_task.hide();combat_controls.hide()
	work_meter.hide();work_subtitle.hide()
	dialogue_shade.hide();menu_shade.show();scene_hud.hide();scene_header.hide();scrim.color=Color(0.02,0.035,0.05,0.10)
	if not message.is_empty():menu_message.text=message
	if has_save:continue_button.grab_focus()
	else:new_button.grab_focus()

func hide_menu()->void:
	is_menu=false;menu.hide();menu_shade.hide();scrim.hide();toast_label.show();scene_hud.show();scene_header.show()

func update_hud(campaign:TangheCampaign,save_msg:String="")->void:
	var act:=campaign.current_act();chapter.text="第%s幕  /  %s" % [act["number"],act["title"]];objective.text=act["objective"]
	inventory.text=act["place"]+"   ·   旧物 %d / 4" % campaign.state["memories"].size()
	if not save_msg.is_empty():save_status.text=save_msg
	objective.visible=current_phase=="explore"

func text(title:String,body:String,annotation:String="",instant:bool=false)->void:
	speaker.text=title;speech.text=body;current_text=body;hint.text=annotation
	characters=0;speech.visible_characters=-1 if instant else 0;typing=not instant;reading_box.scroll_vertical=0
	# Wrapped labels recompute their minimum height after container sorting.
	# Reapply the bounded panel once those deferred sizes have settled.
	layout_frames=3

func reveal()->bool:
	if not typing:return false
	typing=false;speech.visible_characters=-1;return true

func _process(delta:float)->void:
	if layout_frames>0:
		_layout();layout_frames-=1
	if typing and dialogue.visible and not is_menu and not journal_open:
		characters+=delta*48;speech.visible_characters=int(characters)
		if characters>=current_text.length():typing=false;speech.visible_characters=-1

func show_note(title:String,body:String,button_text:String="继续")->void:
	current_phase="note";dialogue.show();hold_panel.hide();return_button.hide();clear_actions();page.text=""
	combat_panel.hide();combat_task.hide();combat_controls.hide()
	work_meter.hide();work_subtitle.hide()
	dialogue_shade.show()
	text(title,body);add_button(actions,button_text,func():close_requested.emit());_layout()

func show_campaign(campaign:TangheCampaign)->void:
	current_phase=campaign.state["phase"];clear_actions();hold_panel.hide();return_button.hide();dialogue.show();page.text=""
	combat_panel.hide();combat_task.hide();combat_controls.hide();work_meter.hide();work_subtitle.hide();inventory.show()
	dialogue_shade.visible=current_phase not in ["explore","combat","work"]
	objective.visible=current_phase=="explore"
	if current_phase!="hold":battle_still.hide()
	match current_phase:
		"work":dialogue.hide();combat_task.show();work_meter.show()
		"explore":dialogue.hide()
		"reading","dialogue":
			var line:=campaign.current_line();text(line["speaker"],line["text"],line.get("hint",""))
			var idx:=int(campaign.state["read_line"] if current_phase=="reading" else campaign.state["line"])
			var count:int=campaign.reading_lines().size() if current_phase=="reading" else campaign.current_act()["dialogue"].size()
			page.text="%d / %d" % [idx+1,count]
			var key:="%s:%d" % [campaign.current_act()["id"],idx]
			if current_phase=="dialogue" and line.has("probe") and key not in campaign.state["asked"]:add_button(actions,"追问 · "+line["probe"],func():probe_requested.emit(),true)
			var row:=HBoxContainer.new();actions.add_child(row)
			row.add_theme_constant_override("separation",20)
			add_button(row,"继续  Enter  ›",func():primary_requested.emit())
			if idx>0:add_button(row,"回看上一句",func():previous_requested.emit())
			add_button(row,"先看看四周",func():close_requested.emit())
		"decision":
			text("这一刻，你守的是什么？","三个缺口，你只能亲自守一个。" if int(campaign.state["act_index"])==3 else "你已经听见了他们。现在，留下你自己的话。","数字键选择 · 也可以先回到场景继续探索。",true)
			for index in range(campaign.current_act()["choices"].size()):
				var choice:Dictionary=campaign.current_act()["choices"][index];var id:String=choice["id"]
				var available:=campaign.choice_available(choice)
				var btn:=add_button(actions,"%d   %s" % [index+1,choice["label"]],func():choice_requested.emit(id),choice.get("gold",false))
				btn.disabled=not available
				if not available:btn.text="尚未解锁 · "+choice["label"];btn.tooltip_text="需要本幕发现的线索。" if choice.has("requires_clue") else "只有守城曾失守时，才会想到这句话。"
			add_button(actions,"再看看四周",func():close_requested.emit())
		"combat_ready":
			var gate:String=campaign.state["selected_gate"]
			var supported:=campaign.gate_supported(gate)
			var supporters:Dictionary={"east":"乡亲们","south":"王福的亲兵","north":"援军"}
			var body:String="来敌从外墙攀上来了。挡住他们，也别忘了身后的人。\n"+supporters[gate]+"带着木板来了，会帮你撑住侧面。" if supported else "来敌从外墙攀上来了。这一处，先由你亲自挡住。\n看清刀的起手，再还击；有人受伤时，回身接他下去。"
			text("你站在"+TangheGuardEncounter.GATE_NAMES[gate]+"前",body,"WASD 移动 · 左键 / U 攻击 · 右键 / F 格挡 · 空格闪避 · 按住 R 蓄力 · 靠近按住 E 救援",true)
			add_button(actions,"拔剑，守住这一处  Enter",func():primary_requested.emit(),true)
			if int(campaign.state["encounter"].get("attempt",0))>0:page.text="再回到这一处"
		"combat":dialogue.hide();dialogue_shade.hide()
		"result":
			var beats:=campaign.result_lines();var index:=int(campaign.state["result_beat"])
			if index<beats.size():text(beats[index]["speaker"],beats[index]["text"]);page.text="%d / %d" % [index+1,beats.size()+1]
			else:text("天亮之后" if int(campaign.state["act_index"])==3 else "这句话，留在了他们心里",campaign.result_text(),"",true)
			add_button(actions,"继续" if index<beats.size() else "往前走",func():primary_requested.emit())
		"ending":
			var ending:Dictionary=TangheCampaign.ENDINGS[campaign.state["ending"]]
			text(ending["title"],ending["text"],"你望见了他们，你就有责任守住他们。",true)
			add_button(actions,"看完这段守望 · 史实与署名",func():credits_requested.emit(),true)
			add_button(actions,"回到标题",func():menu_requested.emit())
	_layout()

func show_combat(battle: TangheGuardEncounter) -> void:
	current_phase="combat";dialogue.hide();dialogue_shade.hide();hold_panel.hide();clear_actions()
	combat_panel.show();combat_task.show();combat_controls.show();inventory.hide();objective.hide()
	combat_controls.text="左键 / U  攻击     F / 右键  格挡     空格  闪避     R  蓄力     E  救援"
	update_combat(battle,"");_layout()

func update_combat(battle: TangheGuardEncounter, caption: String) -> void:
	health_bar.value=battle.health;stamina_bar.value=battle.stamina;barrier_bar.value=battle.barrier_health
	combat_task.text="守住"+TangheGuardEncounter.GATE_NAMES[battle.gate]+"  ·  挡下来敌 %d / %d" % [battle.defeated,TangheGuardEncounter.ENEMY_COUNT]
	if battle.wounded and not battle.rescued:
		ally_status.text="伤者还在墙上 · 靠近按住 E";rescue_bar.visible=true;rescue_bar.value=battle.rescue_progress*100
		if caption.is_empty():caption="回身接他下去。挡板还在替你争时间。"
	else:
		ally_status.text="伤者已撤离" if battle.rescued else "有人在你身后";rescue_bar.hide()
	toast_label.text=caption

func show_combat_failure(reason: String) -> void:
	current_phase="combat_failed";combat_panel.hide();combat_task.hide();combat_controls.hide()
	dialogue.show();dialogue_shade.show();clear_actions();page.text=""
	text("再回到那一处",reason,"前面留下的承诺还在。喘一口气，回到这次守点。",true)
	add_button(actions,"回到守点  Enter",func():primary_requested.emit(),true)
	add_button(actions,"歇一会儿  Esc",func():menu_requested.emit())
	_layout()

func update_work(work: TangheCommunityWork, position: Vector2) -> void:
	combat_task.text=work.title()
	work_meter.value=work.progress*100
	toast_label.text=work.caption()+ ("  ·  按住 E" if position.distance_to(work.goal())<work.reach_radius() else "  ·  WASD 走近")

func show_work_speech(speaker_name: String, body: String) -> void:
	work_subtitle.text=speaker_name+"\n"+body;work_subtitle.show()

func show_dragon(stage_ref: TangheDragonStage) -> void:
	current_phase = "dragon_dance"
	dialogue.hide(); dialogue_shade.hide(); hold_panel.hide()
	combat_panel.hide(); combat_task.hide(); combat_controls.hide()
	work_meter.hide(); work_subtitle.hide(); clear_actions(); page.text = ""
	dragon_panel.show()
	dragon_char_label.text = stage_ref.current_char()
	var done := stage_ref.all_chars_shown()
	var total := mini(TangheDragonStage.CHARS.size(), stage_ref.node_count)
	dragon_progress_label.text = "·  ".repeat(done) + "○  " + "·  ".repeat(maxi(0, total - done - 1))
	dragon_target_label.text = "WASD 走到光圈" if stage_ref.status == "walking" else "举灯——"
	objective.hide(); inventory.hide()
	_layout()

func update_dragon(stage_ref: TangheDragonStage) -> void:
	if dragon_panel == null or not dragon_panel.visible: return
	dragon_char_label.text = stage_ref.current_char()
	var done := stage_ref.all_chars_shown()
	var total := mini(TangheDragonStage.CHARS.size(), stage_ref.node_count)
	dragon_progress_label.text = "·  ".repeat(done) + "○  " + "·  ".repeat(maxi(0, total - done - 1))
	match stage_ref.status:
		"walking": dragon_target_label.text = "WASD 走到光圈"
		"arrived": dragon_target_label.text = "举灯——"
		"complete": dragon_target_label.text = "天下太平"

func hide_dragon() -> void:
	if dragon_panel != null: dragon_panel.hide()
	current_phase = "result"

func show_journal(entries:Array,title:String="行记 · 留下的话")->void:
	journal_open=true;scrim.color=Color(0.02,0.035,0.05,0.65);scrim.show();journal_panel.show()
	for child in journal_body.get_children():journal_body.remove_child(child);child.queue_free()
	var caption:=_label(title,24);caption.modulate=Color("e0c185");journal_body.add_child(caption)
	if entries.is_empty():entries=[{"title":"还没有记录","text":"走近一个人，听完一句话。你愿意记住的，会留在这里。"}]
	for entry in entries:
		var heading:=_label(entry["title"],20);heading.modulate=Color("d7bd8d");journal_body.add_child(heading)
		var content:=_label(entry["text"],19);content.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;journal_body.add_child(content)

func close_journal()->void:
	journal_open=false;journal_panel.hide()
	if not is_menu:scrim.hide()

func flash_battle(name:String)->void:
	var path:="res://assets/battle/"+name+".png"
	if not ResourceLoader.exists(path):return
	if still_tween!=null:still_tween.kill()
	battle_still.texture=load(path);battle_still.modulate=Color(1,1,1,0);battle_still.scale=Vector2.ONE;battle_still.show()
	still_tween=create_tween().set_parallel(true)
	still_tween.tween_property(battle_still,"modulate:a",0.72,0.20)
	still_tween.tween_property(battle_still,"scale",Vector2(1.025,1.025),1.4)
	still_tween.chain().tween_property(battle_still,"modulate:a",0.0,0.6)
