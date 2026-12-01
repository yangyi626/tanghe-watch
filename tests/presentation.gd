extends SceneTree
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(name:String,value:bool)->void:
	if value:passed+=1
	else:failed+=1;printerr("FAIL: ",name)
func run()->void:
	var service=root.get_node("CampaignState")
	var original:String=service.save_path
	var path:="user://presentation_check_%d/save.json" % Time.get_ticks_usec()
	service.save_path=path;service.campaign.reset()
	var game=load("res://scenes/main.tscn").instantiate();root.add_child(game);await process_frame
	check("presentation controller loads",game.get("story_director")!=null)
	if game.get("story_director")==null:quit(1);return
	game._start_fresh();game._close_note()
	game.campaign.state["phase"]="decision";game._render();game._choose("wait")
	check("choice begins one hand performance",game.story_director.busy and game.campaign.state["choices"]["palace"]=="wait")
	game._open_menu()
	var clock:float=game.story_director.clock
	for i in range(8):await process_frame
	check("menu pauses scene clock",game.story_director.clock==clock)
	game._resume_game();game.ui.reveal();game._primary()
	check("skip completes presentation without advancing story",not game.story_director.busy and game.campaign.state["phase"]=="result")
	var choices:Dictionary=game.campaign.state["choices"].duplicate(true)
	game._choose("volunteer")
	check("choice cannot be settled twice",game.campaign.state["choices"]==choices)
	game.campaign.reset();game.campaign.state["phase"]="dialogue";game.campaign.state["line"]=4
	game.world.build(game.campaign.current_act(),game.campaign);game._render()
	for frame in range(4):await process_frame
	var viewport_rect:=Rect2(Vector2.ZERO,game.get_viewport().get_visible_rect().size)
	check("dialogue settles inside the viewport",viewport_rect.encloses(game.ui.dialogue.get_global_rect()))
	check("probe remains visible after wrapped text settles",viewport_rect.encloses(game.ui.controls[0].get_global_rect()))
	check("emperor has real head/arm morphs",game.world.people["emperor"].performance_ready and not game.world.people["emperor"].performance_meshes.is_empty())
	var question:String=game.campaign.current_line()["probe"]
	game._probe()
	check("question subtitle belongs to the speaking player",game.ui.speaker.text=="汤和" and game.ui.speech.text==question)
	game._open_menu();game._resume_game()
	check("resume preserves the performed question caption",game.ui.speech.text==question)
	game.story_director._process(0.05)
	check("probe enters deliberate silence",game.story_director.mode=="probe_silence" and game.sound.dramatic_silence)
	check("silence does not reveal the answer early",game.ui.speech.text.is_empty())
	check("silence stops the talking posture",not game.world.actor.speaking and not game.world.people["emperor"].speaking)
	game.story_director._process(1.99)
	check("answer waits through two seconds",game.story_director.mode=="probe_silence")
	game.story_director._process(0.02)
	check("answer follows the visible pause",game.story_director.mode=="probe_answer" and not game.sound.dramatic_silence)
	check("answer subtitle follows the pause",game.ui.speech.text==game.story_director.reply_text)
	game.story_director.skip()
	check("skip keeps revealed question once",game.campaign.state["asked"].size()==1 and not game.sound.dramatic_silence)
	check("voiced actor line has a prepared clip",game.voice.missing.is_empty())
	game.campaign.state["act_index"]=2
	for step in range(3):
		var speech:Dictionary=game._community_speech(step)
		var id:String=(speech["speaker"]+"\n"+speech["text"]).sha256_text().substr(0,24)
		check("listening has shipped words for step %d" % step,game.voice.clips.has(id))
	game.sound.shutdown();game.queue_free();await process_frame
	for suffix in ["",".bak",".tmp"]:DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(path.get_base_dir());service.save_path=original
	print("TangHe presentation: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
