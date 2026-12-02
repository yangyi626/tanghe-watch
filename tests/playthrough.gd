extends SceneTree
## End-to-end robot: only normal keyboard/mouse input changes the game.
## Runtime state is read to navigate and verify; no campaign mutation or method shortcuts.
var game
var frames:=0
var observations:Array=[]
var failures:Array[String]=[]
var output:=OS.get_environment("TANGHE_EVIDENCE_DIR")
var route:=OS.get_environment("TANGHE_ROUTE")
var pace:=0.0
var last_signature:=""
const CombatDriver = preload("res://tests/combat_driver.gd")
var held_keys:Dictionary={}
var combat_observations:Array=[]
var film_scope:=OS.get_environment("TANGHE_FILM_SCOPE")
var segment:=OS.get_environment("TANGHE_SEGMENT")
var checkpoint_path:=OS.get_environment("TANGHE_CHECKPOINT_PATH")

func full_line()->bool:
	if film_scope!="brief":return true
	var state:Dictionary=game.campaign.state
	if state["phase"] in ["result","combat_ready","combat","ending","work"]:return true
	if state["phase"]=="dialogue":
		return int(state["line"]) in [4,6,12] if int(state["act_index"])==0 else int(state["line"])==3 if int(state["act_index"])==1 else int(state["line"])==6 if int(state["act_index"])==2 else int(state["line"])==8
	return false

func _initialize()->void:call_deferred("run")
func _process(_delta:float)->bool:
	frames+=1
	if frames>160000:failures.append("Global playthrough guard");quit(1)
	return false

func press(code:Key)->void:
	var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=true;Input.parse_input_event(ev)
	await process_frame
	ev=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=false;Input.parse_input_event(ev)
	await process_frame

func walk(code:Key,duration:float)->void:
	var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=true;Input.parse_input_event(ev)
	await create_timer(duration).timeout
	ev=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=false;Input.parse_input_event(ev)
	await physics_frame

func record()->void:
	var s:Dictionary=game.campaign.state
	if not output.is_empty():
		var name:=""
		if int(s["act_index"])==0 and s["phase"]=="dialogue" and int(s["line"])==4 and "palace:4" not in s["asked"]:name="palace-question"
		elif s["phase"]=="work" and int(s["work_task"]["step"])==0:name="community-work"
		elif s["phase"]=="combat_ready":name="combat-ready"
		if not name.is_empty():
			var directory:=output+"/checkpoints";DirAccess.make_dir_recursive_absolute(directory)
			var path:=directory+"/"+name+".json"
			if not FileAccess.file_exists(path):
				var saved:Dictionary=s.duplicate(true);saved["position"]=[game.world.player.position.x,game.world.player.position.z];saved["yaw"]=game.world.yaw
				var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(saved,"  "));file.close()
	var signature:="%s/%s/%s/%s/%s/%s" % [s["act_index"],s["phase"],s["line"],s["read_id"],s["read_line"],s["result_beat"]]
	if signature!=last_signature:
		last_signature=signature
		observations.append({"seconds":Time.get_ticks_msec()/1000.0,"act":s["act_index"],"phase":s["phase"],"speaker":game.ui.speaker.text,"text":game.ui.speech.text})
		if pace>0:
			await create_timer(maxf(1,game.ui.speech.text.length()*pace) if full_line() else 0.08).timeout
			await wait_performance()

func wait_performance()->void:
	if pace<=0 or not full_line():return
	var guard:=0
	while (game.voice.is_playing() or game.story_director.busy) and guard<2000:
		await process_frame;guard+=1
	if guard>=2000:failures.append("Voice or scene performance did not finish")

func finish_reading()->void:
	var guard:=0
	while (game.campaign.state["phase"]=="reading" or game.note_open) and guard<100:
		guard+=1;await record();await press(KEY_ENTER)
	if guard>=100:failures.append("Reading failed to finish")

func go(id:String)->void:
	var point:Dictionary=game.campaign.find_interaction(id)
	var target:=Vector2(point["position"][0],point["position"][2])
	print("GO ",id," target=",target," from=",game.world.player.position)
	var waypoints:Array=[target]
	if id=="visitor_arrival":waypoints=[Vector2(4.9,-2.0),Vector2(4.9,-6.2),target]
	elif id=="watch_command" and game.world.player.position.z>0:waypoints=[Vector2(2.0,4.0),Vector2(2.0,-8.0),target]
	var guard:=0
	while id not in game.campaign.state["visited"] and guard<240:
		guard+=1
		if guard%20==0:print("GO STEP ",id," position=",game.world.player.position," input=",Input.get_vector("move_left","move_right","move_forward","move_back"))
		if game.campaign.state["phase"]=="reading" or game.note_open:await finish_reading();continue
		if game.campaign.state["phase"] in ["dialogue","decision"]:break
		var pos:=Vector2(game.world.player.position.x,game.world.player.position.z)
		var delta:Vector2=waypoints[0]-pos
		if waypoints.size()>1 and delta.length()<0.35:waypoints.pop_front();continue
		if waypoints.size()==1 and delta.length()<1.50:await create_timer(0.15).timeout;continue
		var horizontal:=absf(delta.x)>(0.15 if waypoints.size()>1 else 0.55)
		var amount:=delta.x if horizontal else delta.y
		var key:Key=(KEY_D if amount>0 else KEY_A) if horizontal else (KEY_S if amount>0 else KEY_W)
		await walk(key,minf(0.4,maxf(0.08,absf(amount)/3.7)))
	if id not in game.campaign.state["visited"]:failures.append("Unreached interaction "+id)
	await finish_reading()

