extends SceneTree
## Independent route, file and actual scene tests; never uses the player's user directory.
var passed:=0
var failed:=0
var tested_routes:=0
var scene_checks_finished:=false
const CombatDriver = preload("res://tests/combat_driver.gd")

func check(label:String,result:bool)->void:
	if result:passed+=1
	else:failed+=1;printerr("FAIL: ",label)

func _initialize()->void:
	call_deferred("run")

func decision(c:TangheCampaign)->void:
	c.begin_dialogue()
	var guard:=0
	while c.state["phase"]=="dialogue" and guard<100:c.next_line();guard+=1

func route(first:String,second:String,third:String,gate:String,clues:bool=true,settle:bool=true)->TangheCampaign:
	var c:=TangheCampaign.new()
	if clues:c.collect("edict")
	decision(c);check("palace "+first,c.choose(first));c.advance()
	if clues:c.collect("sandals")
	decision(c);check("road "+second,c.choose(second));c.advance()
	if clues:c.collect("inscribed_stone")
	decision(c);check("village "+third,c.choose(third))
	if c.state["phase"]=="work":
		check("promise alone cannot advance",not c.advance())
		var work:=TangheCommunityWork.new();work.configure(third)
		for i in range(400):
			work.advance(1.0/60.0,work.goal(),true)
			if work.status=="complete":break
		check("physical work completes story commitment",c.finish_community_work(work))
	c.advance()
	if clues:c.collect("wall_name")
	decision(c);check("gate "+gate,c.choose(gate))
	if settle:
		var battle:=TangheGuardEncounter.new();battle.configure(gate,c.gate_supported(gate));battle.begin()
		check("route enters actual encounter",c.begin_watch())
		check("route wins through combat operations",CombatDriver.finish(battle))
		check("route settles earned victory",c.finish_watch(battle))
		check("victory hands over to the dragon dance",c.state["phase"]=="dragon_dance" and c.state["dragon_char"]==0)
		finish_dragon(c)
	return c

func finish_dragon(c:TangheCampaign)->void:
	# One confirmation per revealed character, as main.gd sends them after each overhead shot.
	var chars:int=mini(TangheCampaign.DRAGON_CHARS.size(),c.dragon_node_count())
	for index in range(chars):
		check("dragon character %d confirms"%index,c.advance_dragon(index))
	check("dragon dance ends in the act result",c.state["phase"]=="result" and c.state["result_beat"]==0)

func test_spec()->void:
	var cases:Array=[
		["wait","ignore","listen","east",["held","overrun","overrun"]],
		["volunteer","bring_along","listen","east",["held","supported","overrun"]],
		["show_edict","bring_along","listen","south",["supported","held","supported"]],
		["show_edict","bring_along","listen","north",["supported","supported","held"]],
		["wait","ignore","promise_later","south",["overrun","held","overrun"]],
		["wait","give_money","listen","east",["held","supported","overrun"]]]
	for row in cases:
		var c:=route(row[0],row[1],row[2],row[3])
		for i in range(3):check("SPEC concrete gate result",c.state["gate_outcomes"][["east","south","north"][i]]==row[4][i])
	var legacy:=TangheCampaign.new();legacy.state["flags"]["all_neighbors"]=true
	for gate in ["east","south","north"]:check("removed flag has no effect",not legacy.gate_supported(gate))
	var listen:=route("wait","ignore","listen","north")
	check("listen records narrative trust",listen.state["flags"].get("community_trust",false))
	check("listen cannot summon northern reinforcements",not listen.gate_supported("north"))

func test_routes()->void:
	var endings:Dictionary={}
	for first in ["volunteer","wait","show_edict"]:
		for second in ["bring_along","give_money","ignore"]:
			for third in ["return_stones","promise_later","listen"]:
				for gate in ["east","south","north"]:
					var c:=route(first,second,third,gate)
					tested_routes+=1
					check("one personally held gate",c.state["gate_outcomes"].values().count("held")==1)
					check("edict summons north independently",c.gate_supported("north")== (first=="show_edict"))
					check("Wang Fu support is independent",c.gate_supported("south")== (second!="ignore"))
					check("village support is independent",c.gate_supported("east")== (third!="promise_later"))
					check("no repeated watch settlement",not c.finish_watch())
					check("hidden requires tangible memories",c.hidden_ending_unlocked()==(first=="show_edict" and third!="promise_later"))
					check("wall clue produces arrow after watch","folded_arrow" in c.state["memories"])
					c.advance();decision(c)
					for answer in ["lights","retire","alone"]:
						var final:=TangheCampaign.new();check("JSON snapshot restore",final.restore(JSON.parse_string(JSON.stringify(c.state))))
						if answer=="alone" and not final.has_loss():check("unwarranted loss answer locked",not final.choose(answer));continue
						check("final answer accepted",final.choose(answer))
						var expected:String="friendship" if final.hidden_ending_unlocked() else answer
						check("ending matches history and answer",final.state["ending"]==expected)
						check("final answer retained",final.state["final_answer"]==answer)
						endings[final.state["ending"]]=true
	check("all four endings reached",endings.size()==4)
	var missing:=route("wait","ignore","promise_later","south",false)
	check("no phantom objects on ordinary route",missing.state["memories"].is_empty())
	var absent:=TangheCampaign.new();absent.state=missing.state.duplicate(true)
	check("absent Wang Fu is not named as south defender",absent.find_interaction("gate_south")["label"]=="南门 · 值守士兵")
	absent.state["memories"].append("folded_arrow");absent.advance()
	var arrow:=absent.narrative.reading(absent.find_interaction("relic_arrow"),absent.state)
	check("north loss memory describes withdrawal", "退进内街" in arrow[1]["text"])

