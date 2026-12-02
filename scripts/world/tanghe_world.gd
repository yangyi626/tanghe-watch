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
var combat_stage: TangheGateStage
var work_stone: MeshInstance3D
var environment: Environment
var sky_colors: ProceduralSkyMaterial

func _ready() -> void:
	geometry = Node3D.new(); add_child(geometry)
	dynamic = Node3D.new(); add_child(dynamic)
	player = CharacterBody3D.new(); add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new(); capsule.radius = 0.28; capsule.height = 1.8
	collision.shape = capsule; collision.position.y = 0.9; player.add_child(collision)
	actor = TangheCharacter.new(); player.add_child(actor); actor.build("hero")
	camera = Camera3D.new(); camera.fov = 47; camera.far = 180; add_child(camera); camera.make_current()

func build(act: Dictionary, story: TangheCampaign) -> void:
	if combat_stage != null: combat_stage.set_paused(false)
	combat_stage = null
	actor.clear_combat_pose()
	campaign = story; stage = act["world"]; points = act["interactions"]
	actor.show_waist_blade(stage == "palace" and not story.state["choices"].has("palace"))
	for parent in [geometry, dynamic]:
		for child in parent.get_children(): parent.remove_child(child); child.queue_free()
	g = TangheGeometry.new(geometry)
	people.clear(); labels.clear(); triggered.clear(); sea = null; fire = null
	work_stone=null
	battle_arrows.clear(); signal_fires.clear(); window_lights.clear()
	ending_clock=-1
	focus_id = ""; focused = false; yaw = float(story.state["yaw"]); pitch = 0.27
	player.position = Vector3(story.state["position"][0], 0.05, story.state["position"][1])
	player.rotation=Vector3.ZERO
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
	if stage in ["road","village"]:
		# Close the walkable set with distant trees and low landscape instead of a flat horizon.
		for i in range(14):g.tree(Vector3(-26+i*4.0,0,-20.0-(i%3)*4.0),0.95+(i%4)*0.15,stage=="road")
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
	environment=e;sky_colors=colors
	var daytime: bool = stage in ["road", "village"]
	colors.sky_top_color = Color("647e86") if daytime else Color("0b1a2b")
	colors.sky_horizon_color = Color("c8ac88") if stage == "road" else Color("c5cdc5") if stage == "village" else Color("3b5364")
	colors.ground_horizon_color = colors.sky_horizon_color
	colors.ground_bottom_color = Color("252e36")
	colors.sun_angle_max = 5
	sky.sky_material = colors; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c2ccc6") if daytime else Color("8ca7bf")
	e.ambient_light_energy = 0.55 if daytime else 0.50
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.fog_enabled = true
	e.fog_light_color = Color("9faeaa") if daytime else Color("253a4a")
	e.fog_density = 0.004 if daytime else 0.009
	e.fog_sky_affect = 0.22
	env.environment = e; geometry.add_child(env)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-32 if daytime else -48, -38, 0)
	sun.light_energy = 1.0 if daytime else 0.85; sun.light_color = Color("f0d5b4") if daytime else Color("a9c7df")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32
	sun.shadow_bias = 0.035
	if stage=="road":sun.rotation_degrees.x=-18;sun.light_color=Color("ecc493");sun.light_energy=0.8
	geometry.add_child(sun)
	if not daytime:
		g.sphere(Vector3(-28, 33, -70), Vector3(3, 3, 3), "dcdfca").material_override = g.mat("b6c6cf", 0.4)
	# Uneven ridgelines recede behind the village; the sea stays open in act four.
	if stage in ["road","village"]:
		for i in range(3):g.ridge(Vector3((i%2)*-13,-4,-66-i*27),220,20+i*8,["65706b","7a8780","939d93"][i],i*3+2)

func _ground(color: String = "747c79") -> void:
	if stage in ["road","village"]:g.box(Vector3(0,-0.40,-35),Vector3(200,0.15,220),"686852")
	g.box(Vector3(0, -0.22, 0), Vector3(40, 0.4, 42), color, true)

