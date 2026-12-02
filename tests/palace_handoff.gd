extends SceneTree
## Check real rig contact and scene lifecycle; independent of visual approval.
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(name: String, condition: bool) -> void:
	if condition:passed+=1
	else:failed+=1;printerr("FAIL: ",name)

func run() -> void:
	var service = root.get_node("CampaignState")
	var original: String = service.save_path
	var path := "user://palace_handoff_%d/save.json" % Time.get_ticks_usec()
	service.save_path=path
	for choice in ["wait","volunteer","show_edict"]:
		service.campaign.reset()
		var game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		await process_frame
		game._start_fresh();game._close_note()
		game.campaign.state["position"]=[0,-8.35]
		game.campaign.state["phase"]="decision"
		game.campaign.collect("edict")
		game.world.build(game.campaign.current_act(),game.campaign)
		game._render();game._choose(choice)
		var scene: TanghePalaceHandoff = game.story_director.palace_handoff
		check(choice+": main choice starts contact scene",scene!=null)
		if scene==null:quit(1);return
		var hero: TangheCharacter = game.world.actor
		for time in [1.5,2.0,2.8,3.15]:
			scene.advance(time)
			hero.pose_driver._process_modification()
			var error:=0.0
			for side in ["left","right"]:
				error=maxf(error,hero.hand_position(side).distance_to(hero.handoff_targets[side]))
			check(choice+": both wrists reach the supported object at %.2f" % time,error<0.025)
		check(choice+": object stays in world and is not detached into flight",scene.object.get_parent()==game.world.dynamic and hero.carried_object==null)
		check(choice+": object reaches the table before release",scene.object.position.distance_to(TanghePalaceHandoff.REST)<0.0001 and not scene.released)
		scene.advance(3.3)
		check(choice+": supported placement releases once",scene.released and scene.events.filter(func(event):return event["type"]=="object_set_down").size()==1)
		var placed := scene.object.global_transform
		scene.advance(3.4)
		check(choice+": released object cannot drift or fly",scene.object.global_transform.is_equal_approx(placed))
		game._open_menu()
		var clock: float = game.story_director.clock
		var transform := scene.object.global_transform
		for frame in 3:await process_frame
		check(choice+": pause holds both scene and prop",game.story_director.clock==clock and scene.object.global_transform.is_equal_approx(transform))
		game._resume_game()
		game.ui.reveal();game._primary()
		check(choice+": skipping keeps one settled choice",not game.story_director.busy and game.campaign.state["choices"]["palace"]==choice and game.campaign.state["phase"]=="result")
		check(choice+": skip leaves the object on the surface",game.world.palace_offering.position.distance_to(TanghePalaceHandoff.REST)<0.0001)
		check(choice+": skip releases hand targets",hero.handoff_weight==0 and hero.handoff_targets.is_empty())
		game.world.build(game.campaign.current_act(),game.campaign)
		var count:=0
		for child in game.world.dynamic.get_children():
			if child.name=="PalaceOffering":count+=1
		check(choice+": rebuilding result restores exactly one settled object",count==1 and game.world.palace_offering.position.distance_to(TanghePalaceHandoff.REST)<0.0001)
		game.sound.shutdown();game.queue_free();await process_frame
	for suffix in ["",".bak",".tmp"]:DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(path.get_base_dir());service.save_path=original
	print("TangHe palace handoff: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