func test_reading()->void:
	var c:=TangheCampaign.new()
	check("future object blocked",not c.collect("sandals"))
	check("locked gold cannot be chosen",not c.choose("show_edict"))
	check("actual reading opens",c.interact("edict"))
	check("reading state persists",c.state["phase"]=="reading")
	var restored:=TangheCampaign.new();check("reading JSON restore",restored.restore(JSON.parse_string(JSON.stringify(c.state))))
	check("reading content recovered",restored.current_line()["text"]==c.current_line()["text"])
	while c.state["phase"]=="reading":c.next_line()
	check("reading returns to exploration",c.state["phase"]=="explore")
	check("repeat pickup cannot duplicate memory",not c.collect("edict"))
	c.begin_dialogue()
	while not c.current_line().has("probe"):c.next_line()
	var reply:=c.ask();check("authored probe reveals reply",not reply.is_empty())
	check("probe cannot settle twice",c.ask().is_empty())
	check("revealed reply restored",restored.restore(JSON.parse_string(JSON.stringify(c.state))) and reply in restored.current_line()["text"])
	check("journal retains encounter",not c.journal().is_empty())
	var legacy:=TangheCampaign.new()
	var snapshot:=legacy.state.duplicate(true)
	snapshot["schema"]=1;snapshot["phase"]="dialogue";snapshot["line"]=0;snapshot["asked"]=["palace:0"]
	check("upstream save migrates",legacy.restore(snapshot))
	check("legacy revealed line retains its reply",legacy.current_line().has("probe") and legacy.current_line()["reply"] in legacy.current_line()["text"])

func test_persistence()->void:
	var service=root.get_node("CampaignState")
	var original_path:String=service.save_path
	var path:="user://test_%s/route.json" % Time.get_ticks_usec()
	var c:=route("wait","bring_along","listen","north")
	check("real file write",service.write_state(c.state,path)==OK)
	var next:=c.state.duplicate(true);next["play_seconds"]=42.0
	check("replace real save and keep backup",service.write_state(next,path)==OK and FileAccess.file_exists(path+".bak"))
	service.save_path=path
	check("read actual serialized file",service.load_game() and float(service.campaign.state["play_seconds"])==42)
	var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string("{broken");file.close()
	check("recover actual backup after truncated main",service.load_game() and service.recovered_backup)
	check("write after recovery",service.save_game()==OK)
	check("backup remains valid",TangheCampaign.new().restore(JSON.parse_string(FileAccess.get_file_as_string(path+".bak"))))
	var bad:=c.state.duplicate(true);bad["act_index"]=0.5
	check("fractional indices rejected",not c.restore(bad))
	bad=c.state.duplicate(true);bad["flags"]["east_support"]="yes"
	check("malformed flags rejected",not c.restore(bad))
	bad=c.state.duplicate(true);bad["choices"]["palace"]="fake"
	check("unknown saved choices rejected",not c.restore(bad))
	check("write failure reported",service.write_state(c.state,path.get_base_dir())!=OK)
	for suffix in ["",".bak",".tmp"]:DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(path.get_base_dir());service.save_path=original_path

## Walks the production dragon dance to completion: stand on each target, wait out the overhead shot, repeat.
func drive_dragon(scene)->void:
	var guard:=0
	while scene.campaign.state["phase"]=="dragon_dance" and guard<60000:
		guard+=1
		var stage:TangheDragonStage=scene.dragon_stage
		if stage!=null and stage.status=="walking":
			var target:Vector2=stage.player_target()
			scene.world.player.position=Vector3(target.x,0.05,target.y)
		await physics_frame
	await create_timer(2.5).timeout
	await process_frame