func _palace() -> void:
	_ground("687475")
	for z in range(-13, 15, 2):
		for x in range(-7, 8, 2):
			g.box(Vector3(x, 0.005, z), Vector3(1.96, 0.035, 1.96), "5b686c" if (x + z) % 4 == 0 else "687575")
	# The central stone walk stays clear; people and the sealed gate carry the eye.
	for x in [-3.45,3.45]:g.box(Vector3(x,0.035,0),Vector3(0.18,0.06,28),"949790")
	for side in [-1, 1]:
		g.box(Vector3(side * 10.5, 2.3, 0), Vector3(0.4, 4.6, 31), "633c36", true)
		for z in [-11, -6, -1, 4, 9, 14]:
			var x: float = side * 6.8
			g.cyl(Vector3(x, 0.2, z), 0.53, 0.45, 0.4, "949790")
			g.cyl(Vector3(x, 2.35, z), 0.26, 0.23, 4.3, "864c40")
			g.block_cylinder(Vector3(x,2.35,z),0.27,4.3)
			for y in [0.5, 4.25]: g.cyl(Vector3(x, y, z), 0.28, 0.28, 0.07, "b6975c")
			for tier in range(3):
				g.box(Vector3(x,4.30+tier*0.15,z),Vector3(0.7+tier*0.4,0.12,0.45+tier*0.18),"8d5b45")
			for offset in [-1,1]:g.beam(Vector3(x,3.5,z),Vector3(x,4.4,z+offset*0.9),0.09,"79483c")
			if z in [-11,-1,9]: g.lantern(Vector3(side * 6.1, 3.0, z))
			# Recessed lattice openings, viewed along the cloister rather than a fence.
			var panel:=Node3D.new();geometry.add_child(panel);panel.position=Vector3(side*10.26,2.5,z)
			panel.rotation.y=-side*PI/2
			var window:=TangheGeometry.new(panel);window.lattice(Vector3.ZERO,2.9,1.65);window.batch()
		g.box(Vector3(side * 6.8, 4.6, 1), Vector3(0.35, 0.35, 30), "79483c")
		var eave:=Node3D.new();geometry.add_child(eave);eave.position=Vector3(side*8.8,4.8,0);eave.rotation.y=PI/2
		var roof_geometry:=TangheGeometry.new(eave);roof_geometry.roof(Vector3.ZERO,32,5.8);roof_geometry.batch()
		# Stone curbs and a single old tree close the outer corners of the court.
		g.box(Vector3(side*9.0,0.14,6),Vector3(1.8,0.28,3.5),"777c79")
		g.tree(Vector3(side*9.0,0.30,6),0.78,true)
		for i in range(14):
			var leaf:=g.sphere(Vector3(side*(7.7+fmod(i*0.43,2.2)),0.05,3+fmod(i*1.27,6.0)),Vector3(0.13,0.008,0.08),"b4a574")
			leaf.rotation.y=i*1.7
	g.building(Vector3(0, 0, -17), 19, 8, true)
	g.box(Vector3(0, 0.18, -11.8), Vector3(6, 0.36, 1.3), "8c9390")
	for side in [-1, 1]:
		g.lantern(Vector3(side * 3.5, 2.4, -10.7), false)
		g.box(Vector3(side * 3.5, 0.9, -10.7), Vector3(0.2, 1.8, 0.2), "5a493c")
	g.box(Vector3(0,3.65,-12.70),Vector3(3.0,0.66,0.12),"302f30")
	g.label("御 书 房", Vector3(0, 3.65, -12.60), 42, "d2b778")
	for side in [-1,1]:
		g.cyl(Vector3(side*4.8,0.35,-11),0.40,0.52,0.65,"526369",12)
		g.cyl(Vector3(side*4.8,0.72,-11),0.54,0.54,0.10,"9a9277",12)
	# The sword/edict has a real receiving surface between the two old friends.
	g.box(Vector3(0,0.88,-9.2),Vector3(1.6,0.12,0.68),"70573f")
	for x in [-0.68,0.68]:
		for z in [-9.43,-8.97]:g.box(Vector3(x,0.43,z),Vector3(0.075,0.86,0.075),"584732")
	g.candle(Vector3(0.65,0.96,-9.25))
	if campaign.state["choices"].has("palace"):
		var prop := Node3D.new();dynamic.add_child(prop);prop.position=Vector3(0,0.96,-9.2)
		make_offering(prop,campaign.state["choices"]["palace"]=="show_edict")

