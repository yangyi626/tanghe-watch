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
	var signature:="%s/%s/%s/%s/%s/%s" % [s["act_index"],s["phase"],s["line"],s["read_id"],s["read_line"],s["result_beat"]]
	if signature!=last_signature:
		last_signature=signature
		observations.append({"seconds":Time.get_ticks_msec()/1000.0,"act":s["act_index"],"phase":s["phase"],"speaker":game.ui.speaker.text,"text":game.ui.speech.text})
		if pace>0:await create_timer(maxf(1,game.ui.speech.text.length()*pace)).timeout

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
			var rect:Rect2=game.ui.controls[0].get_global_rect()
			var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=rect.get_center();ev.pressed=true;Input.parse_input_event(ev);await process_frame
			ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=rect.get_center();ev.pressed=false;Input.parse_input_event(ev);await process_frame
		await press(KEY_ENTER)
	await screenshot("act-%s-choice" % game.campaign.state["act_index"])
	await press(KEY_1+number-1)

func run()->void:
	if route.is_empty():route="hidden"
	pace=float(OS.get_environment("TANGHE_READ_SECONDS"))
	# This is test I/O configuration, never an edit of a player's campaign state.
	root.get_node("CampaignState").save_path="user://tanghe_playthrough_%d/save.json" % Time.get_ticks_usec()
	game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
	await create_timer(0.4).timeout
	await screenshot("title")
	await press(KEY_ENTER);await finish_reading()
	var all:=[
		["edict","eunuch","li_wenzhong","emperor"] if route=="hidden" else ["emperor"],
		["sandals","captain","wang_fu"] if route=="hidden" else ["wang_fu"],
		["inscribed_stone","grandma","child","chen_da"] if route=="hidden" else ["chen_da"],
		["gate_east","gate_south","gate_north","wall_name","watch_command"] if route=="hidden" else ["watch_command"]]
	var selections:=[3,1,3,3,1] if route=="hidden" else [2,3,2,1,3]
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
		if act==3:
			await walk(KEY_SPACE,2.0)
			var progress:float=game.hold_progress
			await create_timer(0.4).timeout
			if game.hold_progress>=progress:failures.append("Hold release failed to regress")
			await walk(KEY_SPACE,11.0)
			await screenshot("watch-result")
		if act<4:
			var guard:=0
			while int(game.campaign.state["act_index"])==act and guard<80:
				guard+=1;await record();await press(KEY_ENTER)
			await finish_reading()
		print("PLAYTHROUGH act ",act+1," finished; phase=",game.campaign.state["phase"])
	var expected:="friendship" if route=="hidden" else "alone"
	if game.campaign.state["ending"]!=expected:failures.append("Expected "+expected+", got "+str(game.campaign.state["ending"]))
	await screenshot("ending")
	var report:={"passed":failures.is_empty(),"route":route,"failures":failures,"state":game.campaign.state,"observations":observations,"scope":"Actual Godot production scene, driven only by InputEvent keyboard and mouse. State is read for observation/navigation; no teleports, campaign mutation, or controller action calls."}
	if not output.is_empty():
		var f:=FileAccess.open(output+"/report.json",FileAccess.WRITE);f.store_string(JSON.stringify(report,"  "));f.close()
	print("PLAYTHROUGH ",route," ","PASS" if failures.is_empty() else str(failures))
	game.sound.shutdown();game.queue_free();await create_timer(0.3).timeout
	quit(0 if failures.is_empty() else 1)