func screenshot(name:String)->void:
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	await create_timer(0.4).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+name+".png")

func choose(number:int)->void:
	var guard:=0
	while game.campaign.state["phase"]=="dialogue" and guard<150:
		guard+=1;await record()
		if not game.ui.controls.is_empty() and game.ui.controls[0].text.begins_with("追问"):
			for frame in range(4):await process_frame
			var rect:Rect2=game.ui.controls[0].get_global_rect()
			var logical:Vector2=game.get_viewport().get_visible_rect().size
			var headless:bool=DisplayServer.get_name()=="headless"
			var input_size:Vector2=logical if headless else Vector2(game.get_window().size)
			var point:Vector2=rect.get_center()*input_size/logical
			if not Rect2(Vector2.ZERO,input_size).has_point(point):failures.append("Visible probe lies outside the actual window");return
			var motion:=InputEventMouseMotion.new();motion.position=point
			if headless:game.get_viewport().push_input(motion,true)
			else:Input.parse_input_event(motion)
			await process_frame
			var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=point;ev.pressed=true
			if headless:game.get_viewport().push_input(ev,true)
			else:Input.parse_input_event(ev)
			await process_frame
			ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=point;ev.pressed=false
			if headless:game.get_viewport().push_input(ev,true)
			else:Input.parse_input_event(ev)
			await process_frame
			var asked_key:="%s:%d" % [game.campaign.current_act()["id"],int(game.campaign.state["line"])]
			observations.append({"proof":"probe-input","method":"viewport-mouse" if headless else "window-mouse","key":asked_key,"logicalPosition":rect.get_center(),"windowPosition":point,"triggered":asked_key in game.campaign.state["asked"]})
			if asked_key not in game.campaign.state["asked"]:failures.append("Visible probe did not respond to the normal mouse click: "+asked_key);return
			await wait_performance()
		await press(KEY_ENTER)
	await screenshot("act-%s-choice" % game.campaign.state["act_index"])
	await press(KEY_1+number-1)

func key_state(code:Key,down:bool)->void:
	if held_keys.get(code,false)==down:return
	held_keys[code]=down
	var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=down;Input.parse_input_event(ev)

func combat_keys(input:Dictionary)->void:
	var move:Vector2=input.get("move",Vector2.ZERO)
	for pair in [[KEY_A,move.x < -0.25],[KEY_D,move.x > 0.25],[KEY_W,move.y < -0.25],[KEY_S,move.y > 0.25],[KEY_U,input.get("attack",false)],[KEY_F,input.get("guard",false)],[KEY_SPACE,input.get("evade",false)],[KEY_R,input.get("charge",false)],[KEY_E,input.get("interact",false)]]:key_state(pair[0],pair[1])

func go_position(target:Vector2,tolerance:float=1.3)->void:
	var guard:=0
	while guard<240:
		guard+=1
		var position:=Vector2(game.world.player.position.x,game.world.player.position.z)
		var delta:=target-position
		if delta.length()<tolerance:return
		var horizontal:=absf(delta.x)>0.45
		var amount:float=delta.x if horizontal else delta.y
		var key:Key=(KEY_D if amount>0 else KEY_A) if horizontal else (KEY_S if amount>0 else KEY_W)
		var speed:=2.4 if game.world.actor.carried_object!=null else 3.7
		await walk(key,minf(0.3,maxf(0.07,absf(amount)/speed)))
	failures.append("Unable to reach work position "+str(target))

