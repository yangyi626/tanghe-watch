class_name TangheWorld
extends Node3D
## Walkable authored sets, conditional actors, proximity, camera and battle presentation.
signal approached(id: String)
signal nearest_changed(text: String)

var player: CharacterBody3D
var actor: TangheCharacter
var camera: Camera3D
var geometry: Node3D
var dynamic: Node3D
var g: TangheGeometry
var points: Array = []
var triggered: Dictionary = {}
var labels: Dictionary = {}
var people: Dictionary = {}
var campaign: TangheCampaign
var input_enabled := false
var yaw := 0.0
var pitch := 0.27
var elapsed := 0.0
var shake := 0.0
var focus_id := ""
var focused := false
var nearest := ""
var stage := "palace"
var sun: DirectionalLight3D
var sea: MeshInstance3D
var fire: MeshInstance3D
var target_camera := Vector3.ZERO
var target_look := Vector3.ZERO
var reduced_motion := false
var walking_time := 0.0
var director: Tween
var battle_arrows: Array[MeshInstance3D] = []
var signal_fires: Array[MeshInstance3D] = []
var window_lights: Array[MeshInstance3D] = []
var ending_clock := -1.0

func _ready() -> void:
	geometry = Node3D.new(); add_child(geometry)
	dynamic = Node3D.new(); add_child(dynamic)
	player = CharacterBody3D.new(); add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new(); capsule.radius = 0.28; capsule.height = 1.8
	collision.shape = capsule; collision.position.y = 0.9; player.add_child(collision)
	actor = TangheCharacter.new(); player.add_child(actor); actor.build("hero")
	camera = Camera3D.new(); camera.fov = 52; camera.far = 220; add_child(camera); camera.make_current()

func build(act: Dictionary, story: TangheCampaign) -> void:
	campaign = story; stage = act["world"]; points = act["interactions"]
	for parent in [geometry, dynamic]:
		for child in parent.get_children(): parent.remove_child(child); child.queue_free()
	g = TangheGeometry.new(geometry)
	people.clear(); labels.clear(); triggered.clear(); sea = null; fire = null
	battle_arrows.clear(); signal_fires.clear(); window_lights.clear()
	ending_clock=-1
	focus_id = ""; focused = false; yaw = float(story.state["yaw"]); pitch = 0.27
	player.position = Vector3(story.state["position"][0], 0.05, story.state["position"][1])
	player.velocity = Vector3.ZERO
	actor.seated=false;actor.visible=true;actor.gesture=0;actor.rotation=Vector3.ZERO
	_environment()
	match stage:
		"palace": _palace()
		"road": _road()
		"village": _village()
		"wall": _wall()
		"temple": _temple()
	# invisible edge colliders bound playable sets, leaving scenery outside the walkable area.
	for side in [-1, 1]:
		var barrier := g.box(Vector3(side * 11.2, 1, 0), Vector3(0.3, 2, 29), "485c61", true); barrier.hide()
		barrier = g.box(Vector3(0, 1, side * 14.2), Vector3(23, 2, 0.3), "485c61", true); barrier.hide()
	for point in points:
		if not story.accessible(point): continue
		var data: Array = point["position"]
		var pos := Vector3(data[0], 0, data[2])
		var kind: String = point["kind"]
		var role: String = point.get("role", "soldier")
		if kind in ["clue", "memory"]:
			_prop(role, pos)
		elif role == "beacon":
			g.box(pos + Vector3(0, 0.62, 0), Vector3(1.3, 1.2, 0.75), "676b63")
			g.lantern(pos + Vector3(0, 1.5, 0), false)
		else:
			var npc := person(role, pos, true)
			people[point["id"]] = npc
			if point["id"] in ["wang_fu", "li_wenzhong"]: npc.rotation.y = 0.5
			if point["id"] == "child": npc.rotation.y = -0.5
		var label := g.label(point["label"], pos + Vector3(0, 2.05 if kind in ["npc", "story"] else 0.95, 0), 37, "d9bd83" if kind in ["clue", "memory"] else "e0d9c7")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.no_depth_test = true
		labels[point["id"]] = label
		# A reload beside an already visited NPC must not restart its first sentence.
		if point["id"] in story.state["clues"] or point["id"] in story.state["visited"]: triggered[point["id"]] = true
	_supporting_people()
	g.batch()
	_update_camera(1)

