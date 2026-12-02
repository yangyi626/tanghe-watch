extends Node
## Orchestrates production narrative, world, UI and sound without changing native tools.

var world: TangheWorld
var ui: TangheInterface
var campaign: TangheCampaign
var sound: TangheSoundscape
var encounter: TangheGuardEncounter
var encounter_events: Array[Dictionary] = []
var community_work: TangheCommunityWork
var work_events: Array[Dictionary] = []
var work_voice_step := -1
var dragon_stage: TangheDragonStage
var dragon_overhead := false
var dragon_overhead_clock := 0.0
var voice: TangheVoice
var story_director: TangheStoryDirector
var note_open := false
var note_kind := ""
var has_save := false
var session_started := false
var suspended := false
var save_clock := 0.0
var step_clock := 0.0
var settings := ConfigFile.new()
var audit_enabled := false
var audit_clock := 0.0

func _ready() -> void:
	_configure_input()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	if OS.has_feature("web"):
		get_viewport().scaling_3d_scale = 0.85
	campaign=CampaignState.campaign
	world=TangheWorld.new();add_child(world)
	ui=TangheInterface.new();add_child(ui)
	sound=TangheSoundscape.new();add_child(sound)
	voice=TangheVoice.new();add_child(voice)
	story_director=TangheStoryDirector.new();add_child(story_director);story_director.configure(world,voice,campaign)
	voice.began.connect(_voice_began);voice.ended.connect(_voice_ended)
	story_director.silence_changed.connect(func(value):sound.dramatic_silence=value;sound.apply_volume())
	story_director.caption_changed.connect(func(speaker,text):ui.text(speaker,text);ui.reveal())
	tree_exiting.connect(sound.shutdown)
	world.approached.connect(_on_approached)
	world.nearest_changed.connect(func(text):
		if not suspended and campaign.state["phase"]=="explore":ui.toast_label.text=text)
	ui.new_game_requested.connect(_new_game);ui.resume_requested.connect(_resume_game)
	ui.primary_requested.connect(_primary);ui.previous_requested.connect(_previous)
	ui.probe_requested.connect(_probe);ui.choice_requested.connect(_choose)
	ui.close_requested.connect(_close_note);ui.menu_requested.connect(_open_menu)
	ui.return_to_dialogue_requested.connect(_render);ui.journal_requested.connect(_journal)
	ui.volume_changed.connect(_volume);ui.motion_changed.connect(_motion)
	ui.credits_requested.connect(_credits)
	ui.assist_changed.connect(_assist)
	world.build(campaign.current_act(),campaign)
	has_save=CampaignState.has_save()
	settings.load("user://tanghe_settings.cfg")
	sound.volume=settings.get_value("sound","volume",0.65)
	voice.volume=sound.volume
	world.reduced_motion=settings.get_value("display","reduced_motion",false)
	campaign.state["assist_mode"] = settings.get_value("gameplay","assist",false)
	sound.configure(0)
	ui.update_hud(campaign);ui.show_menu(has_save);world.title_view()
	get_tree().auto_accept_quit=false
	if OS.has_feature("web"):
		var browser=JavaScriptBridge.get_interface("window")
		audit_enabled="audit=1" in str(browser.location.search)

