class_name TangheStoryDirector
extends Node
signal silence_changed(enabled: bool)
signal caption_changed(speaker: String, text: String)
## Dialogue, deliberate silence and hand contact share one cancellable scene clock.
var world: TangheWorld
var voice: TangheVoice
var campaign: TangheCampaign
var busy := false
var paused := false
var mode := "idle"
var clock := 0.0
var choice_id := ""
var reply_speaker := ""
var reply_text := ""
var reply_point := ""
var offer: Node3D
var offer_start := Vector3.ZERO
var hero_start := Vector3.ZERO
var npc_start := Vector3.ZERO
var npc: TangheCharacter
var detached := false
var sequence_events: Array[Dictionary] = []
var caption_speaker := ""
var caption_text := ""

func configure(owner_world: TangheWorld, speaker_voice: TangheVoice, story: TangheCampaign) -> void:
	world = owner_world;voice = speaker_voice;campaign = story

func point_for(speaker: String) -> String:
	var ids := {"朱元璋":"emperor","王福":"wang_fu","陈大":"chen_da","老婆婆":"grandma","孩子":"child","宦官小李":"eunuch","李文忠":"li_wenzhong","老将李文忠":"li_wenzhong","亲兵队长":"captain","传令兵":"command_runner","使者":"visitor_arrival"}
	if world.stage == "temple":return "visitor_arrival"
	if speaker == "汤和":
		for point in campaign.current_act()["interactions"]:
			if point["kind"] == "story":return point["id"]
	return ids.get(speaker,"")

func line() -> void:
	if busy:return
	var phase: String = campaign.state["phase"]
	var current: Dictionary = {}
	if phase == "dialogue":
		current = campaign.current_act()["dialogue"][int(campaign.state["line"])]
		var key:="%s:%d" % [campaign.current_act()["id"],int(campaign.state["line"])]
		if key in campaign.state["asked"] and current.has("reply"):
			current=current.duplicate(true);current["text"]=current["reply"]
	elif phase == "reading":current = campaign.current_line()
	elif phase == "result":
		var beats := campaign.result_lines()
		if int(campaign.state["result_beat"]) < beats.size():current = beats[int(campaign.state["result_beat"])]
	if current.is_empty():voice.stop();return
	var speaker: String = current["speaker"]
	var point := point_for(speaker)
	if not point.is_empty() and world.people.has(point):
		var key:="%s:%d" % [campaign.current_act()["id"],int(campaign.state["line"])]
		world.frame_speaker(speaker,point,int(campaign.state["line"]) if phase == "dialogue" and key not in campaign.state["asked"] else -1)
		world.people[point].prepare_performance()
	voice.say(speaker,current["text"])

func probe(question: String, answer: String, speaker: String) -> void:
	cancel()
	busy = true;mode = "probe_question";clock = 0
	reply_text = answer;reply_speaker = speaker;reply_point = point_for(speaker)
	_caption("汤和",question)
	voice.say("汤和",question)
	world.frame_speaker("汤和",reply_point)
	sequence_events.append({"type":"probe_question","act":campaign.state["act_index"],"line":campaign.state["line"],"frame":Engine.get_process_frames()})

func _caption(speaker: String, text: String) -> void:
	caption_speaker=speaker;caption_text=text;caption_changed.emit(speaker,text)

func performed_caption() -> Dictionary:
	return {"speaker":caption_speaker,"text":caption_text} if busy and mode.begins_with("probe_") else {}

func choice(id: String) -> void:
	cancel()
	choice_id = id;busy = true;mode = "choice";clock = 0;detached = false
	hero_start = world.player.position
	npc = world.people.get("emperor" if world.stage == "palace" else "wang_fu" if world.stage == "road" else "chen_da")
	if npc != null:npc_start = npc.position;npc.prepare_performance()
	if world.stage == "palace":
		world.actor.show_waist_blade(false)
		world.actor.combat_enabled = true;world.actor.combat_pose = "offer"
		offer = Node3D.new();world.actor.add_child(offer);world.actor.carried_object = offer
		world.make_offering(offer,id == "show_edict")
		world.target_camera = Vector3(2.0,1.72,-6.6);world.target_look = Vector3(0,1.20,-9.1);world.camera.fov = 47
	elif world.stage == "road":
		world.target_camera = Vector3(3.0,1.85,-3.8);world.target_look = Vector3(0,1.12,-7.2)
		if id in ["bring_along","give_money"]:
			world.actor.combat_enabled = true;world.actor.combat_pose = "offer"
			if npc != null:npc.offer_weight = 0.65
			if id == "give_money":
				offer = Node3D.new();world.actor.add_child(offer);world.actor.carried_object = offer
				var geometry := TangheGeometry.new(offer);geometry.sphere(Vector3.ZERO,Vector3(0.16,0.2,0.15),"ab9564")
	elif world.stage == "village":
		world.target_camera = Vector3(4.5,2.1,-1.8);world.target_look = Vector3(0.8,1.1,-6.5)
		for person in world.people.values():person.gaze_down = 0.65
	var beats := campaign.result_lines()
	if not beats.is_empty():voice.say(beats[0]["speaker"],beats[0]["text"])
	sequence_events.append({"type":"choice_started","act":campaign.state["act_index"],"choice":id})