func _environment() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var colors := ProceduralSkyMaterial.new()
	var daytime: bool = stage in ["road", "village"]
	colors.sky_top_color = Color("3d5666") if daytime else Color("081526")
	colors.sky_horizon_color = Color("be9979") if stage == "road" else Color("a5b6b6") if stage == "village" else Color("354550")
	colors.ground_horizon_color = colors.sky_horizon_color
	colors.ground_bottom_color = Color("252e36")
	colors.sun_angle_max = 5
	sky.sky_material = colors; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b4c4c7") if daytime else Color("8198b1")
	e.ambient_light_energy = 0.36 if daytime else 0.20
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e; geometry.add_child(env)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-32 if daytime else -48, -38, 0)
	sun.light_energy = 0.60 if daytime else 0.16; sun.light_color = Color("f0d5b4") if daytime else Color("9cb8d4")
	sun.shadow_enabled = not OS.has_feature("web") and "llvmpipe" not in RenderingServer.get_video_adapter_name().to_lower()
	sun.directional_shadow_max_distance = 35; geometry.add_child(sun)
	if not daytime:
		g.sphere(Vector3(-28, 33, -70), Vector3(3, 3, 3), "dcdfca").material_override = g.mat("b6c6cf", 0.4)
	# Uneven ridgelines recede behind the village; the sea stays open in act four.
	if stage != "wall":
		for i in range(11):
			var hill := g.cyl(Vector3(-105 + i * 21, -8, -105 - (i % 3) * 12), 28, 0, 23 + (i * 7) % 19, "4c666a" if daytime else "172b3c", 5)
			hill.scale = Vector3(1.5, 1, 0.7)
			hill.rotation.y = i * 1.7

func _ground(color: String = "747c79") -> void:
	g.box(Vector3(0, -0.22, 0), Vector3(40, 0.4, 42), color, true)

func _palace() -> void:
	_ground("687475")
	for z in range(-13, 15, 2):
		for x in range(-7, 8, 2):
			g.box(Vector3(x, 0.005, z), Vector3(1.96, 0.035, 1.96), "5b686c" if (x + z) % 4 == 0 else "687575")
	g.box(Vector3(0, 0.04, 0), Vector3(2.8, 0.06, 26), "5b3236")
	for x in [-1.43, 1.43]: g.box(Vector3(x, 0.08, 0), Vector3(0.045, 0.02, 26), "aa8d58")
	for side in [-1, 1]:
		g.box(Vector3(side * 10.5, 2.3, 0), Vector3(0.4, 4.6, 31), "633c36", true)
		for z in [-11, -6, -1, 4, 9, 14]:
			var x: float = side * 8
			g.cyl(Vector3(x, 0.2, z), 0.53, 0.45, 0.4, "949790")
			g.cyl(Vector3(x, 2.35, z), 0.26, 0.23, 4.3, "864c40")
			g.block_cylinder(Vector3(x,2.35,z),0.27,4.3)
			for y in [0.5, 4.25]: g.cyl(Vector3(x, y, z), 0.28, 0.28, 0.07, "b6975c")
			g.box(Vector3(x, 4.6, z), Vector3(1.6, 0.22, 0.5), "8d5b45")
			if z in [-6, 4]: g.lantern(Vector3(side * 7.3, 2.65, z))
			for y in [1.3, 1.65, 2, 2.35, 2.7, 3.05]:
				g.box(Vector3(side * 10.25, y, z), Vector3(0.06, 0.035, 3.1), "aa8e66")
		g.box(Vector3(side * 8, 4.6, 1), Vector3(0.35, 0.35, 30), "79483c")
		g.roof(Vector3(side * 10, 4.8, 0), 5.5, 31)
	g.building(Vector3(0, 0, -17), 19, 8, true)
	g.box(Vector3(0, 0.18, -11.8), Vector3(6, 0.36, 1.3), "8c9390")
	for side in [-1, 1]:
		g.lantern(Vector3(side * 3.5, 2.4, -10.7), false)
		g.box(Vector3(side * 3.5, 0.9, -10.7), Vector3(0.2, 1.8, 0.2), "5a493c")
	g.label("御 书 房", Vector3(0, 3.25, -12.9), 72, "d2b778")