func _road() -> void:
	_ground("686852")
	g.box(Vector3(0, 0, 0), Vector3(6, 0.04, 36), "87765e")
	for i in range(25):
		var side := -1 if i % 2 == 0 else 1
		g.tree(Vector3(side * (6.8 + (i % 4) * 1.6), 0, -15 + i * 1.3), 0.8 + (i % 3) * 0.15)
	for i in range(22): g.grass(Vector3(sin(i * 2.3) * 8, 0, cos(i * 1.7) * 12))
	for side in [-1, 1]:
		g.tent(Vector3(side*7.0,0,-4),side)
		g.beam(Vector3(side*4,0.20,-1),Vector3(side*4,0.20,1.5),0.20,"594b3c",9)
		g.jar(Vector3(side*5.1,0,-1.4),0.8)
	for i in range(11):
		var stone:=g.sphere(Vector3(-1+cos(i*TAU/11)*0.65,0.10,1+sin(i*TAU/11)*0.65),Vector3(0.30,0.22,0.26),"888c80")
		stone.rotation.y=i*1.3
	for i in range(3):g.beam(Vector3(-1.4+i*0.2,0.12,0.65),Vector3(-0.8+i*0.12,0.18,1.4),0.09,"4f4942")
	fire = g.cyl(Vector3(-1, 0.48, 1),0.24,0.015,0.72,"e29843",7)
	var flame_material:=StandardMaterial3D.new();flame_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;flame_material.albedo_color=Color("e5a25d");fire.material_override=flame_material
	var fire_light:=OmniLight3D.new();fire_light.position=Vector3(-1,0.8,1);fire_light.light_color=Color("f0b56b");fire_light.light_energy=1.8;fire_light.omni_range=5;geometry.add_child(fire_light)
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
	for i in range(1,8): g.box(Vector3(5.4 + i % 3 * 0.55, 0.2 + floori(i / 3.0) * 0.4, -1.5), Vector3(0.5, 0.36, 0.55), "959a8d")
	work_stone=g.box(Vector3(5.4,0.20,-1.5),Vector3(0.5,0.36,0.55),"959a8d",false,dynamic)
	if int(campaign.state.get("work_task",{}).get("step",0))>=1 and campaign.state["choices"].get("ningcun","")=="return_stones":work_stone.hide()
	for i in range(5):g.jar(Vector3(-7.0+fmod(i*0.8,1.7),0,-7.4+(i/3.0)*0.7),0.75+(i%2)*0.2)
	if campaign.state.get("work_task",{}).get("status","") == "complete" and campaign.state["choices"].get("ningcun","") == "return_stones":
		g.box(Vector3(3,0.18,1.15),Vector3(0.65,0.32,0.45),"929686")

func _water() -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode world_vertex_coords; varying vec3 world_pos; void vertex(){ world_pos=VERTEX; VERTEX.y+=sin(VERTEX.x*0.19+TIME*0.6)*0.14+cos(VERTEX.z*0.25+TIME*0.45)*0.1; } void fragment(){float w=sin(world_pos.x*0.3+world_pos.z*0.18+TIME)*0.5+0.5; ALBEDO=mix(vec3(0.035,0.105,0.16),vec3(0.095,0.22,0.26),w*0.7); ROUGHNESS=0.37; METALLIC=0.15;}"
	var material := ShaderMaterial.new(); material.shader = shader
	var plane := PlaneMesh.new(); plane.size = Vector2(180, 140); plane.subdivide_width = 50; plane.subdivide_depth = 40
	sea = g.mesh(plane, Vector3(0, -4, -65), material)