func test_scene()->void:
	var service=root.get_node("CampaignState");var old:String=service.save_path
	service.save_path="user://test_scene_%s/save.json" % Time.get_ticks_usec()
	service.campaign.reset()
	var scene=load("res://scenes/main.tscn").instantiate();root.add_child(scene)
	await process_frame
	check("production controller initialized",scene.get("world")!=null and scene.get("ui")!=null)
	if scene.get("world")==null or scene.get("ui")==null:
		scene.queue_free();service.save_path=old;return
	check("title pauses world",scene.ui.is_menu and not scene.world.input_enabled)
	scene._start_fresh();scene._close_note()
	var z:float=scene.world.player.position.z
	Input.action_press("move_forward")
	for i in range(8):await physics_frame
	Input.action_release("move_forward")
	check("real input moves actor",scene.world.player.position.z<z)
	scene.world.player.position=Vector3(-5,0.05,-3)
	for i in range(3):await physics_frame
	check("proximity opens actual reading",scene.campaign.state["phase"]=="reading" and "edict" in scene.campaign.state["clues"])
	scene._open_menu();check("pause actually freezes controls",scene.ui.is_menu and not scene.world.input_enabled)
	scene._resume_game();check("resume recovers reading",scene.ui.dialogue.visible and scene.campaign.state["phase"]=="reading")
	scene._close_note()
	check("NPC visit before reload",scene.campaign.interact("eunuch"))
	scene.campaign.next_line()
	var reading_snapshot:Dictionary=JSON.parse_string(JSON.stringify(scene.campaign.state))
	check("NPC page restores",scene.campaign.restore(reading_snapshot))
	scene.world.build(scene.campaign.current_act(),scene.campaign)
	check("reloaded NPC is not auto-triggered again",scene.world.triggered.has("eunuch") and int(scene.campaign.state["read_line"])==1)
	scene._close_note()
	var watch:=route("wait","bring_along","listen","south",true,false)
	scene.campaign.state=watch.state.duplicate(true)
	scene.world.build(scene.campaign.current_act(),scene.campaign);scene._render()
	var enter:=InputEventKey.new();enter.keycode=KEY_ENTER;enter.physical_keycode=KEY_ENTER;enter.pressed=true;Input.parse_input_event(enter)
	await process_frame
	enter=InputEventKey.new();enter.keycode=KEY_ENTER;enter.physical_keycode=KEY_ENTER;enter.pressed=false;Input.parse_input_event(enter)
	await physics_frame
	check("normal Enter begins mainline combat",scene.encounter!=null and scene.campaign.state["phase"]=="combat")
	for i in range(15):await physics_frame
	var clock:float=scene.encounter.elapsed
	var hp:float=scene.encounter.health
	scene._open_menu()
	for i in range(12):await physics_frame
	check("pause freezes combat time and damage",scene.encounter.elapsed==clock and scene.encounter.health==hp)
	scene._resume_game()
	var combat_frames:=0
	while scene.campaign.state["phase"]=="combat" and scene.encounter.status=="active" and combat_frames<9000:
		CombatDriver.apply_actions(CombatDriver.controls(scene.encounter));await physics_frame;combat_frames+=1
	CombatDriver.apply_actions({})
	check("real inputs win the production encounter",scene.campaign.state["phase"]=="dragon_dance" and scene.campaign.state["combat_report"].get("rescues",0)==1)
	await drive_dragon(scene)
	check("dragon dance settles into the act result",scene.campaign.state["phase"]=="result")
	check("result visible",scene.ui.dialogue.visible and "天亮" in scene.ui.speaker.text)
	check("watch camera frames the actual aftermath",scene.world.combat_stage!=null and scene.world.combat_stage.dawn_time>=0)
	var aftermath:Dictionary=scene.campaign.state.duplicate(true)
	var barrier_hp:float=scene.encounter.barrier_health
	check("finished encounter save restores",scene.campaign.restore(JSON.parse_string(JSON.stringify(aftermath))))
	scene.world.build(scene.campaign.current_act(),scene.campaign);scene.encounter=null;scene._render()
	check("reload restores actual damaged barrier and daylight",scene.world.combat_stage!=null and scene.encounter.recovered and scene.encounter.barrier_health==barrier_hp and scene.world.sun.light_energy>=1)
	var final:=route("show_edict","bring_along","listen","north")
	final.advance();decision(final);final.choose("lights")
	scene.campaign.state=final.state.duplicate(true);scene.world.build(scene.campaign.current_act(),scene.campaign);scene._render()
	await process_frame
	check("friendship tableau seats Tang He",scene.world.actor.seated)
	check("friendship visitor remains one figure",scene.world.people.has("visitor_arrival") and not scene.world.people.has("last_friend"))
	final.state["ending"]="retire"
	scene.campaign.state=final.state.duplicate(true);scene._render()
	check("retirement frames the actual chronicle",scene.world.target_look.z==-5)
	var test_path:String=service.save_path;scene.queue_free();await create_timer(0.2).timeout;await process_frame
	for suffix in ["",".bak",".tmp"]:DirAccess.remove_absolute(test_path+suffix)
	DirAccess.remove_absolute(test_path.get_base_dir());service.save_path=old
	scene_checks_finished=true