func _road() -> void:
	_ground("686852")
	g.box(Vector3(0, 0, 0), Vector3(6, 0.04, 36), "87765e")
	for i in range(25):
		var side := -1 if i % 2 == 0 else 1
		g.tree(Vector3(side * (6.8 + (i % 4) * 1.6), 0, -15 + i * 1.3), 0.8 + (i % 3) * 0.15)
	for i in range(22): g.grass(Vector3(sin(i * 2.3) * 8, 0, cos(i * 1.7) * 12))
	for side in [-1, 1]:
		var tent := g.box(Vector3(side * 6, 0.8, -4), Vector3(2.9, 1.6, 3.0), "666d60")
		tent.rotation.z = side * 0.05
		g.box(Vector3(side * 6, 1.65, -4), Vector3(3.4, 0.15, 3.5), "8a8c71").rotation.z = side * 0.15
		g.box(Vector3(side * 4, 0.18, 0), Vector3(0.5, 0.36, 2.5), "594b3c")
	g.cyl(Vector3(-1, 0.13, 1), 0.7, 0.65, 0.25, "514d42", 10)
	fire = g.sphere(Vector3(-1, 0.48, 1), Vector3(0.5, 0.8, 0.5), "e29843")
	fire.material_override = g.mat("f3ab4e", 2)
	g.lantern(Vector3(-1, 0.5, 1), false)
	g.box(Vector3(0, 0.5, -12), Vector3(1.2, 1, 0.3), "847b62")
	g.label("浙 东", Vector3(0, 1.1, -11.8), 38)

func _village() -> void:
	_ground("99947a")
	for z in range(-12, 13, 2): g.box(Vector3(0, 0.02, z), Vector3(3.2, 0.04, 1.9), "939588")
	for side in [-1, 1]:
		g.building(Vector3(side * 9.2, 0, -9.8), 5.0, 5.2)
		g.building(Vector3(side * 10, 0, 6.8), 4, 4)
		g.tree(Vector3(side * 8.5, 0, 1), 1.05)
		for x in range(4):
			g.box(Vector3(side * (6 + x), 0.08, 10), Vector3(0.35, 0.15, 5), "62614b")
			for z in [8.5, 9.5, 10.5, 11.5]: g.grass(Vector3(side * (6 + x), 0, z), 2)
	g.cyl(Vector3(-4, 0.38, -1), 0.85, 0.85, 0.76, "888c80", 12)
	g.block_cylinder(Vector3(-4,0.38,-1),0.85,0.76)
	g.cyl(Vector3(-4, 0.77, -1), 0.56, 0.56, 0.03, "253e42", 12)
	for x in [-4.9, -3.1]: g.box(Vector3(x, 1.4, -1), Vector3(0.12, 2.8, 0.14), "74634c")
	g.box(Vector3(-4, 2.8, -1), Vector3(2.3, 0.15, 0.17), "74634c")
	g.box(Vector3(-4, 2.0, -1), Vector3(0.025, 1.5, 0.025), "c3ad7c")
	g.cyl(Vector3(-4, 1.25, -1), 0.17, 0.21, 0.28, "6a5d48", 10)
	g.building(Vector3(0, 0, -16), 10, 6)
	g.label("宁 村 所", Vector3(0, 3.1, -12.8), 58)
	for i in range(8): g.box(Vector3(5.4 + i % 3 * 0.55, 0.2 + floori(i / 3.0) * 0.4, -1.5), Vector3(0.5, 0.36, 0.55), "959a8d")