func _wall() -> void:
	g.box(Vector3(0,-0.22,2),Vector3(26,0.4,28),"687678",true)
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
	g.box(Vector3(0,4.55,1),Vector3(14.3,0.20,26),"493f36")
	# An actual bedside chamber, with a view through the rear window into the town.
	for x in range(-6,7):g.box(Vector3(x,0.006,0),Vector3(0.97,0.025,27),"5f4937")
	for x in [-5.2,5.2]:g.box(Vector3(x,2.2,-11),Vector3(3.8,4.4,0.3),"a69c86",true)
	g.box(Vector3(0,0.45,-11),Vector3(6.8,0.9,0.3),"a69c86",true)
	g.box(Vector3(0,3.9,-11),Vector3(6.8,1.1,0.3),"a69c86",true)
	for x in [-3.5,3.5]:g.box(Vector3(x,2.2,-10.78),Vector3(0.16,2.5,0.18),"654b3c")
	for y in [1.0,3.45]:g.box(Vector3(0,y,-10.78),Vector3(7.2,0.16,0.18),"654b3c")
	for x in [-2.8,-1.4,0,1.4,2.8]:g.box(Vector3(x,2.2,-10.77),Vector3(0.035,2.4,0.07),"654b3c")
	for y in [1.5,2.95]:g.box(Vector3(0,y,-10.77),Vector3(7,0.035,0.07),"654b3c")
	for i in range(7):
		var pos:=Vector3(-12+i*4,-3,-24-(i%2)*5)
		g.building(pos,3.2,4)
		var lit:=g.box(pos+Vector3(0,2.0,2.15),Vector3(0.6,0.7,0.04),"edc484",false,dynamic)
		lit.material_override=g.mat("edc484",0.7);window_lights.append(lit)
	g.box(Vector3(0,-1.6,-15.5),Vector3(26,1.8,0.8),"617172")
	for x in range(-12,13,2):g.box(Vector3(x,-0.35,-15.5),Vector3(1,0.7,0.8),"84928a")
	for side in [-1, 1]:
		for z in [-10, -3, 4, 11]:
			g.cyl(Vector3(side * 6.7, 2.2, z), 0.18, 0.17, 4.4, "654b3c")
			g.box(Vector3(side*7,2.2,z),Vector3(0.25,4.4,7.0),"493f36",true)
			g.box(Vector3(0,4.35,z),Vector3(14,0.25,0.28),"654b3c")
		g.lantern(Vector3(side * 5.6, 1.7, -5), false)
		g.box(Vector3(side * 5.6, 0.6, -5), Vector3(0.25, 1.2, 0.25), "6c5945")
	# The four mementos stand on one continuous table; no invisible raised floor.
	g.box(Vector3(0, 0.5, -4), Vector3(7.8, 0.15, 0.8), "70573f",true)
	for x in [-3.5, 3.5]: g.box(Vector3(x, 0.25, -4), Vector3(0.15, 0.5, 0.65), "584732")
	g.candle(Vector3(-3.7,0.60,-4))
	g.jar(Vector3(5.7,0,-8.5),1.15)
	for side in [-1,1]:
		g.box(Vector3(side*5.0,2.3,-10.75),Vector3(0.65,2.4,0.035),"c8ba91")
		g.label("守\n望" if side==-1 else "海\n疆",Vector3(side*5.0,2.3,-10.68),33,"75684e")