func _configure_input() -> void:
	var mapping:={"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],"combat_attack":[KEY_U],"combat_guard":[KEY_F],"combat_evade":[KEY_SPACE],"combat_charge":[KEY_R],"interact":[KEY_E]}
	for name in mapping:
		if not InputMap.has_action(name):InputMap.add_action(name)
		for key in mapping[name]:
			var ev:=InputEventKey.new();ev.physical_keycode=key;InputMap.action_add_event(name,ev)
	for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var mouse:=InputEventMouseButton.new();mouse.button_index=button
		InputMap.action_add_event("combat_attack" if button==MOUSE_BUTTON_LEFT else "combat_guard",mouse)

func _new_game() -> void:
	if has_save:
		ui.hide_menu();sound.paused(false)
		ui.show_note("开始新的守望？","新的故事将替换当前进度。选择保留，可以回到原来的故事。","保留原来的故事")
		ui.add_button(ui.actions,"确认，开始新故事",_start_fresh)
		note_open=true;note_kind="confirm";return
	_start_fresh()

func _start_fresh() -> void:
	story_director.cancel();story_director.sequence_events.clear();story_director.set_paused(false)
	campaign.reset();campaign.state["assist_mode"] = settings.get_value("gameplay","assist",false)
	session_started=true;suspended=false;encounter=null;encounter_events.clear();community_work=null;work_events.clear()
	work_voice_step=-1
	world.build(campaign.current_act(),campaign);sound.configure(0);sound.paused(false);ui.hide_menu();_save();_show_intro()

func _resume_game() -> void:
	if not session_started:
		if not CampaignState.load_game():
			ui.show_menu(false,"存档暂时无法读取，原文件已保留。\n可以开始新故事，或保留文件等待恢复。");return
		session_started=true;world.build(campaign.current_act(),campaign)
		sound.configure(int(campaign.state["act_index"]))
	ui.hide_menu();sound.paused(false);world.pause_encounter(false);story_director.set_paused(false);note_open=false;note_kind="";_render()
	if CampaignState.recovered_backup:ui.save_status.text="已恢复备份"

func _show_intro() -> void:
	note_open=true;note_kind="intro";world.input_enabled=false;world.release_focus()
	var act:=campaign.current_act();ui.show_note("第%s幕 · %s" % [act["number"],act["title"]],act["intro"],"走进这一夜" if int(campaign.state["act_index"])==0 else "往前走")
	ui.update_hud(campaign)

func _on_approached(id:String) -> void:
	if ui.is_menu or ui.journal_open:return
	if not campaign.interact(id):return
	suspended=false;note_open=false;world.input_enabled=false
	if id in campaign.state["clues"]:world.mark_found(id)
	sound.cue("bell" if campaign.find_interaction(id)["kind"] in ["clue","memory"] else "cloth",-9)
	_save();_render()

func _close_note() -> void:
	story_director.cancel()
	ui.reveal()
	if note_kind=="confirm":note_open=false;note_kind="";_open_menu();return
	if note_open:
		note_open=false;note_kind="";ui.dialogue.hide();ui.dialogue_shade.hide();ui.current_phase="explore";ui.objective.show();world.input_enabled=true;world.release_focus();return
	if campaign.state["phase"]=="reading":
		campaign.state["phase"]=campaign.state["read_return"]
		_save()
	suspended=campaign.state["phase"] in ["dialogue","decision"]
	ui.dialogue.hide();ui.dialogue_shade.hide();ui.return_button.visible=suspended
	ui.current_phase="explore";ui.objective.show()
	world.input_enabled=campaign.state["phase"] in ["explore","dialogue","decision"];world.release_focus()
	ui.toast_label.text="Tab · 回到对话。也可以先看看四周。" if suspended else ""

func _render(play_voice: bool = true) -> void:
	note_open=false;note_kind="";suspended=false
	if campaign.state["phase"]=="result" and int(campaign.state["act_index"])==3 and world.combat_stage==null and not campaign.state["combat_report"].is_empty() and not campaign.state["combat_report"].get("legacy_hold",false):
		encounter=TangheGuardEncounter.new()
		if encounter.restore_finished(campaign.state["combat_report"]):
			var gate_x:float={"east":-5.0,"south":0.0,"north":5.0}[encounter.gate]
			encounter.player_position=Vector2(float(campaign.state["position"][0])-gate_x,float(campaign.state["position"][1])+2.0)
			world.enter_encounter(encounter)
	world.input_enabled=campaign.state["phase"] in ["explore","work"]
	ui.show_campaign(campaign);ui.update_hud(campaign)
	match campaign.state["phase"]:
		"work":
			if community_work == null or community_work.choice != campaign.state["work_task"]["choice"] or community_work.status != "active":
				community_work = TangheCommunityWork.new();community_work.configure(campaign.state["work_task"]["choice"],campaign.state["work_task"])
				work_voice_step=-1
			world.release_focus();world.show_work(community_work)
			ui.update_work(community_work,Vector2(world.player.position.x,world.player.position.z))
			if work_voice_step>=0 and voice.is_playing():
				var speech:=_community_speech(work_voice_step);ui.show_work_speech(speech["speaker"],speech["text"])
		"combat_ready":
			if encounter == null or encounter.status != "ready" or encounter.gate != campaign.state["selected_gate"]:
				encounter = TangheGuardEncounter.new()
				encounter.configure(campaign.state["selected_gate"],campaign.gate_supported(campaign.state["selected_gate"]),campaign.state["assist_mode"])
				world.enter_encounter(encounter)
		"combat":
			if encounter != null and encounter.status == "failed": ui.show_combat_failure(encounter.failure_reason)
			elif encounter != null: ui.show_combat(encounter)
		"reading":world.focus(campaign.state["read_id"])
		"dragon_dance":
			if dragon_stage == null or dragon_stage.status == "complete":
				_enter_dragon()
			else:
				_update_dragon(0.0)
		"dialogue","decision","result":
			var id:=""
			for point in campaign.current_act()["interactions"]:
				if point["kind"]=="story":id=point["id"]
			if not story_director.busy:world.focus(id)
			if campaign.state["phase"]=="result" and int(campaign.state["act_index"])==3:
				sound.music.stop()
		"ending":_show_ending()
		_:world.release_focus()
	var performed_caption:=story_director.performed_caption()
	if not performed_caption.is_empty():ui.text(performed_caption["speaker"],performed_caption["text"]);ui.reveal()
	if play_voice and campaign.state["phase"] != "work":story_director.line()

func _primary() -> void:
	if ui.reveal():return
	if story_director.busy:story_director.skip();return
	if note_open:_close_note();return
	if campaign.state["phase"] == "combat_ready": _begin_encounter();return
	if campaign.state["phase"] == "combat" and encounter != null and encounter.status == "failed": _retry_encounter();return
	if campaign.state["phase"] in ["reading","dialogue"]:campaign.next_line()
	elif campaign.state["phase"]=="result":
		if int(campaign.state["result_beat"])<campaign.result_lines().size():campaign.state["result_beat"]+=1
		elif campaign.advance():
			story_director.cancel()
			world.build(campaign.current_act(),campaign);sound.configure(int(campaign.state["act_index"]));_save();_show_intro();return
	_save();_render()

func _previous() -> void:
	campaign.previous_line();_save();_render()

func _probe() -> void:
	var line:=campaign.current_line()
	var reply:=campaign.ask()
	if reply.is_empty():return
	_save();_render(false);ui.reveal()
	story_director.probe(line["probe"],reply,line["speaker"])

func _choose(id:String) -> void:
	if not campaign.choose(id):return
	world.actor.gesture=0.4;sound.cue("cloth",-5)
	_save();_render(false)
	if campaign.state["phase"]=="result" and int(campaign.state["act_index"])<3:story_director.choice(id)
	else:story_director.line()

func _enter_dragon() -> void:
	dragon_stage = TangheDragonStage.new()
	dragon_overhead = false
	dragon_overhead_clock = 0.0
	var node_count := campaign.dragon_node_count()
	var hero := Vector2(world.player.position.x, world.player.position.z)
	dragon_stage.configure(node_count, hero)
	world.input_enabled = true
	world.release_focus()
	world.show_dragon(dragon_stage)
	sound.music.stop()
	ui.show_dragon(dragon_stage)

func _update_dragon(delta: float) -> void:
	if dragon_stage == null: return
	var player_pos := Vector2(world.player.position.x, world.player.position.z)
	if delta > 0:
		dragon_stage.advance(delta, Vector2.ZERO, player_pos)
		world.update_dragon_actors(dragon_stage)
	if dragon_stage.status == "arrived" and not dragon_overhead:
		dragon_overhead = true
		dragon_overhead_clock = 0.0
		world.input_enabled = false
		world.show_dragon_overhead(dragon_stage)
		ui.update_dragon(dragon_stage)
	if dragon_overhead:
		dragon_overhead_clock += delta
		if dragon_overhead_clock > 2.4:
			dragon_overhead = false
			var confirmed := dragon_stage.char_index
			dragon_stage.confirm()
			campaign.advance_dragon(confirmed)
			if campaign.state["phase"] == "dragon_dance":
				world.input_enabled = true
				world.release_dragon_overhead()
				ui.show_dragon(dragon_stage)
			else:
				world.release_dragon_overhead()
				world.show_dragon_complete()
				ui.hide_dragon()
				_save()
				await get_tree().create_timer(1.8).timeout
				_render()
			return
	if dragon_stage.drum_signal:
		sound.cue("bell", -12)
	ui.update_dragon(dragon_stage)

func _begin_encounter() -> void:
	if encounter == null or not campaign.begin_watch(): return
	encounter.begin();world.pause_encounter(false)
	_save();_render()

func _retry_encounter() -> void:
	if not campaign.retry_watch(encounter): return
	encounter = null
	_save();_render()

func _remember_position() -> void:
	campaign.state["position"]=[world.player.position.x,world.player.position.z]
	campaign.state["yaw"]=world.yaw

func _save() -> void:
	_remember_position()
	var result:=CampaignState.save_game();has_save=has_save or result==OK
	if result==OK and OS.has_feature("web"):JavaScriptBridge.force_fs_sync()
	ui.update_hud(campaign,"已保存" if result==OK else "保存未完成")

func _open_menu() -> void:
	if ui.journal_open:ui.close_journal()
	if session_started:_save()
	world.input_enabled=false;world.shake=0;world.pause_encounter(true);story_director.set_paused(true);ui.show_menu(has_save or session_started);sound.paused(true)

func _journal() -> void:
	if ui.journal_open:
		ui.close_journal()
		if not ui.is_menu:sound.paused(false);world.pause_encounter(false);story_director.set_paused(false);_render()
		return
	if ui.is_menu:return
	world.input_enabled=false;world.shake=0;world.pause_encounter(true);story_director.set_paused(true);_save();sound.paused(true);ui.show_journal(campaign.journal())

func _credits() -> void:
	world.input_enabled=false;world.shake=0
	var entries:Array=[]
	var book:Dictionary=campaign.narrative.book
	for text in book.get("credits",[]):entries.append({"title":"守望 · 汤和","text":text})
	entries.append({"title":"制作与素材","text":"望秦社。程序化场景、分段角色、原创合成配乐与音效：本项目。汤和与朱元璋模型：Tripo Studio HD，具体版本与来源见仓库 docs/ASSETS.md。Noto Sans CJK：SIL OFL。部分几何辅助逻辑参考 QIN.EXE，保留 MIT 许可。"})
	ui.show_journal(entries,"故事之后 · 史实与署名")

func _show_ending() -> void:
	var id:String=campaign.state["ending"]
	if id in ["lights","retire"]:
		var scene:Dictionary=campaign.acts[3].duplicate(true)
		scene["interactions"]=[];world.build(scene,campaign)
	world.ending(id);sound.music.stop()

func _volume(value:float) -> void:
	sound.volume=value;sound.apply_volume();settings.set_value("sound","volume",value);settings.save("user://tanghe_settings.cfg")
	voice.volume=value;voice.player.volume_db=linear_to_db(value*0.95)

func _voice_began(speaker: String,_text: String) -> void:
	sound.speech_active=true;sound.apply_volume()
	world.actor.speaking=speaker=="汤和"
	for npc in world.people.values():npc.speaking=false
	var point:=story_director.point_for(speaker)
	if speaker!="汤和" and world.people.has(point):world.people[point].speaking=true
	if world.combat_stage!=null and speaker!="汤和" and world.combat_stage.helper!=null:world.combat_stage.helper.speaking=true

func _voice_ended() -> void:
	sound.speech_active=false;sound.apply_volume()
	world.actor.speaking=false
	for npc in world.people.values():npc.speaking=false
	if world.combat_stage!=null and world.combat_stage.helper!=null:world.combat_stage.helper.speaking=false

func _motion(value:bool) -> void:
	world.reduced_motion=value;settings.set_value("display","reduced_motion",value);settings.save("user://tanghe_settings.cfg")

func _assist(value: bool) -> void:
	settings.set_value("gameplay","assist",value);settings.save("user://tanghe_settings.cfg")
	campaign.state["assist_mode"] = value
	if campaign.state["phase"] == "combat_ready": encounter = null

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_ESCAPE:
		if ui.journal_open:
			ui.close_journal()
			if not ui.is_menu:sound.paused(false);world.pause_encounter(false);story_director.set_paused(false);_render()
		elif ui.is_menu and session_started:_resume_game()
		elif note_open or (ui.dialogue.visible and campaign.state["phase"] in ["reading","dialogue","decision"]):_close_note()
		else:_open_menu()
		get_viewport().set_input_as_handled();return
	if ui.is_menu:return
	if event.keycode==KEY_J:_journal();get_viewport().set_input_as_handled();return
	if ui.journal_open:return
	if event.keycode==KEY_TAB and suspended:_render();get_viewport().set_input_as_handled();return
	if event.keycode==KEY_ENTER and not suspended:
		if note_open or campaign.state["phase"] in ["reading","dialogue","result","combat_ready"] or (campaign.state["phase"] == "combat" and encounter != null and encounter.status == "failed"):_primary();get_viewport().set_input_as_handled()
	if campaign.state["phase"]=="decision" and event.keycode>=KEY_1 and event.keycode<=KEY_3:
		var choices:Array=campaign.current_act()["choices"];var index:int=event.keycode-KEY_1
		if index<choices.size():_choose(choices[index]["id"])
		get_viewport().set_input_as_handled()

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if session_started:_save()
		get_tree().quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and session_started and ui!=null and not ui.is_menu:_open_menu()

func _process(delta:float) -> void:
	if audit_enabled and ui!=null:
		audit_clock+=delta
		if audit_clock>0.15:
			audit_clock=0
			# Read-only local QA observation, opt-in by URL. No commands or network transport.
			var snapshot:={"state":campaign.state,"menu":ui.is_menu,"journal":ui.journal_open,"note":note_open,"suspended":suspended,"typing":ui.typing,"text":ui.speech.text,"speaker":ui.speaker.text,"position":[world.player.position.x,world.player.position.z],"fps":Engine.get_frames_per_second(),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"frames":Engine.get_process_frames(),"combat":encounter.snapshot() if encounter != null else {},"work":community_work.checkpoint() if community_work!=null else {},"work_goal":[community_work.goal().x,community_work.goal().y] if community_work!=null else [],"work_progress":community_work.progress if community_work!=null else 0,"voice":{"enabled":not voice.silent,"playing":voice.is_playing(),"requests":voice.requests.size(),"completed":voice.completed.size(),"missing":voice.missing},"performance_busy":story_director.busy}
			var browser=JavaScriptBridge.get_interface("window")
			var parser=JavaScriptBridge.get_interface("JSON")
			browser.__tanghe_observation=parser.parse(JSON.stringify(snapshot))
	if ui==null or ui.is_menu or ui.journal_open or not session_started:return
	if campaign.state["phase"]=="dragon_dance" and dragon_stage!=null:
		_update_dragon(delta)
		return
	campaign.state["play_seconds"]+=delta
	save_clock+=delta;step_clock+=delta
	if world.actor.moving and step_clock>0.42:sound.cue("step_soft" if world.stage in ["road","village"] else "step",-10);step_clock=0
	if save_clock>5:_save();save_clock=0

func _physics_process(delta: float) -> void:
	if ui == null or ui.is_menu or ui.journal_open or not session_started: return
	if campaign.state["phase"] == "work" and community_work != null:
		var position := Vector2(world.player.position.x,world.player.position.z)
		var interacting := Input.is_action_pressed("interact")
		if community_work.choice == "listen":
			var listening := interacting and position.distance_to(community_work.goal()) < community_work.reach_radius()
			if listening and work_voice_step != community_work.step:
				work_voice_step=community_work.step
				var speech := _community_speech(community_work.step)
				if community_work.step!=1:world.frame_speaker(speech["speaker"],speech["point"])
				voice.say(speech["speaker"],speech["text"])
				ui.show_work_speech(speech["speaker"],speech["text"])
			elif not listening and work_voice_step != -1:
				voice.stop();world.release_focus();ui.work_subtitle.hide();work_voice_step=-1
		community_work.advance(delta,position,interacting,community_work.choice != "listen" or not voice.is_playing())
		world.work_pose(community_work)
		for event in community_work.drain_events():
			work_events.append(event);campaign.state["work_task"] = community_work.checkpoint()
			world.show_work(community_work);sound.cue("cloth" if event["type"]=="stone_taken" else "stone_drop" if event["type"]=="stone_returned" else "bell",-12)
			if community_work.choice=="listen":world.release_focus();ui.work_subtitle.hide()
			if community_work.status == "active":_save()
		if community_work.status == "complete":
			if campaign.finish_community_work(community_work):
				story_director.finish_work();_save();_render(false)
		else:ui.update_work(community_work,position)
	if encounter == null:return
	if campaign.state["phase"] == "combat" and encounter.status == "active":
		var axis := Input.get_vector("move_left","move_right","move_forward","move_back")
		var rotated := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,world.yaw)
		encounter.advance(delta,{"move":Vector2(rotated.x,rotated.z),"attack":Input.is_action_just_pressed("combat_attack"),"guard":Input.is_action_pressed("combat_guard"),"evade":Input.is_action_just_pressed("combat_evade"),"charge":Input.is_action_pressed("combat_charge"),"interact":Input.is_action_pressed("interact")})
		for event in encounter.drain_events():
			encounter_events.append(event)
			world.combat_stage.respond(event)
			if event["type"] in ["hit","block","parry","hurt","barrier_hit","wood_hit","support_hit"]:
				sound.cue("blade_parry" if event["type"] in ["block","parry"] else "wood_hit" if event["type"] in ["barrier_hit","wood_hit"] else "body_hit",-5 if event["type"]=="parry" else -10)
			elif event["type"] in ["swing","evade","rescued"]:sound.cue("blade_swing" if event["type"]=="swing" else "cloth",-9)
			if event["type"]=="wounded":voice.say("汤和","先撤人！挡板后有人，接他下去。")
			elif event["type"]=="support_brace" and not voice.is_playing():
				var speaker:String={"east":"阿成","south":"王福","north":"传令兵"}[encounter.gate]
				voice.say(speaker,"将军，侧面交给我们！" if encounter.gate=="east" else "将军，挡板补上了！" if encounter.gate=="south" else "援军到了！挡板补上了！")
		if encounter.status == "victory":
			if campaign.finish_watch(encounter):
				_save();_render(false);voice.say("汤和","海上的船退了。让他们回家吧。")
		elif encounter.status == "failed":
			_save();ui.show_combat_failure(encounter.failure_reason)
		else:ui.update_combat(encounter,world.combat_stage.last_caption)
	if world.combat_stage != null:world.combat_stage.sync(delta)

func _community_speech(step: int) -> Dictionary:
	var point: String = ["grandma","inscribed_stone","chen_da"][mini(step,2)]
	var lines := campaign.narrative.reading(campaign.find_interaction(point),campaign.state)
	var line: Dictionary = lines[2 if step==0 else 1] if step<2 else campaign.current_act()["dialogue"][2]
	return {"speaker":line["speaker"],"text":line["text"],"point":"grandma" if step==0 else "chen_da"}
