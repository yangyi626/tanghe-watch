extends "res://tests/yongchang/test_act01.gd"
## Continue from a first-act checkpoint. Each route uses the playable scene and controller.

func checkpoint(route: int) -> void:
	act._start_fresh()
	if route == 0:
		act.state.observe("chess")
		act.state.collect("chess")
	act.state.begin_dialogue()
	for i in act.state.content.dialogue.size():
		act.state.reply(0)
		act.state.advance_line()
	act.state.choose("surrender")
	act._finish()

func collect_at(id: String, approach: Vector3) -> void:
	await walk_to(approach)
	await focus(id)
	press("收起" + act.state.content.objects[id].title)
	check(act.state.inventory.has(id) and not act.world.hidden_piece.visible, "collected " + id)
	await frames(120)
	press("继续走走  →")

func check_rampart(id: String) -> void:
	var world = act.world
	var person: Node3D = world.witnesses[id]
	var player: AnimationPlayer = person.find_child("AnimationPlayer",true,false)
	check(player.assigned_animation == world.RAMPART_ACTIONS[id], "consequence action "+id)
	check(absf(player.current_animation_position/player.current_animation_length-0.5)<0.01,"held contact pose "+id)
	if id == "gate":
		check(absf(world.joint_position(person,"upperarm01.R").z+1.08)<0.025,"shoulder against door")
		check(absf(world.gate_bar.position.y-1.15)<0.005,"crossbar seated")
	else:
		var partner: Node3D = world.partners[id]
		var gap: float = world.joint_position(person,"finger3-2.R").distance_to(world.joint_position(partner,"finger3-2.R"))
		check(partner.visible and gap < 0.025, "hand contact %s %.3fm" % [id,gap])
		if id == "west":
			check(absf(world.stone_basket.position.y-0.43)<0.005,"basket reaches parapet")

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--verify"):
		quit(1)
		return
	act = ACT.instantiate()
	root.add_child(act)
	await frames()
	captures = OS.get_cmdline_user_args().has("--screenshots")
	for route in 3:
		checkpoint(route)
		for index in range(1,5):
			press("下一幕 · " + act.state.chapter(index).title)
			await frames(15)
			check(act.screen == "explore" and act.state.act == index, "chapter entered")
			if route == 0:
				await capture("act%d-entry" % (index+1))
			if index == 1:
				if route == 0:
					await collect_at("shuttle",Vector3(2.6,0,0.52))
				await walk_to(Vector3(3.45,0,0.16))
			elif index == 2:
				await walk_to(Vector3(0,0,-1.1))
				if route == 0:
					await collect_at("wedge",Vector3(-1.34,0,-1.43))
				await walk_to(Vector3(-0.3,0,-2.52))
			elif index == 3:
				for id: String in ["west","gate","ladder"]:
					var point: Vector3 = act.world.points[id]
					await walk_to(Vector3(point.x,0,0.62))
					await focus(id)
					check(act.current_object == id and act.screen == "inspect", "wall " + id)
					press("继续走走  →")
				if route == 0:
					await collect_at("watch_tag",Vector3(-1.54,0,0.46))
				await walk_to(Vector3(0.63,0,1.0))
			else:
				await walk_to(Vector3(-0.50,0,0.83))
			await focus("lead")
			if act.screen != "dialogue":
				check(false,"lead conversation in chapter %d" % index)
				quit(1)
				return
			if route == 0:
				await capture("act%d-dialogue" % (index+1))
			for line: Dictionary in act.state.content.dialogue:
				act.subtitle.visible_characters = -1
				press("回应这句话  →")
				press(line.replies[route % 2].label)
				press("把话说下去  →")
			var options: Array = act.state.content.choices
			var option: Dictionary = options[route % options.size()]
			press(option.label)
			press("就这样说")
			check(act.state.decision == option.id, "decision " + option.id)
			await frames(80)
			if index == 3:
				check_rampart(option.id)
				await capture("wall-" + option.id)
			act._show_title()
			press("继续上次的故事")
			check(act.screen == "response" and act.state.act == index, "resume consequence")
			if index == 3:
				check_rampart(option.id)
			press("继续  →")
			check(act.screen == "complete", "complete chapter")
		var hidden: bool = route == 0
		check((act.world.emperor != null) == hidden, "emperor presence")
		check(act.state.inventory.size() == (4 if hidden else 0), "belongings at deathbed")
		await frames(419)
		if route < 2:
			await capture("ending-hidden" if hidden else "ending-ordinary")
		if OS.get_cmdline_user_args().has("--first-route"):
			break
	print("YONGCHANG LATER: %d checks, %d failures" % [checks, failures])
	if failures:
		quit(1)
	else:
		act._quit_story()