func person(role: String, pos: Vector3, solid: bool = false) -> TangheCharacter:
	var npc := TangheCharacter.new(); dynamic.add_child(npc); npc.position = pos; npc.build(role)
	npc.rotation.y=PI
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
		people["command_runner"] = person("young_soldier",Vector3(1.7,0,-8.8))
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
	if combat_stage != null and campaign.state["phase"] == "result" and int(campaign.state["act_index"]) == 3:
		focused = true
		if combat_stage.dawn_time < 0: combat_stage.dawn()
		return
	focus_id = point_id; focused = true
	actor.visible = true
	var point := campaign.find_interaction(point_id)
	if point.get("role","")=="beacon":
		target_camera=Vector3(8,6,1.5)
		target_look=Vector3(0,0.7,-7.5)
		return
	var pos := Vector3.ZERO
	if not point.is_empty(): pos = Vector3(point["position"][0],0,point["position"][2])
	var is_person: bool = people.has(point_id)
	target_look = pos + Vector3(0.32,1.18 if is_person else 0.4,0)
	target_camera = pos + Vector3(2.1,1.72,3.3) if is_person else pos + Vector3(1.0,1.9,2.2)
	if people.has(point_id):
		people[point_id].look_at(Vector3(player.position.x, people[point_id].position.y, player.position.z))
		people[point_id].speaking = true
		actor.look_at(Vector3(pos.x,actor.global_position.y,pos.z))
	actor.speaking = false

func release_focus() -> void:
	focused = false
	actor.visible = true
	camera.fov = 52
	for npc in people.values(): npc.speaking = false

func frame_speaker(speaker: String, point_id: String, line_index: int = -1) -> void:
	focused = true
	for npc in people.values():npc.speaking = false
	actor.speaking = speaker == "汤和"
	var npc: TangheCharacter = people.get(point_id)
	if npc == null:return
	var pos := npc.global_position
	var hero := player.global_position
	if stage == "palace" and line_index in [0,1,2,3]:
		target_camera = Vector3(3.1,1.95,-5.8);target_look = (pos+hero)*0.5+Vector3(0,1.20,0);camera.fov=47
	elif speaker == "汤和":
		target_camera = hero+Vector3(1.9,1.65,-2.7)
		target_look = hero+Vector3(0,1.35,0);camera.fov=43
	else:
		npc.speaking = true
		target_camera = pos+Vector3(1.65,1.70,2.6)
		target_look = pos+Vector3(0.10,1.35,0);camera.fov=43
	if stage == "palace" and line_index == 4:
		npc.gaze_down = 1.0
		target_camera = Vector3(1.7,1.78,-6.9);target_look = Vector3(0,1.28,-9.7)
	else:npc.gaze_down = 0
	npc.look_at(Vector3(hero.x,npc.global_position.y,hero.z))
	actor.look_at(Vector3(pos.x,actor.global_position.y,pos.z))
	# Reading and decision retain enough space around the face and hands.

func make_offering(parent: Node3D, edict: bool) -> void:
	var helper := TangheGeometry.new(parent)
	if edict:
		helper.box(Vector3.ZERO,Vector3(0.68,0.025,0.36),"c8ba91")
		for x in [-0.35,0.35]:
			var roll := helper.cyl(Vector3(x,0.018,0),0.035,0.035,0.42,"9b7950",10);roll.rotation.x=PI/2
		for x in [-0.15,-0.05,0.05,0.15]:helper.box(Vector3(x,0.018,0),Vector3(0.008,0.008,0.20),"5c5648")
		helper.box(Vector3(0.20,0.018,0.1),Vector3(0.065,0.008,0.065),"8b4436")
	else:
		helper.box(Vector3(-0.12,0,0),Vector3(0.95,0.025,0.068),"a7b6bd")
		helper.box(Vector3(0.39,0,0),Vector3(0.035,0.04,0.18),"b59b63")
		helper.box(Vector3(0.55,0,0),Vector3(0.27,0.045,0.058),"302d29")

func title_view() -> void:
	focused=true
	actor.visible=true
	target_camera=Vector3(-4.5,3.1,11.6)
	target_look=Vector3(0.0,1.8,-7)