func _water() -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode world_vertex_coords; varying vec3 world_pos; void vertex(){ world_pos=VERTEX; VERTEX.y+=sin(VERTEX.x*0.19+TIME*0.6)*0.14+cos(VERTEX.z*0.25+TIME*0.45)*0.1; } void fragment(){float w=sin(world_pos.x*0.3+world_pos.z*0.18+TIME)*0.5+0.5; ALBEDO=mix(vec3(0.035,0.105,0.16),vec3(0.095,0.22,0.26),w*0.7); ROUGHNESS=0.37; METALLIC=0.15;}"
	var material := ShaderMaterial.new(); material.shader = shader
	var plane := PlaneMesh.new(); plane.size = Vector2(180, 140); plane.subdivide_width = 50; plane.subdivide_depth = 40
	sea = g.mesh(plane, Vector3(0, -4, -65), material)

func _wall() -> void:
	_ground("687678")
	_water()
	g.box(Vector3(0, -2.3, -11.8), Vector3(26, 4.5, 1.4), "617172")
	for side in [-1, 1]:
		g.box(Vector3(side * 10.7, 0.5, 0), Vector3(0.6, 1, 28), "727d77", true)
	for x in range(-12, 13, 2):
		g.box(Vector3(x, 0.5, -11), Vector3(1.4, 1.0, 0.6), "84928a", true)
		g.box(Vector3(x, 1.1, -11), Vector3(1.0, 0.35, 0.6), "949d8f")
	for x in [-9, -1, 9]:
		g.box(Vector3(x, 1.0, -4), Vector3(0.12, 2.0, 0.12), "5b5145")
		g.lantern(Vector3(x, 2.2, -4), false)
	for i in range(9):
		g.boat(Vector3(-35 + i * 9.0, -3.5, -28 - i % 3 * 12.0), 0.8 + i % 3 * 0.3)
		if i in [2,5]:
			var blaze := g.sphere(Vector3(-35 + i * 9.0, -1.7, -28 - i % 3 * 12.0), Vector3(0.7,1.6,0.7), "dd9349", dynamic)
			blaze.material_override=g.mat("ed9a4b",2.2);signal_fires.append(blaze)
	for side in [-1, 1]:
		g.building(Vector3(side * 16, -1, 7), 6, 6)
		g.box(Vector3(side * 7, 0.35, -9.5), Vector3(1.8, 0.7, 0.8), "7b7e71")
	# A town behind the wall makes the thing being defended physically visible.
	for i in range(8):
		var pos := Vector3(-18 + i * 5, -5, 27 + i % 2 * 8)
		g.building(pos, 4, 5)
		var light:=g.box(pos + Vector3(0, 1.4, -2.6), Vector3(0.7, 0.9, 0.08), "e2ba76", false, dynamic)
		light.material_override = g.mat("e2ba76", 1.6);window_lights.append(light)
	for i in range(18):
		var arrow:=g.box(Vector3.ZERO,Vector3(0.035,0.035,0.8),"c7b78c",false,dynamic)
		arrow.hide();battle_arrows.append(arrow)

func _temple() -> void:
	_ground("514e46")
	g.building(Vector3(0, 0, -17), 17, 7)
	for side in [-1, 1]:
		for z in [-10, -3, 4, 11]:
			g.cyl(Vector3(side * 8, 2.2, z), 0.25, 0.23, 4.4, "654b3c")
			g.block_cylinder(Vector3(side*8,2.2,z),0.26,4.4)
			g.box(Vector3(side * 9.5, 2.1, z), Vector3(0.3, 4.2, 4), "493f36")
		g.lantern(Vector3(side * 5, 1.7, -2), false)
		g.box(Vector3(side * 5, 0.6, -2), Vector3(0.25, 1.2, 0.25), "6c5945")
	# The four mementos stand on one continuous table; no invisible raised floor.
	g.box(Vector3(0, 0.5, -4), Vector3(7.8, 0.15, 0.8), "70573f",true)
	for x in [-3.5, 3.5]: g.box(Vector3(x, 0.25, -4), Vector3(0.15, 0.5, 0.65), "584732")
	g.label("守 望", Vector3(0, 3.0, -13.2), 78, "bda776")

