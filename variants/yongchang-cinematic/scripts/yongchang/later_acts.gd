extends "res://scripts/yongchang/palace.gd"

const Story = preload("res://scripts/yongchang/story_state.gd")
var act: int
var history: Dictionary
var inventory: Array
var lead: Node3D
var beam: MeshInstance3D
var witnesses := {}
var partners := {}
var gate_bar: Node3D
var stone_basket: Node3D
var rampart_tween: Tween
const RAMPART_ACTIONS := {"west":"TakeHand","gate":"BraceDoor","ladder":"ReachBelow"}
var shots := {}
var motion_tween: Tween
var ending_finished := false
var choice := ""

func _init(index: int, past: Dictionary, belongings: Array) -> void:
	act = index
	history = past
	inventory = belongings

func _ready() -> void:
	build_light()
	var sun: DirectionalLight3D = find_children("*","DirectionalLight3D",false,false)[0]
	sun.rotation_degrees = Vector3(-38,-32,0)
	sun.light_energy = [0.0,0.62,0.65,0.50,0.36][act]
	sun.light_color = Color("f4e1c4")
	var env: Environment = find_children("*","WorldEnvironment",false,false)[0].environment
	env.ambient_light_color = Color("c4b8a7") if act == 4 else Color("bbc8cd")
	env.ambient_light_energy = 0.67
	env.sky.sky_material.sky_energy_multiplier = 0.83
	env.fog_light_color = Color("798989")
	env.fog_density = 0.016 if act == 1 else 0.009
	var bounds: Rect2 = Story.BOUNDS[act]
	var c := bounds.get_center()
	furniture_collision(Vector3(c.x,-0.1,c.y),Vector3(bounds.size.x+1,0.2,bounds.size.y+1))
	for x in [bounds.position.x-0.32,bounds.end.x+0.32]:
		furniture_collision(Vector3(x,1,c.y),Vector3(0.1,3,bounds.size.y+1))
	for z in [bounds.position.y-0.32,bounds.end.y+0.32]:
		furniture_collision(Vector3(c.x,1,z),Vector3(bounds.size.x+1,3,0.1))
	match act:
		1: road()
		2: street()
		3: rampart()
		4: chamber()
	build_player()
	restore(Story.START[act], Vector2.ZERO)
	if hidden_piece:
		hands = kit("C02", Vector3.ZERO,PI)
		hands.hide()

func actor(id: String, pos: Vector3, yaw: float, clip: String) -> Node3D:
	var model := kit(id,pos,yaw)
	motion(model,clip,true)
	return model

func shot(id: String, eye: Vector3, target: Vector3, fov := 44.0, margin := 0.43) -> void:
	shots[id] = [eye,target,fov,margin]

func person_shot(id: String, model: Node3D, height: float, offset: Vector3) -> void:
	var target := model.position + Vector3.UP*height
	shot(id,target+offset,target)

func pickup(id: String, model_id: String, pos: Vector3) -> void:
	hidden_piece = kit(model_id,pos,0.25)
	points[id] = pos + Vector3.UP*0.035
	shot(id,pos+Vector3(0.12,0.29,0.31),pos,32,0.065)

func road() -> void:
	# The shoulder extends under the shelter and slopes down beyond the lane.
	var earth := textured_material("soil","slate_floor_02",Color("8d7653"),0.97,0.20)
	box(Vector3(0,-0.22,0),Vector3(95,0.4,95),earth)
	for z in [-18,-6,6,18]:
		kit("A08",Vector3(0,0.05,z))
	for side in [-1,1]:
		for z in [-13,-8,-3,2,7,12]:
			kit("E02", Vector3(side*(6.8+sin(z)),0,z),z*0.56)
	for x in range(-10,11,4):
		kit("A11",Vector3(x,-1.8,-13))
	for x in range(-28,29,4):
		var depth := -18.0 - 1.8 * cos(x * 0.73)
		var grove := kit("E02",Vector3(x,-0.44,depth),x*0.48)
		grove.scale = Vector3.ONE * (1.35 + 0.35*sin(x))
	kit("A09",Vector3(3.55,0,-2.1))
	for x in [1.75,5.35]:
		for z in [-3.3,-0.9]:
			furniture_collision(Vector3(x,1.1,z),Vector3(0.15,2.2,0.16))
	furniture_collision(Vector3(3.55,0.33,-3.45),Vector3(3.8,0.66,0.4))
	kit("P12",Vector3(2.5,0.025,-1.12))
	kit("P11",Vector3(3.4,0,-2.25))
	lead = actor("C04-veteran",Vector3(3.4,0,-2.03),-0.35,"Sit")
	actor("C12",Vector3(4.82,0,-2.5),-0.7,"GatherPack")
	points.lead = lead.position+Vector3.UP*1.15
	person_shot("lead",lead,1.04,Vector3(-0.52,0.42,1.8))
	shot("accompany",Vector3(1.45,1.47,0.24),Vector3(3.15,1.04,-1.86),50,0.7)
	pickup("shuttle","P19",Vector3(2.34,0.073,-0.58))