func enter_encounter(battle: TangheGuardEncounter) -> void:
	if combat_stage != null:
		combat_stage.set_paused(false)
		dynamic.remove_child(combat_stage);combat_stage.queue_free();combat_stage = null
	for child in dynamic.get_children():
		dynamic.remove_child(child);child.queue_free()
	for label in labels.values(): label.hide()
	people.clear()
	actor.rotation = Vector3.ZERO;actor.visible = true;actor.seated = false
	focused = true;input_enabled = false;yaw = 0
	combat_stage = TangheGateStage.new();dynamic.add_child(combat_stage)
	combat_stage.build(self,battle)

func pause_encounter(value: bool) -> void:
	if combat_stage != null: combat_stage.set_paused(value)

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
			people["visitor_arrival"].position=Vector3(1.0,0,-6)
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

var dragon_group: Node3D
var dragon_sections: Array[TangheCharacter] = []   # carriers; index 0 is the player's own actor (null)
var dragon_lanterns: Array[TangheDragonLantern] = []
var dragon_tower: TangheGateTower
const TOWER_POSITION := Vector3(0, 0, -10.8)       # inside the sea wall, behind the formation centre at z=-6
var dragon_overhead_active := false
const LANTERN_OFFSET := Vector3(0.5, 0, 0)         # the pole stands beside its carrier

## First carrier holds the head, the last holds the tail (when there is more than one), the rest hold body pieces.
static func dragon_piece(index: int, count: int) -> String:
	if index == 0: return "head"
	if index == count - 1: return "tail"
	return "body"

func show_dragon(stage_ref: TangheDragonStage) -> void:
	if is_instance_valid(dragon_group):
		dragon_group.queue_free()
	dragon_group = Node3D.new(); dynamic.add_child(dragon_group)
	dragon_sections = []
	dragon_lanterns = []
	dragon_overhead_active = false
	# The finished battle stage would keep resetting the player position and block walking.
	# _render() rebuilds the aftermath from combat_report once the dance is over.
	if combat_stage != null:
		combat_stage.set_paused(false)
		dynamic.remove_child(combat_stage);combat_stage.queue_free();combat_stage = null
	actor.rotation = Vector3.ZERO;actor.visible = true
	focused = false
	# The gate tower belongs to the dance only: in battle it would stand where the raiders arrive.
	dragon_tower = TangheGateTower.new()
	dragon_group.add_child(dragon_tower)
	dragon_tower.position = TOWER_POSITION
	dragon_tower.build()
	for i in range(stage_ref.node_count):
		var p: Vector2 = stage_ref.sections[i]
		if i == 0:
			# Section 0 is the player's own actor; no second hero model.
			dragon_sections.append(null)
		else:
			var person_actor := TangheCharacter.new()
			dragon_group.add_child(person_actor)
			person_actor.build("villager")
			person_actor.position = Vector3(p.x, 0, p.y)
			person_actor.rotation.y = PI
			dragon_sections.append(person_actor)
		var lantern := TangheDragonLantern.new()
		dragon_group.add_child(lantern)
		lantern.build(dragon_piece(i, stage_ref.node_count))
		lantern.position = Vector3(p.x, 0, p.y) + LANTERN_OFFSET
		dragon_lanterns.append(lantern)

func update_dragon_actors(stage_ref: TangheDragonStage) -> void:
	if not is_instance_valid(dragon_group): return
	for i in range(mini(dragon_sections.size(), stage_ref.sections.size())):
		var p: Vector2 = stage_ref.sections[i]
		var person := dragon_sections[i]
		if person != null:
			person.position = Vector3(p.x, 0, p.y)
			if i < stage_ref.targets.size():
				var t: Vector2 = stage_ref.targets[i]
				person.rotation.y = atan2(t.x - p.x, t.y - p.y) + PI
		if i < dragon_lanterns.size():
			dragon_lanterns[i].position = Vector3(p.x, 0, p.y) + LANTERN_OFFSET