func person(role: String, pos: Vector3, solid: bool = false) -> TangheCharacter:
	var npc := TangheCharacter.new(); dynamic.add_child(npc); npc.position = pos; npc.build(role)
	if solid:
		var body := StaticBody3D.new(); dynamic.add_child(body); body.position = pos + Vector3(0, 0.9, 0)
		var collision := CollisionShape3D.new(); var capsule := CapsuleShape3D.new(); capsule.height = 1.7; capsule.radius = 0.33; collision.shape = capsule; body.add_child(collision)
	return npc

func _supporting_people() -> void:
	if stage == "road":
		for pos in [Vector3(-3,0,2), Vector3(-4,0,4)]: person("soldier",pos)
	if stage == "village":
		for i in range(3): person("villager", Vector3(-2.8 + i * 1.6,0,-9.5))
		if campaign.state["flags"].get("wang_fu", false): people["wang_bridge"] = person("veteran", Vector3(-2,0,-5.5))
	if stage == "wall":
		if campaign.gate_supported("east"):
			for i in range(4): person("farmer",Vector3(-7.5 + (i % 2)*1.2,0,-7.0 - (i / 2)*1.2))
		if campaign.state["flags"].get("wang_fu", false): person("child",Vector3(1.2,0,-5.8))
		if campaign.gate_supported("north"):
			for i in range(3): person("soldier",Vector3(6.5 + i*1.2,0,0))

func _prop(role: String, pos: Vector3) -> void:
	var height := 0.65 if stage == "temple" else 0.20
	match role:
		"scroll":
			g.box(pos + Vector3(0,height,0), Vector3(0.65,0.03,0.42),"c8ba91")
			for x in [-0.34,0.34]:
				var roll := g.cyl(pos+Vector3(x,height+0.02,0),0.045,0.045,0.5,"9b7950",10); roll.rotation.x=PI/2
			for x in [-0.14,-0.04,0.06,0.16]: g.box(pos+Vector3(x,height+0.02,0),Vector3(0.01,0.01,0.22),"5c5648")
		"sandals":
			for x in [-0.16,0.16]:
				g.sphere(pos+Vector3(x,height,0),Vector3(0.19,0.07,0.38),"ab9564")
				for z in [-0.04,0.05]: g.box(pos+Vector3(x,height+0.035,z),Vector3(0.18,0.025,0.025),"d0bd89")
		"stone":
			g.box(pos+Vector3(0,height,0),Vector3(0.6,0.24,0.45),"929686").rotation.y=0.2
		"arrow":
			var arrow:=g.box(pos+Vector3(0,height,0),Vector3(0.60,0.025,0.025),"aa8d58"); arrow.rotation.y=0.3
			g.box(pos+Vector3(0.30,height,0.1),Vector3(0.14,0.03,0.09),"64716b")

func mark_found(id: String) -> void:
	triggered[id] = true

func focus(point_id: String) -> void:
	focus_id = point_id; focused = true
	actor.visible = false
	var point := campaign.find_interaction(point_id)
	if point.get("role","")=="beacon":
		target_camera=Vector3(8,6,1.5)
		target_look=Vector3(0,0.7,-7.5)
		return
	var pos := Vector3.ZERO
	if not point.is_empty(): pos = Vector3(point["position"][0],0,point["position"][2])
	var is_person: bool = people.has(point_id)
	target_look = pos + Vector3(0,1.25 if is_person else 0.4,0)
	target_camera = pos + Vector3(2.6,1.8,3.0) if is_person else pos + Vector3(1.0,1.9,2.2)
	if people.has(point_id):
		people[point_id].look_at(Vector3(player.position.x, people[point_id].position.y, player.position.z))
		people[point_id].speaking = true
	actor.speaking = false