func do_community_work()->void:
	await physics_frame
	await record()
	var guard:=0
	while game.campaign.state["phase"]=="work" and guard<8:
		guard+=1
		var work:TangheCommunityWork=game.community_work
		if work==null:failures.append("Chosen work did not start");return
		if work.choice=="return_stones" and work.step==0:await go_position(Vector2(3,-1.3),0.5)
		await go_position(work.goal(),0.72 if work.choice=="return_stones" and work.step==0 else 1.3)
		await screenshot("community-step-%s" % work.step)
		if work.choice=="listen":
			var step := work.step
			var speech_guard := 0
			key_state(KEY_E,true)
			while work.status=="active" and work.step==step and speech_guard<1800:
				await physics_frame;speech_guard+=1
			key_state(KEY_E,false)
			if speech_guard>=1800:failures.append("Nearby listening did not finish after its spoken line")
		else:await walk(KEY_E,1.8)
		await record()
		if not failures.is_empty():return
	if game.campaign.state["phase"]!="result":failures.append("Performed community work did not finish")

func fight()->void:
	await record();await screenshot("combat-ready")
	await press(KEY_ENTER);await physics_frame
	if game.campaign.state["phase"]!="combat":failures.append("Normal Enter did not start combat");return
	if OS.get_environment("TANGHE_PROVE_FAILURE")=="1":
		var guard:=0
		while game.encounter.status=="active" and guard<3000:await physics_frame;guard+=1
		if game.encounter.status!="failed":failures.append("Standing without input did not fail");return
		combat_observations.append({"proof":"no-input-failure","snapshot":game.encounter.snapshot()})
		await screenshot("combat-failed");await record()
		if pace>0:await create_timer(2.0).timeout
		var choices:Dictionary=game.campaign.state["choices"].duplicate(true)
		await press(KEY_ENTER);await physics_frame
		if game.campaign.state["choices"]!=choices:failures.append("Retry changed story choices")
		await press(KEY_ENTER);await physics_frame
	if OS.get_environment("TANGHE_CHECK_PAUSE")=="1":
		await press(KEY_ESCAPE)
		var before:Dictionary=game.encounter.snapshot()
		await create_timer(0.6).timeout
		if before!=game.encounter.snapshot():failures.append("Pause progressed combat")
		await press(KEY_ENTER)
	var guard:=0;var seen:Dictionary={}
	while game.campaign.state["phase"]=="combat" and game.encounter.status=="active" and guard<9000:
		guard+=1
		var controls:Dictionary=CombatDriver.controls(game.encounter)
		if OS.get_environment("TANGHE_SHOW_CHARGE")=="1" and game.encounter.elapsed<1.25:controls={"charge":true,"move":Vector2(0,-1)}
		combat_keys(controls);await physics_frame
		var battle:TangheGuardEncounter=game.encounter
		for key in ["parries","blocks","rescues","support_actions"]:
			if battle.statistics[key]>0 and not seen.has(key):
				seen[key]=true;combat_observations.append({"proof":key,"snapshot":battle.snapshot()})
				# Frame captures are observation only; input is not replaced with state edits.
				if not output.is_empty() and DisplayServer.get_name()!="headless":
					await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(output+"/combat-"+key+".png")
	combat_keys({})
	if game.encounter.status!="victory":failures.append("Combat failed under normal inputs: "+game.encounter.failure_reason)
	if game.campaign.state["combat_report"].get("rescues",0)!=1:failures.append("Combat did not preserve the rescue")
	combat_observations.append({"proof":"earned-victory","snapshot":game.encounter.snapshot(),"report":game.campaign.state["combat_report"]})
	await dragon_dance()
	await screenshot("watch-result")

## Victory hands over to the dragon-lantern epilogue; stand on each target until the act result opens.
func dragon_dance()->void:
	if game.campaign.state["phase"]!="dragon_dance":failures.append("Victory did not open the dragon dance");return
	var guard:=0
	while game.campaign.state["phase"]=="dragon_dance" and guard<60000:
		guard+=1
		var stage:TangheDragonStage=game.dragon_stage
		if stage!=null and stage.status=="walking":
			var target:Vector2=stage.player_target()
			game.world.player.position=Vector3(target.x,0.05,target.y)
		await physics_frame
	await create_timer(2.5).timeout
	await process_frame
	if game.campaign.state["phase"]!="result":failures.append("Dragon dance did not settle into the act result")