func show_dragon_overhead(_stage_ref: TangheDragonStage) -> void:
	dragon_overhead_active = true
	focused = true
	# High overhead look at the formation centre (0, -6)
	target_camera = Vector3(0.0, 14.0, -1.5)
	target_look = Vector3(0.0, 1.5, -6.0)
	camera.fov = 60
	# Light every section: the character reads from the sky.
	for lantern in dragon_lanterns:
		lantern.set_lit(true)

func release_dragon_overhead() -> void:
	dragon_overhead_active = false
	focused = false
	camera.fov = 52
	for lantern in dragon_lanterns:
		lantern.set_lit(false)

func show_dragon_complete() -> void:
	# Final wide view: all four characters in the sky, dawn light
	focused = true
	target_camera = Vector3(0.0, 16.0, 0.0)
	target_look = Vector3(0.0, 1.0, -6.0)
	camera.fov = 62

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

func show_work(work: TangheCommunityWork) -> void:
	if work.carrying() and actor.carried_object == null:
		actor.combat_enabled = true;actor.combat_pose = "carry"
		actor.carried_object = Node3D.new();actor.add_child(actor.carried_object)
		var stone := TangheGeometry.new(actor.carried_object)
		stone.box(Vector3.ZERO,Vector3(0.65,0.32,0.45),"929686")
	elif not work.carrying() and actor.carried_object != null:
		actor.carried_object.queue_free();actor.carried_object=null
		actor.combat_pose="place_stone";actor.work_target=0
	if work.choice=="return_stones" and work.step>=1 and work_stone!=null:work_stone.hide()
	if work.status == "complete" and work.choice == "return_stones":
		var stone := TangheGeometry.new(dynamic)
		stone.box(Vector3(3,0.18,1.15),Vector3(0.65,0.32,0.45),"929686")

func work_pose(work: TangheCommunityWork) -> void:
	if work.choice!="return_stones":return
	if work.progress>0:
		actor.combat_enabled=true;actor.combat_pose="place_stone";actor.work_target=work.progress
	elif work.carrying():
		actor.combat_enabled=true;actor.combat_pose="carry";actor.work_target=0
	else:actor.work_target=0

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled and (combat_stage == null or combat_stage.paused): return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x*0.005; pitch = clampf(pitch + event.relative.y*0.004,0.12,0.8)
	if input_enabled and event.is_action_pressed("interact") and not nearest.is_empty(): approached.emit(nearest)

func _physics_process(delta: float) -> void:
	if player == null: return
	if combat_stage != null:
		if not combat_stage.paused: elapsed += delta
		_update_camera(delta)
		return
	elapsed += delta
	if ending_clock>=0:
		ending_clock+=delta
		for i in range(window_lights.size()):window_lights[i].visible=ending_clock>i*0.55
	var direction := Vector3.ZERO
	if input_enabled:
		var axis := Input.get_vector("move_left","move_right","move_forward","move_back")
		direction = Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
	var speed := 2.4 if actor.carried_object != null else 3.7
	player.velocity.x = direction.x*speed; player.velocity.z=direction.z*speed
	player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y-delta*20
	player.move_and_slide()
	actor.moving = direction.length()>0.1 or actor.staged_moving
	if actor.moving:
		if direction.length()>0.1:actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-direction.x,-direction.z),delta*10)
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
		look = player.position+Vector3(0.28,1.18,0)
		desired = look+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*5.1
		# Clip the orbit before it crosses set walls. Exclude the player's collider.
		var query:=PhysicsRayQueryParameters3D.create(look,desired)
		query.exclude=[player.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty(): desired=hit["position"]+(look-hit["position"]).normalized()*0.2
	camera.position = camera.position.lerp(desired,minf(delta*6,1))
	camera.look_at(look)
	if shake>0 and not reduced_motion: camera.position.x+=sin(elapsed*37)*shake