func release_focus() -> void:
	focused = false
	actor.visible = true
	for npc in people.values(): npc.speaking = false

func battle(progress: float) -> void:
	focused = true
	actor.visible = true
	var x: float = {"east": -8.0, "south": 0.0, "north": 8.0}.get(campaign.state["selected_gate"], 0.0)
	target_camera = Vector3(x + 3.5, 3.8, -1.5 - progress*1.7)
	target_look = Vector3(x, 0.9, -12.0 - progress*10.0)
	shake = 0 if reduced_motion else 0.04 + sin(progress*24)*0.025
	actor.gesture = 0.5
	player.position = Vector3(x, 0.02, -8.5)
	for i in range(battle_arrows.size()):
		var arrow:=battle_arrows[i]
		var t:=fmod(elapsed*0.55+i*0.173,1.0)
		arrow.visible=progress>0.15
		arrow.position=Vector3(x+sin(i*8.3)*9,2.0+sin(t*PI)*3.5,-28+t*21)
		arrow.rotation.x=-0.3+0.6*t
	for i in range(signal_fires.size()):signal_fires[i].scale.y=0.85+sin(elapsed*7+i)*0.18
	if progress>0.8:
		sun.light_energy=lerpf(0.16,0.7,(progress-0.8)*5)
		sun.light_color=Color("d3b992")

func ending(id: String) -> void:
	focused = true
	if ending_clock>=0:return
	actor.visible = false
	if id in ["lights", "retire", "alone"]:
		# Looking inward from the sea: the town's lit windows, not a result-only textbox.
		target_camera = Vector3(19, 13, 3)
		target_look = Vector3(0, -2, 28)
		if id == "alone":
			target_camera = Vector3(3.5, 2.0, -1); target_look = Vector3(0,1,-6)
			player.position=Vector3(0,0,-6);actor.visible=true
		elif id=="retire":
			# A physical chronicle closes this route; names outside it stay in the journal.
			var helper:=TangheGeometry.new(dynamic)
			helper.box(Vector3(0,0.8,-5),Vector3(2.3,0.16,1.5),"594734")
			for side in [-1,1]:helper.box(Vector3(side*0.54,0.91,-5),Vector3(1.04,0.05,1.35),"c7b68d")
			var heading:=helper.label("汤 和\n海 防 纪 事",Vector3(-0.52,0.96,-5),34,"463e32")
			heading.rotation_degrees.x=-90
			var page:=helper.box(Vector3(0.53,0.96,-5),Vector3(1.03,0.025,1.33),"d6c7a0")
			var turn:=page.create_tween().set_loops()
			turn.tween_property(page,"rotation:z",-PI,1.8).set_trans(Tween.TRANS_SINE)
			turn.tween_interval(1.0);turn.tween_property(page,"rotation:z",0.0,0.01)
			target_camera=Vector3(1.9,2.8,-1.6);target_look=Vector3(0,0.9,-5)
	else:
		target_camera = Vector3(4,2.1,-1); target_look = Vector3(0,1.2,-6)
		if people.has("visitor_arrival"):
			people["visitor_arrival"].position=Vector3(1.0,-0.38,-6)
			people["visitor_arrival"].rotation.y=PI/2
			people["visitor_arrival"].sit_down()
		else:people["last_friend"] = person("emperor",Vector3(1.0,0,-6))
		player.position = Vector3(-0.8,0,-6)
		player.rotation.y = -PI/2
		actor.visible = true
		actor.sit_down()
		var helper:=TangheGeometry.new(dynamic)
		helper.box(Vector3(-0.8,0.28,-6.35),Vector3(1.1,0.56,1.9),"5f4937")
		helper.box(Vector3(-0.8,0.59,-6.35),Vector3(1.08,0.10,1.86),"56666d")
		for x in [-0.8,1.0]:
			helper.box(Vector3(x,0.40,-6.0),Vector3(0.7,0.16,0.7),"5f4937")
			for side in [-1,1]:helper.box(Vector3(x+side*0.25,0.2,-6.0),Vector3(0.10,0.4,0.5),"534232")
	for i in range(window_lights.size()):
		window_lights[i].visible=false
	ending_clock=0