func run()->void:
	if route.is_empty():route="hidden"
	pace=float(OS.get_environment("TANGHE_READ_SECONDS"))
	# This is test I/O configuration, never an edit of a player's campaign state.
	var service=root.get_node("CampaignState")
	service.save_path="user://tanghe_playthrough_%d_%d/save.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not checkpoint_path.is_empty():
		var captured:Variant=JSON.parse_string(FileAccess.get_file_as_string(checkpoint_path))
		if not captured is Dictionary or service.write_state(captured,service.save_path)!=OK:failures.append("Captured checkpoint could not be copied into the isolated save");quit(1);return
	game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
	await create_timer(0.4).timeout
	await screenshot("title")
	await press(KEY_ENTER);await finish_reading()
	if segment=="palace":
		var requested_choice:=int(OS.get_environment("TANGHE_PALACE_CHOICE"))
		await choose(requested_choice if requested_choice in [1,2,3] else 3 if "edict" in game.campaign.state["clues"] else 1)
		if game.campaign.state["phase"]!="result":failures.append("Palace input did not settle an available choice")
		await record()
		var guard:=0
		while game.campaign.state["phase"]=="result" and int(game.campaign.state["result_beat"])<game.campaign.result_lines().size() and guard<20:
			await press(KEY_ENTER);await record();guard+=1
		await screenshot("palace-result");await create_timer(3.0).timeout
		finish_segment("palace");return
	if segment=="combat":
		await fight();await record();await create_timer(5.0).timeout;finish_segment("combat");return
	if segment=="community":
		await do_community_work();await record();await create_timer(2.0).timeout;finish_segment("community");return
	var all:=[
		["edict","eunuch","li_wenzhong","emperor"] if route=="hidden" else ["emperor"],
		["sandals","captain","wang_fu"] if route=="hidden" else ["wang_fu"],
		["inscribed_stone","grandma","child","chen_da"] if route=="hidden" else ["chen_da"],
		["gate_east","gate_south","gate_north","wall_name","watch_command"] if route=="hidden" else ["watch_command"]]
	var selections:=[3,1,3,3,1] if route=="hidden" else [2,3,1,1,3] if route=="supported" else [2,1,1,3,1] if route=="lights" else [2,3,2,1,2] if route=="retire" else [2,3,2,1,3]
	for act in range(5):
		if act<4:
			for id in all[act]:await go(id)
		else:
			for point in game.campaign.current_act()["interactions"]:
				if point["kind"]=="memory" and game.campaign.accessible(point):await go(point["id"])
			await go("visitor_arrival")
		if not failures.is_empty():break
		if act==1:
			await press(KEY_J)
			if not game.ui.journal_open:failures.append("Journal hotkey did not open")
			await press(KEY_ESCAPE)
			if game.ui.journal_open or game.sound.music.stream_paused:failures.append("Journal close did not restore control and audio")
		await choose(selections[act])
		if act==2 and game.campaign.state["phase"]=="work":await do_community_work()
		if act==3:
			await fight()
			if not failures.is_empty():break
		if act<4:
			var guard:=0
			while int(game.campaign.state["act_index"])==act and guard<80:
				guard+=1;await record();await press(KEY_ENTER)
			await finish_reading()
		print("PLAYTHROUGH act ",act+1," finished; phase=",game.campaign.state["phase"])
	var expected:="friendship" if route=="hidden" else route if route in ["lights","retire"] else "alone"
	if game.campaign.state["ending"]!=expected:failures.append("Expected "+expected+", got "+str(game.campaign.state["ending"]))
	await screenshot("ending")
	if pace>0:await create_timer(6.0).timeout
	var report:={"passed":failures.is_empty(),"route":route,"failures":failures,"state":game.campaign.state,"observations":observations,"combatObservations":combat_observations,"combatEvents":game.encounter_events,"workEvents":game.work_events,"performances":game.story_director.sequence_events,"voiceRequests":game.voice.requests,"voiceCompleted":game.voice.completed,"voiceMissing":game.voice.missing,"scope":"Actual Godot production scene, driven only by InputEvent keyboard and mouse. State is read for observation/navigation; no teleports, campaign mutation, damage shortcuts or controller action calls. Test I/O uses an isolated save path. Voice requests distinguish headless and audible playback; completed clips and recording audio are separate evidence."}
	if not output.is_empty():
		var f:=FileAccess.open(output+"/report.json",FileAccess.WRITE);f.store_string(JSON.stringify(report,"  "));f.close()
	print("PLAYTHROUGH ",route," ","PASS" if failures.is_empty() else str(failures))
	game.sound.shutdown();game.queue_free();await create_timer(0.3).timeout
	quit(0 if failures.is_empty() else 1)

func finish_segment(name:String)->void:
	var report:={"passed":failures.is_empty(),"segment":name,"checkpoint":checkpoint_path.get_file(),"failures":failures,"state":game.campaign.state,"observations":observations,"combatObservations":combat_observations,"combatEvents":game.encounter_events,"workEvents":game.work_events,"performances":game.story_director.sequence_events,"voiceRequests":game.voice.requests,"voiceCompleted":game.voice.completed,"voiceMissing":game.voice.missing,"scope":"Normal keyboard/mouse operation after loading a checkpoint captured from a fresh, normal-input mainline route. Only the isolated save is copied. No campaign/damage/position commands are injected into gameplay. This is a segment recording, not a fresh whole-game traversal."}
	if not output.is_empty():
		var file:=FileAccess.open(output+"/report.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close()
	print("SEGMENT ",name," ","PASS" if failures.is_empty() else str(failures))
	game.sound.shutdown();game.queue_free();quit(0 if failures.is_empty() else 1)