func _process(delta: float) -> void:
	if paused or not busy:return
	clock += delta
	match mode:
		"work_return":
			if clock>=0.8:
				world.actor.clear_combat_pose();busy=false;mode="idle";line()
		"probe_question":
			if not voice.is_playing():
				mode = "probe_silence";clock = 0
				_caption(reply_speaker,"")
				silence_changed.emit(true)
				world.frame_speaker(reply_speaker,reply_point)
				world.actor.speaking=false
				if world.people.has(reply_point):world.people[reply_point].speaking=false
				if world.people.has(reply_point):world.people[reply_point].gaze_down = 1.0 if world.stage=="palace" and int(campaign.state["line"])==4 else 0.3
				sequence_events.append({"type":"silence_started","act":campaign.state["act_index"],"line":campaign.state["line"],"frame":Engine.get_process_frames()})
		"probe_silence":
			if clock >= (2.0 if world.stage == "palace" and int(campaign.state["line"])==4 else 0.9):
				mode = "probe_answer";clock = 0
				silence_changed.emit(false)
				if world.people.has(reply_point):world.people[reply_point].gaze_down = 0
				_caption(reply_speaker,reply_text)
				voice.say(reply_speaker,reply_text)
				sequence_events.append({"type":"silence_ended","act":campaign.state["act_index"],"line":campaign.state["line"],"frame":Engine.get_process_frames()})
		"probe_answer":
			if not voice.is_playing():busy = false;mode = "idle"
		"choice":
			if world.stage == "palace":
				world.player.position = hero_start.lerp(hero_start+Vector3(0,0,-0.28),clampf(clock/1.2,0,1))
				world.actor.staged_moving = clock < 1.2
				world.actor.combat_pose = "offer";world.actor.pose_progress=clampf((clock-0.4)/1.6,0,1)
				if clock >= 2.15 and offer != null and not detached:
					offer_start = offer.global_position
					offer.reparent(world.dynamic,true);world.actor.carried_object = null;detached = true
					sequence_events.append({"type":"object_left_hands","act":0,"choice":choice_id})
				if detached and offer != null:
					offer.global_position = offer_start.lerp(Vector3(0,0.98,-9.2),clampf((clock-2.15)/0.65,0,1))
					offer.global_rotation = offer.global_rotation.lerp(Vector3.ZERO,minf(delta*5,1))
					if npc != null:npc.gaze_down = 0.8 if clock < 3.0 else 0
				if clock >= 3.2:world.actor.clear_combat_pose()
			elif world.stage == "road":
				if choice_id == "bring_along":
					world.player.position = hero_start.lerp(Vector3(-0.25,0.03,-7.1),clampf(clock/1.2,0,1))
					world.actor.staged_moving = clock < 1.2
					if npc != null:npc.bow_weight = sin(clampf(clock/3.0,0,1)*PI)*0.65;npc.gaze_down = 0.6
				elif choice_id == "give_money" and clock > 1.5 and offer != null:
					if not detached:
						offer.reparent(world.dynamic,true);world.actor.carried_object = null;detached = true;offer_start = offer.position
					if npc != null:offer.position = offer_start.lerp(npc.position+Vector3(0.3,1.1,0.3),clampf((clock-1.5)/0.8,0,1))
				elif choice_id == "ignore":
					world.player.position = hero_start.lerp(hero_start+Vector3(1.2,0,-1.0),clampf(clock/2.0,0,1))
					world.actor.moving = clock < 2.0
					world.actor.staged_moving = clock < 2.0
			if clock > 3.2 and not voice.is_playing():finish_choice()

func finish_choice() -> void:
	if offer != null and not detached:
		offer.reparent(world.dynamic,true);world.actor.carried_object = null;detached = true
		if world.stage == "palace":offer.global_position = Vector3(0,0.98,-9.2);offer.global_rotation = Vector3.ZERO
	world.actor.clear_combat_pose();world.actor.moving = false
	if npc != null:npc.offer_weight = 0;npc.bow_weight = 0;npc.gaze_down = 0
	sequence_events.append({"type":"choice_finished","act":campaign.state["act_index"],"choice":choice_id})
	busy = false;mode = "idle";offer = null

func skip() -> void:
	var had_probe := mode.begins_with("probe_")
	silence_changed.emit(false)
	if mode=="work_return":world.actor.clear_combat_pose()
	if mode == "choice":finish_choice()
	else:
		voice.stop();busy = false;mode = "idle"
		if world.people.has(reply_point):world.people[reply_point].gaze_down = 0
		if had_probe:_caption(reply_speaker,reply_text)

func cancel() -> void:
	if busy:skip()
	silence_changed.emit(false)
	voice.stop();clock = 0

func set_paused(value: bool) -> void:
	paused = value;voice.paused(value)
	for actor in [world.actor]+world.people.values():
		actor.set_process(not value)
		if actor.animation_player != null:actor.animation_player.active = not value

func finish_work() -> void:
	busy=true;mode="work_return";clock=0
	world.actor.work_target=0
	world.focused=true
	world.target_camera=world.player.position+Vector3(1.8,1.8,2.6)
	world.target_look=world.player.position+Vector3(0,0.9,0.5)
	sequence_events.append({"type":"work_placed","act":campaign.state["act_index"]})