func show_choice(id:String)->void:
	if stage=="palace":
		var prop:=Node3D.new();dynamic.add_child(prop)
		var helper:=TangheGeometry.new(prop)
		if id=="show_edict":
			helper.box(Vector3.ZERO,Vector3(0.7,0.025,0.4),"c8ba91")
		else:
			helper.box(Vector3.ZERO,Vector3(0.07,0.035,0.95),"b2b8ae")
			helper.box(Vector3(0,0,0.3),Vector3(0.26,0.05,0.06),"af9662")
			helper.box(Vector3(0,0,0.48),Vector3(0.07,0.05,0.28),"413c33")
		prop.position=Vector3(0,1.1,-7.3)
		var tween:=prop.create_tween()
		tween.tween_property(prop,"position",Vector3(0,0.9,-9.4),1.3).set_trans(Tween.TRANS_SINE)
	elif stage=="village" and id in ["listen","return_stones"]:
		for i in range(3):
			var npc:=person("farmer",Vector3(4+i*0.8,0,-3))
			var tween:=npc.create_tween();tween.tween_property(npc,"position",Vector3(2+i*0.8,0,-6),1.6+i*0.2)
			npc.moving=true
			tween.tween_callback(func():npc.moving=false)

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled: return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x*0.005; pitch = clampf(pitch + event.relative.y*0.004,0.12,0.8)
	if event.is_action_pressed("interact") and not nearest.is_empty(): approached.emit(nearest)

func _physics_process(delta: float) -> void:
	if player == null: return
	elapsed += delta
	if ending_clock>=0:
		ending_clock+=delta
		for i in range(window_lights.size()):window_lights[i].visible=ending_clock>i*0.55
	var direction := Vector3.ZERO
	if input_enabled:
		var axis := Input.get_vector("move_left","move_right","move_forward","move_back")
		direction = Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
	player.velocity.x = direction.x*3.7; player.velocity.z=direction.z*3.7
	player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y-delta*20
	player.move_and_slide()
	actor.moving = direction.length()>0.1
	if actor.moving:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-direction.x,-direction.z),delta*10)
		walking_time += delta
	if fire != null: fire.scale.y=0.9+sin(elapsed*8)*0.08
	_update_camera(delta)
	var best := 3.1; nearest=""
	for point in points:
		var id: String=point["id"]
		if not labels.has(id): continue
		var pos:=Vector3(point["position"][0],0,point["position"][2])
		var dist:=Vector2(player.position.x-pos.x,player.position.z-pos.z).length()
		labels[id].visible = input_enabled and dist<4.0
		if dist<best: best=dist; nearest=id
		if input_enabled and dist<1.65 and not triggered.has(id):
			triggered[id]=true
			approached.emit(id)
			break
	if input_enabled:
		nearest_changed.emit("E · " + campaign.find_interaction(nearest).get("label", "") if not nearest.is_empty() else "")

func _update_camera(delta: float) -> void:
	var look: Vector3
	var desired: Vector3
	if focused:
		look = target_look; desired = target_camera
	else:
		look = player.position+Vector3(0,1.25,0)
		desired = look+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*6.2
		# Clip the orbit before it crosses set walls. Exclude the player's collider.
		var query:=PhysicsRayQueryParameters3D.create(look,desired)
		query.exclude=[player.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty(): desired=hit["position"]+(look-hit["position"]).normalized()*0.2
	camera.position = camera.position.lerp(desired,minf(delta*6,1))
	camera.look_at(look)
	if shake>0 and not reduced_motion: camera.position.x+=sin(elapsed*37)*shake
