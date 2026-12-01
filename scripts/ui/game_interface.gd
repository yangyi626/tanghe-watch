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

func _ready() -> void:
	root=Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; add_child(root)
	battle_still=TextureRect.new();battle_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);battle_still.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;battle_still.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;battle_still.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(battle_still);battle_still.hide()
	var theme:=Theme.new(); theme.default_font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); theme.default_font_size=19
	theme.set_color("font_color","Label",Color("e4ded0")); theme.set_color("font_color","Button",Color("e8dfcd")); theme.set_color("font_disabled_color","Button",Color("777f85"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var s:=StyleBoxFlat.new(); s.bg_color=Color("24303b") if state=="normal" else Color("394550")
		if state=="disabled": s.bg_color=Color("1b252d")
		s.border_color=Color("b59c68") if state=="focus" else Color("526069"); s.set_border_width_all(1); s.set_corner_radius_all(3)
		s.content_margin_left=18; s.content_margin_right=18; s.content_margin_top=10; s.content_margin_bottom=10
		theme.set_stylebox(state,"Button",s)
	root.theme=theme
	var hud:=VBoxContainer.new();hud.position=Vector2(36,25);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(hud)
	chapter=_label("",21);chapter.modulate=Color("d9bd83");hud.add_child(chapter)
	objective=_label("",17);hud.add_child(objective)
	inventory=_label("",14);inventory.modulate=Color("9caeaf");hud.add_child(inventory)
	var header:=HBoxContainer.new();header.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);header.position=Vector2(-280,25);root.add_child(header)
	save_status=_label("",14);save_status.custom_minimum_size.x=110;header.add_child(save_status)
	add_button(header,"行记 J",func():journal_requested.emit())
	add_button(header,"暂停",func():menu_requested.emit())
	return_button=Button.new();return_button.text="回到对话  Tab";return_button.pressed.connect(func():return_to_dialogue_requested.emit());root.add_child(return_button);return_button.hide()
	toast_label=_label("",17);toast_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;root.add_child(toast_label)
	dialogue=_panel();root.add_child(dialogue)
	var stack:=_padded_stack(dialogue,24)
	var heading:=HBoxContainer.new();stack.add_child(heading)
	speaker=_label("",24);speaker.modulate=Color("e5c88c");speaker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(speaker)
	page=_label("",14);page.modulate=Color("9ba9ad");heading.add_child(page)
	reading_box=ScrollContainer.new();reading_box.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;reading_box.size_flags_vertical=Control.SIZE_EXPAND_FILL;stack.add_child(reading_box)
	speech=_label("",22);speech.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;speech.size_flags_horizontal=Control.SIZE_EXPAND_FILL;reading_box.add_child(speech)
	hint=_label("",16);hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hint.modulate=Color("b5b5a9");stack.add_child(hint)
	actions=VBoxContainer.new();actions.add_theme_constant_override("separation",7);stack.add_child(actions);dialogue.hide()
	hold_panel=_panel();root.add_child(hold_panel);var hs:=_padded_stack(hold_panel,22)
	hold_label=_label("",22);hs.add_child(hold_label);hold_bar=ProgressBar.new();hold_bar.show_percentage=false;hold_bar.custom_minimum_size.y=12;hs.add_child(hold_bar)
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("c5a25d");hold_bar.add_theme_stylebox_override("fill",fill);hold_panel.hide()
	scrim=ColorRect.new();scrim.color=Color(0.02,0.035,0.05,0.65);scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_child(scrim)
	menu=_panel();root.add_child(menu)
	var menu_scroll:=ScrollContainer.new();menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;menu.add_child(menu_scroll)
	var ms:=_padded_stack(menu_scroll,32);ms.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ms.add_theme_constant_override("separation",16)
	ms.add_child(_label("望 秦 社   /   2026 OSGJ",15))
	menu_title=_label("守望 · 汤和",49);menu_title.modulate=Color("ead2a1");ms.add_child(menu_title)
	ms.add_child(_label("你守住了什么，你就是什么人。",22))
	var desc:=_label("从南京的一道宫门，走到宁村所的万家灯火。\n五幕人生，一场关于留下来的选择。",18);desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ms.add_child(desc)
	menu_message=_label("WASD / 方向键 行走 · 右键拖动视角\n走近自动交谈；E 重看 · Enter 继续 · J 行记",16);menu_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ms.add_child(menu_message)
	continue_button=add_button(ms,"继续守望",func():resume_requested.emit())
	new_button=add_button(ms,"开始新故事",func():new_game_requested.emit())
	var volume_row:=HBoxContainer.new();ms.add_child(volume_row);volume_row.add_child(_label("音量",15))
	var volume:=HSlider.new();volume.min_value=0;volume.max_value=1;volume.step=0.05;volume.value=0.65;volume.size_flags_horizontal=Control.SIZE_EXPAND_FILL;volume.value_changed.connect(func(v):volume_changed.emit(v));volume_row.add_child(volume)
	var motion:=CheckButton.new();motion.text="减少镜头晃动";motion.toggled.connect(func(v):motion_changed.emit(v));ms.add_child(motion)
	add_button(ms,"史实、制作与署名",func():credits_requested.emit())
	journal_panel=_panel();root.add_child(journal_panel);var js:=_padded_stack(journal_panel,28)
	var jh:=HBoxContainer.new();js.add_child(jh);var jt:=_label("行记 · 留下的话",26);jt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;jh.add_child(jt)
	add_button(jh,"返回 Esc",func():journal_requested.emit())
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;js.add_child(scroll)
	journal_body=VBoxContainer.new();journal_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;journal_body.add_theme_constant_override("separation",18);scroll.add_child(journal_body);journal_panel.hide()
	get_viewport().size_changed.connect(_layout);_layout()

func _panel() -> PanelContainer:
	var result:=PanelContainer.new();var s:=StyleBoxFlat.new();s.bg_color=Color(0.035,0.06,0.08,0.96);s.border_color=Color("a28a5a");s.border_width_top=2;s.set_corner_radius_all(3);result.add_theme_stylebox_override("panel",s);return result

func _padded_stack(parent:Control,padding:int)->VBoxContainer:
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,padding)
	parent.add_child(margin);var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",10);margin.add_child(stack);return stack