func street() -> void:
	box(Vector3(0,-0.18,0),Vector3(65,0.32,70),textured_material("lane","slate_floor_02",Color("a29b84"),0.88,0.32))
	for z in [-8,-4,0,4,8]:
		kit("A12",Vector3(0,0.012,z))
	for z in [-6,-1,4]:
		kit("A13-shutter",Vector3(-3.82,0,z),PI/2)
		kit("A13",Vector3(3.82,0,z),-PI/2)
	kit("A10",Vector3(0,0,6))
	for x in [-5.05,5.05]:
		kit("A11",Vector3(x,0,6))
	for x in [-2.18,2.18]:
		furniture_collision(Vector3(x,1.3,6),Vector3(0.85,2.6,0.78))
	kit("E03",Vector3(0,0,-12))
	kit("E02",Vector3(2.65,0,-6.8))
	kit("A14",Vector3(-1.95,0,-2.66),0.12)
	furniture_collision(Vector3(-1.95,0.45,-2.66),Vector3(2.6,0.9,0.8))
	kit("P13",Vector3(-2.2,0.94,-2.48))
	kit("P14",Vector3(-3.02,0,-4))
	kit("P15",Vector3(2.64,0,0.7))
	kit("E05",Vector3(-2.96,0,-1.15))
	beam = box(Vector3(-2.4,1.18,-3.58),Vector3(0.15,2.36,0.18),textured_material("prop","wood_planks_grey",Color("866e51"),0.82,1.4))
	beam.rotation.z = -0.19
	lead = actor("C06-work",Vector3(-2.03,0,-3.53),-0.46,"BraceBeam")
	actor("C07-work",Vector3(-3.01,0,-4.43),0.68,"Weave")
	points.lead = lead.position+Vector3.UP*1.52
	person_shot("lead",lead,1.35,Vector3(0.94,0.19,1.57))
	pickup("wedge","P20",Vector3(-1.18,0.936,-2.40))

func rampart() -> void:
	for x in [-8,-4,0,4,8]:
		kit("A15",Vector3(x,0,-1.38))
		kit("A12",Vector3(x,0.015,0.95)).scale.x = 4.0/5.6
		kit("A11",Vector3(x,-2.9,2.85))
	for x in [-13,2,17]:
		kit("E03",Vector3(x,-3.15,-8),0.08)
		kit("E03",Vector3(x,-3.8,10),0.36)
	kit("A16",Vector3(0,0,-1.1))
	stone_basket = kit("A17",Vector3(-6,0,-0.9)).find_child("StoneBasket",true,false)
	gate_bar = kit("A18",Vector3(0,0,-1.25)).find_child("GateBar",true,false)
	gate_bar.position.y = 1.48
	kit("A19",Vector3(6.1,0,-1.12))
	kit("P15",Vector3(-7.68,0.03,-0.65))
	kit("P16",Vector3(3.45,0.03,-1.05))
	kit("E05",Vector3(-5.6,0.03,-0.33))
	lead = actor("C08",Vector3(0.67,0.03,-0.59),-0.31,"Wait")
	witnesses.west = actor("C06",Vector3(-5.57,0.03,-0.38),0.21,"Wait")
	witnesses.gate = lead
	witnesses.ladder = actor("C07",Vector3(5.67,0.03,-0.38),-0.49,"LookDown")
	partners.west = actor("C01",Vector3(-5.8,0.03,0.25),PI-0.30,"Wait")
	partners.west.hide()
	partners.ladder = actor("C09",Vector3(6.35,-0.58,0.04),PI-0.88,"CradleArm")
	points.lead = lead.position+Vector3.UP*1.52
	person_shot("lead",lead,1.43,Vector3(-0.39,0.14,1.62))
	for id: String in witnesses:
		var person: Node3D = witnesses[id]
		points[id] = person.position+Vector3(-0.86,0.7,-0.5)
		shot(id,person.position+Vector3(0.35,1.6,2.6),person.position+Vector3(-0.24,0.94,-0.19),51,0.64)
	shot("west",Vector3(-3.8,1.67,1.16),Vector3(-5.60,1.06,-0.25),49,0.48)
	shot("gate",Vector3(2.26,1.52,0.98),Vector3(0.44,1.21,-1.13),48,0.44)
	kit("P11",Vector3(-1.55,0.025,-0.77))
	pickup("watch_tag","P21",Vector3(-1.54,0.48,-0.76))