func test_dragon_stage()->void:
	for count in [1,2,3,4]:
		var stage:=TangheDragonStage.new();stage.configure(count,Vector2(0,-4))
		for i in range(900):stage.advance(1.0/60.0,Vector2.ZERO,Vector2(0,-4))
		check("dragon with %d sections stays one chain while the player stands still"%count,stage.status=="walking" and stage.sections.size()==count)
		for i in range(1,stage.sections.size()):
			check("dragon section %d keeps its spacing"%i,absf((stage.sections[i-1]-stage.sections[i]).length()-TangheDragonStage.SECTION_SPACING)<0.05)
	var stage:=TangheDragonStage.new();stage.configure(4,Vector2(0,-4))
	var seen:=0
	while stage.status!="complete" and seen<8:
		stage.advance(1.0/60.0,Vector2.ZERO,stage.player_target());check("player on target arrives",stage.status=="arrived")
		stage.confirm();seen+=1
	check("four confirmations reveal four characters",seen==4 and stage.status=="complete" and stage.all_chars_shown()==4)
	var short:=TangheDragonStage.new();short.configure(2,Vector2(0,-4));seen=0
	while short.status!="complete" and seen<8:
		short.advance(1.0/60.0,Vector2.ZERO,short.player_target());short.confirm();seen+=1
	check("two sections stop after two characters, matching campaign",seen==2 and seen==mini(TangheCampaign.DRAGON_CHARS.size(),2))

func test_dragon_lantern()->void:
	check("single carrier holds the head",TangheWorld.dragon_piece(0,1)=="head")
	check("head, body and tail for three carriers",[TangheWorld.dragon_piece(0,3),TangheWorld.dragon_piece(1,3),TangheWorld.dragon_piece(2,3)]==["head","body","tail"])
	check("four carriers add a second body",TangheWorld.dragon_piece(1,4)=="body" and TangheWorld.dragon_piece(2,4)=="body" and TangheWorld.dragon_piece(3,4)=="tail")
	for kind in ["head","body","tail"]:
		var lantern:=TangheDragonLantern.new();root.add_child(lantern);lantern.build(kind)
		check("%s lantern has geometry and a light"%kind,lantern.get_child_count()>8 and lantern.glow!=null and lantern.shells.size()>0)
		var top:=0.0
		for child in lantern.get_children():
			if child is MeshInstance3D:top=maxf(top,child.position.y)
		check("%s lantern stays under 4 m"%kind,top<4.0)
		lantern.set_lit(true);check("%s lantern lights up"%kind,lantern.lit and lantern.glow.light_energy>2.0 and lantern.shells[0].material_override==lantern.bright_material)
		lantern.set_lit(false);check("%s lantern dims again"%kind,not lantern.lit and lantern.shells[0].material_override==lantern.dim_material)
		lantern.queue_free()

func test_gate_tower()->void:
	var tower:=TangheGateTower.new();root.add_child(tower);tower.build()
	check("gate tower has geometry and two torch lights",tower.get_child_count()>40 and tower.get_children().filter(func(n):return n is OmniLight3D).size()==2)
	var top:=0.0
	var wall_top:=0.0
	var solids:=0
	for child in tower.get_children():
		if child is MeshInstance3D:
			var box:=child.mesh as BoxMesh
			if box!=null:top=maxf(top,child.position.y+box.size.y*0.5)
		if child is StaticBody3D:solids+=1
	check("gate passage is 3 m wide and the wall about 4 m",is_equal_approx(TangheGateTower.GATE_WIDTH,3.0) and is_equal_approx(TangheGateTower.WALL_HEIGHT,4.0))
	check("tower is a single storey pavilion on the wall",top>6.0 and top<9.0)
	check("wall piers and lintel are solid",solids==3)
	# A walker must be able to pass the gate opening: no solid box overlaps x in [-1.4, 1.4] below the lintel.
	var blocked:=false
	for child in tower.get_children():
		if child is StaticBody3D:
			for shape in child.get_children():
				if shape is CollisionShape3D:
					var size:Vector3=shape.shape.size
					var low:float=child.position.y-size.y*0.5
					if low<TangheGateTower.GATE_HEIGHT-0.05 and absf(child.position.x)-size.x*0.5<1.4:blocked=true
	check("gate opening is not blocked by collision",not blocked)
	tower.queue_free()

func run()->void:
	test_spec();test_routes();test_reading();test_persistence();test_dragon_stage();test_dragon_lantern();test_gate_tower()
	await test_scene()
	check("production scene checks finished",scene_checks_finished)
	print("TangHe verification: %d passed, %d failed, %d complete choice routes" % [passed,failed,tested_routes])
	quit(0 if failed==0 else 1)