func _label(text:String,size:int)->Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);label.mouse_filter=Control.MOUSE_FILTER_IGNORE;return label

func add_button(parent:Control,text:String,callback:Callable,gold:bool=false)->Button:
	var button:=Button.new();button.text=text;button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.pressed.connect(callback)
	if gold:button.add_theme_color_override("font_color",Color("efd18d"))
	parent.add_child(button)
	if parent==actions:controls.append(button)
	return button

func clear_actions()->void:
	controls.clear()
	for child in actions.get_children():actions.remove_child(child);child.queue_free()

func _layout()->void:
	if root==null:return
	var v:=get_viewport().get_visible_rect().size
	var margin:=maxf(20,v.x*0.035)
	var width:=minf(1180,v.x-margin*2)
	var height:=390 if current_phase=="decision" else 400 if current_phase=="result" else 350 if current_phase=="ending" else 310
	dialogue.position=Vector2((v.x-width)/2,v.y-height-22);dialogue.size=Vector2(width,height)
	hold_panel.position=Vector2((v.x-minf(760,width))/2,v.y-155);hold_panel.size=Vector2(minf(760,width),120)
	var menu_height:=minf(735,v.y-40)
	menu.position=Vector2(margin,maxf(20,(v.y-menu_height)/2));menu.size=Vector2(minf(535,v.x-margin*2),menu_height)
	journal_panel.position=Vector2(margin,25);journal_panel.size=Vector2(v.x-margin*2,v.y-50)
	return_button.position=Vector2(margin,v.y-74)
	toast_label.position=Vector2(margin,v.y-205 if current_phase=="hold" else v.y-105);toast_label.size=Vector2(v.x-margin*2,40)
	objective.custom_minimum_size.x=minf(850,v.x-340)

func show_menu(has_save:bool,message:String="")->void:
	is_menu=true;scrim.show();menu.show();continue_button.disabled=not has_save;dialogue.hide();hold_panel.hide();return_button.hide();toast_label.hide()
	if not message.is_empty():menu_message.text=message
	if has_save:continue_button.grab_focus()
	else:new_button.grab_focus()

func hide_menu()->void:
	is_menu=false;menu.hide();scrim.hide();toast_label.show()

func update_hud(campaign:TangheCampaign,save_msg:String="")->void:
	var act:=campaign.current_act();chapter.text="第%s幕  /  %s" % [act["number"],act["title"]];objective.text=act["objective"]
	inventory.text=act["place"]+"   ·   旧物 %d / 4" % campaign.state["memories"].size()
	if not save_msg.is_empty():save_status.text=save_msg

func text(title:String,body:String,annotation:String="",instant:bool=false)->void:
	speaker.text=title;speech.text=body;current_text=body;hint.text=annotation
	characters=0;speech.visible_characters=-1 if instant else 0;typing=not instant;reading_box.scroll_vertical=0

func reveal()->bool:
	if not typing:return false
	typing=false;speech.visible_characters=-1;return true

func _process(delta:float)->void:
	if typing and dialogue.visible and not is_menu and not journal_open:
		characters+=delta*48;speech.visible_characters=int(characters)
		if characters>=current_text.length():typing=false;speech.visible_characters=-1

func show_note(title:String,body:String,button_text:String="继续")->void:
	current_phase="note";dialogue.show();hold_panel.hide();return_button.hide();clear_actions();page.text=""
	text(title,body);add_button(actions,button_text,func():close_requested.emit());_layout()

func show_campaign(campaign:TangheCampaign)->void:
	current_phase=campaign.state["phase"];clear_actions();hold_panel.hide();return_button.hide();dialogue.show();page.text=""
	if current_phase!="hold":battle_still.hide()
	match current_phase:
		"explore":dialogue.hide()
		"reading","dialogue":
			var line:=campaign.current_line();text(line["speaker"],line["text"],line.get("hint",""))
			var idx:=int(campaign.state["read_line"] if current_phase=="reading" else campaign.state["line"])
			var count:int=campaign.reading_lines().size() if current_phase=="reading" else campaign.current_act()["dialogue"].size()
			page.text="%d / %d" % [idx+1,count]
			var key:="%s:%d" % [campaign.current_act()["id"],idx]
			if current_phase=="dialogue" and line.has("probe") and key not in campaign.state["asked"]:add_button(actions,"追问 · "+line["probe"],func():probe_requested.emit(),true)
			add_button(actions,"继续  Enter",func():primary_requested.emit())
			var row:=HBoxContainer.new();actions.add_child(row)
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
		"hold":
			dialogue.hide();hold_panel.show();hold_label.text="按住空格或鼠标左键 · 守住"+{"east":"东门","south":"南门","north":"北门"}[campaign.state["selected_gate"]]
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

func show_journal(entries:Array,title:String="行记 · 留下的话")->void:
	journal_open=true;scrim.show();journal_panel.show()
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