func chamber() -> void:
	kit("A20",Vector3.ZERO)
	kit("P17",Vector3(-0.95,0,-1.62),PI/2)
	furniture_collision(Vector3(-0.95,0.26,-1.62),Vector3(2.12,0.52,1.21))
	lead = actor("C11",Vector3(-0.79,0,-1.03),0.25,"RestHand")
	kit("P18",Vector3(0.58,0,-1.29))
	kit("P10",Vector3(0.6,0.525,-1.37)).scale = Vector3.ONE*0.64
	kit("P11-cabinet",Vector3(-2.92,0,-1.97),PI/2)
	kit("P11",Vector3(1.49,0,-0.46))
	var item_models := ["P02","P19","P20","P21"]
	for i in Story.ITEMS.size():
		if inventory.has(Story.ITEMS[i]):
			kit(item_models[i],Vector3(0.31+0.16*i,0.525,-1.10))
	var visitor: String = {"west":"C06","gate":"C08","ladder":"C07"}[history.act04]
	actor(visitor,Vector3(2.64,0,0.88),-1.88,"Wait")
	if history.act02 == "accompany":
		actor("C12",Vector3(-2.35,0,1.62),2.51,"Wait")
	if history.act03 == "help_repair" and visitor != "C06":
		actor("C06-work",Vector3(-2.83,0,0.43),1.89,"Wait")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.64,1.2,-1.39)
	lamp.light_color = Color("ffcd86")
	lamp.light_energy = 1.1
	lamp.omni_range = 5
	add_child(lamp)
	points.lead = lead.position+Vector3.UP*1.12
	person_shot("lead",lead,1.12,Vector3(0.43,0.28,1.47))
	shot("ending",Vector3(-1.75,1.51,2.12),Vector3(0.28,0.97,-0.87),53,0.56)
	if inventory.size() == Story.ITEMS.size():
		emperor = kit("C03",Vector3(0.03,0,2.83),PI)
		emperor.hide()

func sync_state(items: Array, decision: String) -> void:
	clear_gesture()
	if hidden_piece:
		hidden_piece.visible = not items.has(Story.ITEMS[act])
	choice = decision
	if act == 2:
		beam.rotation.z = 0.0 if choice == "help_repair" else -0.19
	if act == 1 and choice == "accompany":
		motion(lead,"Wait",true)
	if act == 3 and RAMPART_ACTIONS.has(choice):
		rampart_result(true)

func set_consequence(decision: String) -> void:
	choice = decision
	if act == 1 and choice == "accompany":
		motion(lead,"StandUp").queue("Wait")
	elif act == 2 and choice == "help_repair":
		create_tween().tween_property(beam,"rotation:z",0.0,0.85)
	elif act == 3:
		rampart_result(false)

func joint_position(person: Node3D, bone: String) -> Vector3:
	var skeleton: Skeleton3D = person.find_children("*","Skeleton3D",true,false)[0]
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)

func rampart_result(restored: bool) -> void:
	if rampart_tween:
		rampart_tween.kill()
	var person: Node3D = witnesses[choice]
	var players: Array[AnimationPlayer] = [motion(person,RAMPART_ACTIONS[choice])]
	if partners.has(choice):
		var partner: Node3D = partners[choice]
		partner.show()
		players.append(motion(partner,"Present" if choice == "west" else "ReachAbove"))
	else:
		person.rotation.y = -2.42
	for player in players:
		player.pause()
		player.seek(player.current_animation_length*0.50,true)
	if partners.has(choice):
		var other: Node3D = partners[choice]
		other.position += joint_position(person,"finger3-2.R")-joint_position(other,"finger3-2.R")
	else:
		person.position.z += -1.08-joint_position(person,"upperarm01.R").z
	var pose := func(t: float):
		for player in players:
			player.seek(player.current_animation_length*0.50*t,true)
		if choice == "gate":
			gate_bar.position.y = lerpf(1.48,1.15,smoothstep(0.48,1.0,t))
		elif choice == "west":
			stone_basket.position.y = lerpf(-0.42,0.43,smoothstep(0.16,1.0,t))
	if restored:
		pose.call(1.0)
	else:
		pose.call(0.0)
		rampart_tween = create_tween()
		rampart_tween.tween_method(pose,0.0,1.0,1.0)

func present(id: String, animate := true) -> void:
	var view: Array = shots.get(id,shots.lead)
	if camera_tween:
		camera_tween.kill()
	stage_camera.position = view[0]
	stage_camera.look_at(view[1])
	stage_camera.look_at(view[1]-stage_camera.basis.x*view[3])
	stage_camera.fov = view[2]
	stage_camera.current = true
	if id == "ending" and emperor and not ending_finished:
		ending_finished = true
		emperor.show()
		var seat := Vector3(1.41,0,-0.40)
		emperor.rotation.y = atan2(seat.x-emperor.position.x,seat.z-emperor.position.z)
		motion(emperor,"Walk",true)
		motion_tween = create_tween()
		motion_tween.tween_property(emperor,"position",seat,3.5)
		motion_tween.tween_property(emperor,"rotation:y",-1.97,0.5)
		motion_tween.tween_callback(func(): motion(emperor,"SitDown").queue("Sit"))
