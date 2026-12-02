class_name YongchangPalace
extends Node3D
signal focused(id: String)
signal interacted(id: String)
const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var body: CharacterBody3D
var camera: Camera3D
var pivot: Node3D
var enabled := false
var look := Vector2.ZERO
var focus_id := ""
var points: Dictionary = {}
var materials: Dictionary = {}
var time := 0.0
var walk_cycle := 0.0
var rain_mesh: MultiMeshInstance3D
var lamps: Array[OmniLight3D] = []
var last_step := 0.0
var rng := RandomNumberGenerator.new()
var stone: StandardMaterial3D
var wood: StandardMaterial3D
var red: StandardMaterial3D
var dark: StandardMaterial3D
var brass: StandardMaterial3D
var paper: StandardMaterial3D
var stair: StandardMaterial3D
var sensitivity := 1.0
var hidden_piece: Node3D
var surrendered_tally: Node3D
var carried_tally: Node3D
var stage_camera: Camera3D
var camera_tween: Tween
var emperor: Node3D
var tang: Node3D
var hands: Node3D
var gesture_actor: Node3D
var gesture_prop: Node3D
var grip: BoneAttachment3D
var gesture_name := ""
var contact_time := 0.0
var collected_piece := false
var attendant: Node3D
var cinematic_speaking := false
var veteran_voice_bound := false
var veteran: StaticBody3D
var veteran_animation: AnimationPlayer

func _ready() -> void:
	rng.seed = 301388
	stone = textured_material("stone", "slate_floor_02", Color("8c989c"), 0.34, 0.45)
	wood = textured_material("wood", "wood_planks_grey", Color("937b5c"), 0.67, 0.70)
	red = textured_material("red", "wood_planks_grey", Color("8c3f2d"), 0.56, 0.65)
	dark = material("tile", Color("242e32"), 0.43)
	dark.vertex_color_use_as_albedo = true
	brass = material("brass", Color("a28b59"), 0.38, 0.65)
	paper = material("paper", Color("cbb890"), 0.92)
	stair = textured_material("steps", "slate_floor_02", Color("a0a29a"), 0.71, 0.65)
	build_light()
	build_court()
	build_colonnades()
	build_hall()
	build_details()
	build_furnishings()
	build_people()
	build_rain()
	build_player()
	points = {
		"veteran": veteran.position + Vector3.UP * 1.36,
		"chess": Vector3(6.6, 1.0, -2),
		"tally": Vector3(-1.15, 1.05, -10.9),
		"chairs": Vector3(3.1, 1.1, -13.2),
		"emperor": Vector3(0, 1.65, -14.6),
		"exit": Vector3(0, 1.4, 12.8)
	}

func build_player() -> void:
	body = CharacterBody3D.new()
	body.name = "TangHe"
	body.position = Vector3(0, 0.1, 9)
	body.floor_snap_length = 0.4
	add_child(body)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.7
	collision.shape = capsule
	collision.position.y = 0.86
	body.add_child(collision)
	pivot = Node3D.new()
	pivot.position.y = 1.67
	body.add_child(pivot)
	camera = Camera3D.new()
	camera.fov = 68
	camera.near = 0.07
	camera.far = 120
	pivot.add_child(camera)
	camera.current = true
	stage_camera = Camera3D.new()
	stage_camera.near = 0.035
	add_child(stage_camera)

func material(id: String, color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	if materials.has(id):
		return materials[id]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	materials[id] = m
	return m

func textured_material(id: String, texture: String, tint: Color, roughness: float, scale_uv: float) -> StandardMaterial3D:
	var m := material(id, tint, roughness)
	m.albedo_texture = load("res://assets/yongchang/materials/" + texture + "_Diffuse.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/yongchang/materials/" + texture + "_nor_gl.jpg")
	m.normal_scale = 0.65
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_uv
	return m

func box(pos: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	add_child(node)
	if solid:
		var wall := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		wall.add_child(collision)
		node.add_child(wall)
	return node

func cylinder(pos: Vector3, radius: float, height: float, mat: Material, top := -1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius if top < 0 else top
	shape.height = height
	shape.radial_segments = 20
	node.mesh = shape
	node.material_override = mat
	node.position = pos
	add_child(node)
	return node

func place_model(scene: PackedScene, pos: Vector3, yaw := 0.0) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = pos
	model.rotation.y = yaw
	add_child(model)
	return model

func kit(id: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var folder: String = {"A":"architecture", "P":"props", "E":"environment", "C":"characters"}[id.left(1)]
	var ext := "glb" if folder == "characters" or id in ["P01","P02","P03","P04","P05","P11"] else "gltf"
	return place_model(load("res://assets/yongchang/models/%s/YC-%s.%s" % [folder,id,ext]),pos,yaw)

func furniture_collision(pos: Vector3, dimensions: Vector3) -> void:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	wall.add_child(collision)
	wall.position = pos
	add_child(wall)

func build_light() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("172a38")
	sky_mat.sky_horizon_color = Color("647c87")
	sky_mat.ground_bottom_color = Color("202b31")
	sky_mat.ground_horizon_color = Color("647c87")
	sky_mat.sky_energy_multiplier = 0.42
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8da7b5")
	environment.ambient_light_energy = 0.48
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("354c59")
	environment.fog_density = 0.006
	environment.fog_sky_affect = 0.6
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-68, -25, 0)
	moon.light_color = Color("b0c6d5")
	moon.light_energy = 0.32
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 45
	add_child(moon)

func build_court() -> void:
	box(Vector3(0, -0.2, -2), Vector3(22, 0.4, 34), stone, true)
	for x in range(-8, 9, 4):
		for z in range(-16, 13, 4):
			var paving := kit("A04", Vector3(x,0.012,z))
			# Flush paving receives shadows; the continuous slab casts below.
			for surface in paving.find_children("*", "MeshInstance3D", true, false):
				surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1,1]:
		for z in range(-15,14,4):
			kit("A05",Vector3(side*10.25,0,z), -side*PI/2)
		furniture_collision(Vector3(side*10.25,2,-1),Vector3(0.35,4,34))
		for x in [5.35,9.35]:
			kit("A05",Vector3(side*x,0,13.8),PI)
	kit("A01",Vector3(0,0,13.8),PI)
	furniture_collision(Vector3(0,2,14),Vector3(22,4,0.42))
	for side in [-1, 1]:
		# Long grey thresholds define the dry circulation route, no invisible walls.
		box(Vector3(side * 7.2, 0.07, -0.6), Vector3(4.9, 0.14, 25), stair, true)
		# Shallow stone aprons let the player cross the raised gallery edge.
		access_ramp(Vector3(side * 4.3, 0, -0.6), 25, 0.55, 0.14, -side * PI / 2)
		box(Vector3(side * 4.75, 0.02, -0.8), Vector3(0.12, 0.025, 24), dark)
	for z in [-7.5, 7.5]:
		box(Vector3(0, 0.04, z), Vector3(9.6, 0.08, 0.3), stair)

func access_ramp(origin: Vector3, width: float, length: float, height: float, yaw := 0.0) -> void:
	var vertices := PackedVector3Array([
		Vector3(-width/2, 0, 0), Vector3(width/2, 0, 0),
		Vector3(-width/2, height, -length), Vector3(width/2, height, -length),
		Vector3(-width/2, 0, -length), Vector3(width/2, 0, -length)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0,2,1,1,2,3,0,4,2,1,3,5,4,5,3,4,3,2]:
		surface.add_vertex(vertices[index])
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = stair
	var ramp := StaticBody3D.new()
	ramp.position = origin
	ramp.rotation.y = yaw
	var collision := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = vertices
	collision.shape = shape
	ramp.add_child(collision)
	ramp.add_child(mesh)
	add_child(ramp)

func pillar(pos: Vector3, height := 3.8) -> void:
	cylinder(pos + Vector3(0, 0.18, 0), 0.36, 0.36, stair)
	cylinder(pos + Vector3(0, height / 2 + 0.25, 0), 0.22, height, red, 0.195)
	cylinder(pos + Vector3(0, 0.42, 0), 0.24, 0.12, wood)
	box(pos + Vector3(0, height + 0.22, 0), Vector3(0.65, 0.2, 0.65), wood)
	# Layered bracket arms give the eaves a readable load-bearing structure.
	for tier in range(3):
		box(pos + Vector3(0, height + 0.35 + tier * 0.16, 0), Vector3(0.7 + tier * 0.22, 0.13, 0.38), red)
		box(pos + Vector3(0, height + 0.43 + tier * 0.16, 0), Vector3(0.35, 0.12, 0.7 + tier * 0.22), wood)
	var collider := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.25
	shape.height = height
	collision.shape = shape
	collision.position = pos + Vector3(0, height / 2, 0)
	collider.add_child(collision)
	add_child(collider)

func roof_point(t: float, z: float, side: int, width: float, depth: float, along_z: bool) -> Vector3:
	# Cover tiles follow the same curved surface as the roof. Continuous geometry
	# closes the old gaps that let daylight stripe the interior.
	var y := 1.2 * pow(1.0 - t, 1.7) + 0.20 * pow(t, 8)
	y += 0.18 * pow(absf(z) / (depth * 0.5), 12) * pow(t, 5)
	var v := Vector3(side * t * width * 0.5, y, z)
	return Vector3(v.z, v.y, v.x) if along_z else v

func roof(center: Vector3, width: float, depth: float, along_z := false) -> void:
	var tile_count := int(depth / 0.19)
	var strips := 20
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		for row in range(tile_count):
			for segment in range(strips):
				var points_local: Array[Vector3] = []
				for t in [float(segment) / strips, float(segment + 1) / strips]:
					for fraction in [0.0, 0.5, 1.0]:
						var z: float = -depth / 2 + (row + fraction) * depth / tile_count
						var v := roof_point(t, z, side, width, depth, along_z)
						v.y += 0.042 * sin(fraction * PI)
						points_local.append(v)
				var shade := rng.randf_range(0.82, 1.16)
				for index in [0,1,3,3,1,4,1,2,4,4,2,5]:
					surface.set_color(Color(shade,shade,shade))
					surface.add_vertex(points_local[index])
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	var roof_mat := dark.duplicate() as StandardMaterial3D
	roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = roof_mat
	node.position = center
	add_child(node)
	# Solid dark soffit, inset rafters and eave fascia provide depth from below.
	var ceiling_size := Vector3(width - 0.5, 0.12, depth - 0.4)
	if along_z:
		ceiling_size = Vector3(ceiling_size.z, ceiling_size.y, ceiling_size.x)
	box(center + Vector3(0,0.07,0), ceiling_size, wood)
	for side in [-1, 1]:
		var beams: Array[MeshInstance3D] = []
		var rafters: Array[MeshInstance3D] = []
		for t in [0.0, 0.45, 1.0]:
			var pa := center + roof_point(t, -depth/2, side, width, depth, along_z)
			var pb := center + roof_point(t, depth/2, side, width, depth, along_z)
			var beam := cylinder((pa+pb)/2, 0.055 if t > 0 else 0.115, pa.distance_to(pb), dark)
			beam.quaternion = Quaternion(Vector3.UP, (pb-pa).normalized())
			beams.append(beam)
		for row in range(0, tile_count, 4):
			var z := -depth/2 + row * depth/tile_count
			var a := center + roof_point(0.78,z,side,width,depth,along_z) - Vector3(0,0.13,0)
			var b := center + roof_point(1,z,side,width,depth,along_z) - Vector3(0,0.13,0)
			var rafter := cylinder((a+b)/2, 0.035, a.distance_to(b), wood)
			rafter.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
			rafters.append(rafter)
		merge_static_parts(beams)
		merge_static_parts(rafters)

# Parts in each architectural group share a parent, a material and a static pose.
# Parts in each architectural group share a parent, a material and a static pose.
func merge_static_parts(parts: Array[MeshInstance3D]) -> void:
	var surface := SurfaceTool.new()
	for part in parts:
		surface.append_from(part.mesh, 0, part.transform)
	var batch := MeshInstance3D.new()
	batch.mesh = surface.commit()
	batch.material_override = parts[0].material_override
	parts[0].get_parent().add_child(batch)
	for part in parts:
		part.free()

func lattice(pos: Vector3, width: float, height: float, along_z := false) -> void:
	var frame := Node3D.new()
	frame.position = pos
	if along_z:
		frame.rotation.y = PI / 2
	add_child(frame)
	var pale := material("window", Color("5c5746"), 0.95)
	pale.emission_enabled = true
	pale.emission = Color("a06e35")
	pale.emission_energy_multiplier = 0.22
	var backing := box(Vector3.ZERO, Vector3(width, height, 0.035), pale)
	backing.reparent(frame, false)
	var bars: Array[MeshInstance3D] = []
	for x in [-width / 2, width / 2]:
		var beam := box(Vector3(x, 0, -0.04), Vector3(0.10, height + 0.15, 0.09), wood)
		beam.reparent(frame, false)
		bars.append(beam)
	for y in [-height / 2, height / 2]:
		var beam := box(Vector3(0, y, -0.04), Vector3(width + 0.1, 0.10, 0.09), wood)
		beam.reparent(frame, false)
		bars.append(beam)
	var count := int(width / 0.25)
	for i in range(1, count):
		var beam := box(Vector3(-width / 2 + i * width / count, 0, -0.07), Vector3(0.035, height, 0.05), wood)
		beam.reparent(frame, false)
		bars.append(beam)
	for i in range(1, int(height / 0.30)):
		var beam := box(Vector3(0, -height / 2 + i * 0.30, -0.075), Vector3(width, 0.035, 0.05), wood)
		beam.reparent(frame, false)
		bars.append(beam)
	merge_static_parts(bars)

func build_colonnades() -> void:
	for side in [-1, 1]:
		for z in range(-9,12,4):
			kit("A02",Vector3(side*5.2,0.14,z), PI/2)
			furniture_collision(Vector3(side*5.2,1.8,z),Vector3(0.38,3.6,0.38))
			kit("A03",Vector3(side*7.55,3.98,z), PI/2)
		for z in [-6.8, 3.2, 10.2]:
			lantern(Vector3(side * 5.4, 3.35, z))

func build_hall() -> void:
	box(Vector3(0, 0.12, -13), Vector3(19, 0.24, 9), wood, true)
	# A gentle, invisible access ramp avoids a first-person controller snagging on steps.
	var ramp := StaticBody3D.new()
	var ramp_shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = PackedVector3Array([Vector3(-2.4,0,-7.3),Vector3(2.4,0,-7.3),Vector3(-2.4,0.25,-8.6),Vector3(2.4,0.25,-8.6),Vector3(-2.4,-0.1,-8.6),Vector3(2.4,-0.1,-8.6)])
	ramp_shape.shape = convex
	ramp.add_child(ramp_shape)
	add_child(ramp)
	kit("A07",Vector3(0,-0.018,-7.94))
	for z in [-8.52,-17.1]:
		for x in [-6.1,0.0,6.1]:
			kit("A06",Vector3(x,0.24,z))
			for side in [-1,1]:
				furniture_collision(Vector3(x+side*1.97,2.1,z),Vector3(0.32,4.2,0.32))
	box(Vector3(0, 2.6, -17.8), Vector3(19, 5, 0.4), red, true)
	roof(Vector3(0, 4.95, -13), 11.7, 20.5, true)
	for side in [-1, 1]:
		for x in [4.9, 7.0]:
			lattice(Vector3(side * x, 2.3, -8.55), 1.9, 2.7)
		box(Vector3(side * 9.2, 2.5, -13), Vector3(0.3, 5, 9), wood, true)
		lantern(Vector3(side * 3.5, 3.6, -9))
	# An intimate audience table, with two chairs at different distances from it.
	place_model(preload("res://assets/yongchang/models/props/YC-P04.glb"), Vector3(0, 0.24, -13.5))
	furniture_collision(Vector3(0, 0.7, -13.5), Vector3(3.3, 0.9, 1.2))
	box(Vector3(0.35, 1.16, -13.45), Vector3(0.72, 0.025, 0.4), paper)
	box(Vector3(0.8, 1.18, -13.6), Vector3(0.18, 0.04, 0.13), dark)
	var brush := cylinder(Vector3(0.1, 1.18, -13.3), 0.012, 0.43, brass)
	brush.rotation.z = PI / 2
	surrendered_tally = place_model(preload("res://assets/yongchang/models/props/YC-P01.glb"), Vector3(-0.7,1.14,-13.3), -0.24)
	surrendered_tally.visible = false
	place_model(preload("res://assets/yongchang/models/props/YC-P05.glb"), Vector3(0, 0.24, -15))
	place_model(preload("res://assets/yongchang/models/props/YC-P05.glb"), Vector3(3.1, 0.24, -13.4), -0.24)
	# Folded cloak identifies the empty chair; the audience is staged in close-ups.
	box(Vector3(3.1, 0.7, -13.4), Vector3(0.44, 0.06, 0.35), material("cloak", Color("3a4c4c"))).rotation.y = -0.24
	kit("P06",Vector3(0,0.24,-16.5))
	var warm := OmniLight3D.new()
	warm.position = Vector3(-1.4, 3, -13.0)
	warm.light_color = Color("ffca87")
	warm.light_energy = 0.8
	warm.omni_attenuation = 0.6
	warm.omni_range = 7
	add_child(warm)
	box(Vector3(-1.2, 0.73, -10.9), Vector3(0.8, 0.10, 0.5), wood, true)
	for x in [-1.5, -0.9]:
		box(Vector3(x, 0.44, -10.9), Vector3(0.08, 0.6, 0.35), wood)
	carried_tally = place_model(preload("res://assets/yongchang/models/props/YC-P01.glb"), Vector3(-1.2,0.78,-10.9), 0.25)

func build_people() -> void:
	emperor = place_model(preload("res://assets/yongchang/models/characters/YC-C03.glb"), Vector3(0,0.24,-14.82))
	furniture_collision(Vector3(0,0.91,-14.99), Vector3(0.54,1.30,0.57))
	motion(emperor,"Sit",true)
	tang = place_model(preload("res://assets/yongchang/models/characters/YC-C01.glb"), Vector3.ZERO,PI)
	hands = place_model(preload("res://assets/yongchang/models/characters/YC-C02.glb"), Vector3.ZERO,PI)
	tang.hide()
	hands.hide()
	veteran = preload("res://scenes/yongchang/veteran.tscn").instantiate()
	veteran.position = Vector3(-6.55, 0.14, 7.18)
	veteran.rotation.y = 0.42
	add_child(veteran)
	veteran_animation = veteran.find_child("AnimationPlayer", true, false)
	veteran_animation.get_animation("Wait").loop_mode = Animation.LOOP_LINEAR
	veteran_animation.playback_default_blend_time = 0.14
	veteran_animation.play("Wait")
	attendant = place_model(preload("res://assets/yongchang/models/characters/YC-C05.glb"), Vector3(4.53,0.24,-15.68),-0.45)
	motion(attendant,"Wait",true)
	var silk := material("silk", Color(0.64, 0.56, 0.39, 0.78))
	silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box(Vector3(4.9, 1.63, -15.98), Vector3(1.38, 2.8, 0.025), silk)
	for x in [4.16,5.64]:
		box(Vector3(x,1.65,-15.93),Vector3(0.07,2.9,0.08),wood)
	box(Vector3(4.9,3.1,-15.93),Vector3(1.55,0.1,0.1),wood)
	attendant.visible = false

func motion(actor: Node3D, clip: String, repeat := false) -> AnimationPlayer:
	var player: AnimationPlayer = actor.find_child("AnimationPlayer",true,false)
	if repeat:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(clip)
	player.advance(0)
	return player

func start_gesture(pickup: bool) -> void:
	clear_gesture()
	gesture_actor = hands if pickup else tang
	gesture_prop = hidden_piece.duplicate() as Node3D if pickup else surrendered_tally
	if pickup:
		add_child(gesture_prop)
	gesture_name = "PickUp" if pickup else "Present"
	var player := motion(gesture_actor,gesture_name)
	contact_time = player.current_animation_length * 0.46
	var skeleton: Skeleton3D = gesture_actor.find_children("*","Skeleton3D",true,false)[0]
	grip = BoneAttachment3D.new()
	skeleton.add_child(grip)
	grip.bone_name = "finger3-3.R"
	player.seek(contact_time,true)
	player.advance(0)
	var joint := skeleton.get_bone_global_pose(skeleton.find_bone(grip.bone_name))
	gesture_actor.position += gesture_prop.global_position - skeleton.to_global(joint.origin)
	if not pickup:
		gesture_actor.position.y = 0.24
	player.seek(0,true)
	gesture_actor.show()
	if not pickup:
		gesture_prop.reparent(grip,false)
		gesture_prop.position = Vector3.ZERO
		gesture_prop.rotation = Vector3(0,0,PI/2)
	else:
		gesture_prop.show()

func update_gesture() -> void:
	if not gesture_actor:
		return
	var player: AnimationPlayer = gesture_actor.find_child("AnimationPlayer",true,false)
	if not player.is_playing():
		clear_gesture()
		return
	if player.current_animation_position < contact_time:
		return
	if gesture_name == "PickUp" and gesture_prop.get_parent() != grip:
		gesture_prop.reparent(grip,true)
	elif gesture_name == "Present" and gesture_prop.get_parent() == grip:
		reset_prop()

func reset_prop() -> void:
	if gesture_prop.get_parent() != self:
		gesture_prop.reparent(self,false)
	if gesture_prop == hidden_piece:
		gesture_prop.position = Vector3(6.58,0.629,-1.99)
		gesture_prop.rotation = Vector3(0,0.26,0)
	else:
		gesture_prop.position = Vector3(-0.7,1.14,-13.3)
		gesture_prop.rotation = Vector3(0,-0.24,0)

func clear_gesture() -> void:
	if not gesture_actor:
		return
	if gesture_name == "PickUp":
		gesture_prop.hide()
		gesture_prop.queue_free()
	else:
		reset_prop()
	gesture_actor.hide()
	grip.queue_free()
	gesture_actor = null
	gesture_prop = null

func vessel(pos: Vector3, scale_m: float, mat: Material, profile: Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()-1):
		for i in range(32):
			var vertices: Array[Vector3] = []
			for pair in [[row,i],[row+1,i],[row+1,i+1],[row,i+1]]:
				var p: Vector2 = profile[pair[0]]
				var angle: float = pair[1] * TAU / 32
				vertices.append(Vector3(cos(angle)*p.x,p.y,sin(angle)*p.x)*scale_m)
			for n in [0,2,1,0,3,2]:
				surface.add_vertex(vertices[n])
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.material_override = mat
	node.position = pos
	add_child(node)

func build_furnishings() -> void:
	var lacquer := material("lacquer", Color("341f16"), 0.30)

	# A muted woven mat keeps the intimate furniture group distinct from the hall.
	var rug := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
void fragment(){ vec2 p=UV; float e=min(min(p.x,1.0-p.x),min(p.y,1.0-p.y));
 float border=step(0.035,e)*(1.0-step(0.065,e));
 vec3 c=mix(vec3(0.19,0.095,0.073),vec3(0.42,0.31,0.17),border);
 float weave=sin(p.x*1300.0)*sin(p.y*1800.0)*0.03;
 ALBEDO=c+weave; ROUGHNESS=1.0; }"""
	rug.shader = shader
	var carpet := MeshInstance3D.new()
	var carpet_plane := PlaneMesh.new()
	carpet_plane.size = Vector2(6.5,4.4)
	carpet.mesh = carpet_plane
	carpet.material_override = rug
	carpet.position = Vector3(0.6,0.26,-13.9)
	add_child(carpet)
	for x in [-6,-2,2,6]:
		box(Vector3(x,4.50,-13),Vector3(0.16,0.16,8.4),lacquer)
	for z in [-10,-12,-14,-16]:
		box(Vector3(0,4.50,z),Vector3(17,0.16,0.16),lacquer)
	kit("P09",Vector3(0.65,1.16,-13.52))
	for side in [-1,1]:
		kit("P11-cabinet",Vector3(side*6.4,0.24,-16.8))
		furniture_collision(Vector3(side*6.4,0.85,-16.8),Vector3(1.4,1.24,0.6))
		lantern(Vector3(side*2.6,2.2,-14.6))
		var lamp_base := cylinder(Vector3(side*2.6,0.48,-14.6),0.25,0.42,lacquer,0.14)
		lamp_base.name="ReadingLampBase"
		cylinder(Vector3(side*2.6,1.2,-14.6),0.045,1.3,lacquer)
	# Focused lighting on faces and the tabletop, without flattening the courtyard.
	var key := OmniLight3D.new()
	key.position=Vector3(-1.4,2.5,-13.0)
	key.light_color=Color("ffe5c6")
	key.light_energy=1.25
	key.shadow_enabled=true
	key.omni_range=6
	key.omni_attenuation=0.55
	add_child(key)

func chair(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var pieces := [
		[Vector3(0, 0.60, 0), Vector3(0.85, 0.12, 0.75)],
		[Vector3(0, 1.32, -0.33), Vector3(0.85, 0.12, 0.12)],
		[Vector3(0, 1.0, -0.32), Vector3(0.28, 0.65, 0.07)]
	]
	for side in [-1, 1]:
		pieces.append([Vector3(side * 0.35, 0.66, -0.29), Vector3(0.09, 1.32, 0.09)])
		pieces.append([Vector3(side * 0.35, 0.30, 0.28), Vector3(0.09, 0.6, 0.09)])
		pieces.append([Vector3(side * 0.37, 0.95, 0), Vector3(0.09, 0.08, 0.68)])
	for piece in pieces:
		var node := box(piece[0], piece[1], wood)
		node.reparent(root, false)

func lantern(pos: Vector3) -> void:
	kit("P10",pos - Vector3.UP*0.24)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, -0.3, 0)
	light.light_color = Color("ffbd71")
	light.light_energy = 1.7
	light.omni_range = 5.5
	add_child(light)
	lamps.append(light)

func build_details() -> void:
	# The veteran carries the bundle beside this bench.
	place_model(preload("res://assets/yongchang/models/props/YC-P11.glb"), Vector3(-6.7,0.14,6))
	furniture_collision(Vector3(-6.7,0.35,6), Vector3(1.30,0.42,0.55))
	cylinder(Vector3(-6.6, 0.60, 6), 0.08, 0.09, dark)
	kit("P07", Vector3(-7.58,0.14,5.7)).rotation.z = -0.12
	# Hidden box is placed off the main route. The glint is physical, not a quest beam.
	box(Vector3(6.6, 0.55, -2), Vector3(1.05, 0.1, 0.6), wood, true)
	for x in [6.2, 7.0]:
		box(Vector3(x, 0.25, -2), Vector3(0.08, 0.6, 0.45), wood)
	place_model(preload("res://assets/yongchang/models/props/YC-P03.glb"), Vector3(6.6,0.60,-2))
	hidden_piece = place_model(preload("res://assets/yongchang/models/props/YC-P02.glb"), Vector3(6.58,0.629,-1.99), 0.26)
	# An old plum: the silhouette is branchwork, with sparse buds, rather than
	# a collection of opaque spheres. It also preserves the courtyard sightline.
	box(Vector3(3.4, 0.16, 3.7), Vector3(1.8, 0.32, 2), stair, true)
	box(Vector3(3.4, 0.33, 3.7), Vector3(1.55, 0.04, 1.75), material("earth", Color("252c27")))
	kit("E01",Vector3(3.4,0.35,3.7))
	kit("E05",Vector3(-3.7,0.035,4.9))
	for x in [-7,0,7]:
		kit("E03",Vector3(x,0,-22))
	build_weather_details()

func grow_branch(origin: Vector3, direction: Vector3, length_m: float, radius: float, level: int) -> void:
	var end := origin + direction * length_m
	branch(origin, end, radius)
	if level <= 0:
		return
	for i in range(3 if level > 2 else 2):
		var angle := rng.randf_range(-PI,PI)
		var next := (direction*0.55 + Vector3(cos(angle)*0.8,0.25,sin(angle)*0.8)).normalized()
		grow_branch(origin.lerp(end,rng.randf_range(0.65,1.0)),next,length_m*rng.randf_range(0.48,0.69),radius*0.52,level-1)

func build_weather_details() -> void:
	# Low inset drainage channels, paving borders and wet wall bases.
	for side in [-1, 1]:
		box(Vector3(side*4.62,0.047,1),Vector3(0.18,0.018,22.5),dark)
		var grate: Array[MeshInstance3D] = []
		for z in range(-10,13):
			grate.append(box(Vector3(side*4.62,0.06,z),Vector3(0.20,0.025,0.025),stair))
		merge_static_parts(grate)
		var bases: Array[MeshInstance3D] = []
		for z in [-7.0,-3.0,1.0,5.0,9.0]:
			bases.append(box(Vector3(side*10.19,0.65,z),Vector3(0.04,0.7,3.8),stone))
		merge_static_parts(bases)
	# A quiet round moon gate on the far wall, framed as recessed stonework.
	var plaque := Label3D.new()
	plaque.text = "慎  终  如  始"
	plaque.font = FONT
	plaque.font_size = 64
	plaque.pixel_size = 0.005
	plaque.position = Vector3(0,4.23,-8.27)
	plaque.modulate = Color("b9a57b")
	box(Vector3(0,4.25,-8.35),Vector3(3.5,0.7,0.09),wood)
	add_child(plaque)
	# Soft lantern pools are reflection suggestions, not sharply edged discs.
	var pool_mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded,blend_add,depth_draw_never,cull_disabled; void fragment(){float d=length((UV-0.5)*2.0); float a=pow(max(0.0,1.0-d),3.0); ALBEDO=vec3(0.8,0.38,0.12); ALPHA=a*0.07;}"
	pool_mat.shader = shader
	for lamp in lamps:
		var pool := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.6,3.9)
		pool.mesh = plane
		pool.position = Vector3(lamp.position.x,0.17,lamp.position.z)
		pool.material_override = pool_mat
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)

func branch(from: Vector3, to: Vector3, radius: float) -> void:
	var node := cylinder((from + to) / 2, radius, from.distance_to(to), wood, radius * 0.5)
	var direction := (to - from).normalized()
	node.quaternion = Quaternion(Vector3.UP, direction)

func build_rain() -> void:
	rain_mesh = MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var drop := BoxMesh.new()
	drop.size = Vector3(0.009, 0.19, 0.009)
	multi.mesh = drop
	multi.instance_count = 750
	for i in range(multi.instance_count):
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.FORWARD, -0.11), Vector3(rng.randf_range(-4.7, 4.7), rng.randf_range(0, 8), rng.randf_range(-7.5, 12))))
	rain_mesh.multimesh = multi
	var rain := material("rain", Color(0.65, 0.78, 0.84, 0.20))
	rain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mesh.material_override = rain
	rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain_mesh)

func _process(delta: float) -> void:
	time += delta
	update_gesture()
	if rain_mesh:
		var multi := rain_mesh.multimesh
		for i in range(multi.instance_count):
			var transform := multi.get_instance_transform(i)
			transform.origin.y -= delta * 8
			if transform.origin.y < 0.05:
				transform.origin.y += 8
			multi.set_instance_transform(i, transform)
	for i in range(lamps.size()):
		lamps[i].light_energy = 1.65 + sin(time * 2.1 + i) * 0.045

func _update_focus() -> void:
	# Resolve interaction after movement and camera rotation, in the physics tick.
	# Rendering can be slower than physics; a render-frame query leaves stale targets.
	if not enabled:
		return
	var next_focus := ""
	var best := 0.0
	for id: String in points:
		var point: Vector3 = points[id]
		var offset := point - camera.global_position
		var reach := 3.2 if id in ["emperor", "lead", "exit"] else 2.25
		if offset.length() > reach:
			continue
		var dot := (-camera.global_basis.z).dot(offset.normalized())
		if dot > 0.80 and dot > best:
			var query := PhysicsRayQueryParameters3D.create(camera.global_position, point)
			query.exclude = [body.get_rid()]
			if id == "veteran":
				query.exclude = [body.get_rid(), veteran.get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and camera.global_position.distance_to(hit.position) < offset.length() - 0.3:
				continue
			best = dot
			next_focus = id
	if focus_id != next_focus:
		focus_id = next_focus
		focused.emit(focus_id)

func _physics_process(delta: float) -> void:
	if not body:
		return
	var movement := Vector2.ZERO
	if enabled:
		# Separate looking from walking so the entire exploration is keyboard usable.
		look.x += (float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT)))*delta*1.35*sensitivity
		look.y = clampf(look.y+(float(Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_DOWN)))*delta, -1.0,1.0)
		body.rotation.y=look.x
		pivot.rotation.x=look.y
		movement.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		movement.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		movement = movement.normalized()
	var direction := body.basis * Vector3(movement.x, 0, movement.y)
	body.velocity.x = move_toward(body.velocity.x, direction.x * 2.7, delta * 12)
	body.velocity.z = move_toward(body.velocity.z, direction.z * 2.7, delta * 12)
	if not body.is_on_floor():
		body.velocity.y -= delta * 15
	else:
		body.velocity.y = -0.1
	body.move_and_slide()
	if movement.length() > 0:
		walk_cycle += delta * 6
	pivot.position.y = lerpf(pivot.position.y, 1.67 + sin(walk_cycle) * 0.012 * movement.length(), delta * 8)
	_update_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look.x -= event.relative.x * 0.0022 * sensitivity
		look.y = clampf(look.y - event.relative.y * 0.0022 * sensitivity, -1.0, 1.0)
		body.rotation.y = look.x
		pivot.rotation.x = look.y
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and not focus_id.is_empty():
		interacted.emit(focus_id)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not focus_id.is_empty():
		interacted.emit(focus_id)

func set_active(value: bool) -> void:
	enabled = value
	if value and veteran_animation and veteran_animation.current_animation != "Wait":
		veteran_animation.clear_queue()
		veteran_animation.play("Wait")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE
	if not value:
		if body:
			body.velocity.x = 0
			body.velocity.z = 0
		focus_id = ""
		focused.emit("")

func restore(pos: Vector3, angles: Vector2) -> void:
	body.position = pos
	body.velocity = Vector3.ZERO
	look = angles
	body.rotation.y = angles.x
	pivot.rotation.x = angles.y

func hide_chess() -> void:
	collected_piece = true
	if hidden_piece:
		hidden_piece.visible = false

func set_consequence(decision: String) -> void:
	if surrendered_tally:
		surrendered_tally.visible = decision == "surrender"
	if carried_tally:
		carried_tally.visible = decision.is_empty()
	if attendant:
		attendant.visible = decision == "petition_before_surrender"

func play_veteran_dialogue(decision := "", follow_voice := false) -> void:
	veteran_voice_bound = decision.is_empty() and follow_voice
	veteran_animation.clear_queue()
	veteran_animation.get_animation("Speak").loop_mode = Animation.LOOP_LINEAR if veteran_voice_bound else Animation.LOOP_NONE
	if decision.is_empty():
		veteran_animation.play("Speak" if follow_voice else "Wait")
	else:
		veteran_animation.play("LookDown" if decision == "surrender" else "GlanceAside")
		veteran_animation.queue("Speak")
		veteran_animation.queue("Wait")

func finish_veteran_speech() -> void:
	if not veteran_voice_bound:
		return
	veteran_voice_bound = false
	veteran_animation.get_animation("Speak").loop_mode = Animation.LOOP_NONE
	veteran_animation.clear_queue()
	veteran_animation.play("Tighten",0.15)
	veteran_animation.queue("Wait")

func present(id: String, animate := true) -> void:
	match id:
		"emperor": motion(emperor,"SpeakSeated",true)
		"surrender":
			var receive := motion(emperor,"Receive")
			receive.queue("Sit")
			start_gesture(false)
		_: motion(emperor,"Sit",true)
	var shots := {
		"emperor": [Vector3(-0.24,1.47,-13.64),Vector3(0,1.31,-14.86),31.5,0.29],
		"veteran": [veteran.to_global(Vector3(0.30,1.50,1.72)),veteran.to_global(Vector3(0.02,1.12,0.05)),42.0,0.0],
		"chess": [Vector3(6.81,1.09,-1.65),Vector3(6.59,0.65,-1.98),36.0,0.14],
		"tally": [Vector3(-1.02,1.02,-10.43),Vector3(-1.2,0.81,-10.9),32.0,0.13],
		"chairs": [Vector3(2.6,1.9,-11.4),Vector3(3.1,1.15,-13.4),46.0,0.66],
		"surrender": [Vector3(0.67,1.58,-12.37),Vector3(-0.62,1.24,-13.26),41.0,0.38],
		"response": [Vector3(0.24,1.47,-13.48),Vector3(0,1.31,-14.86),34.0,0.10],
		"petition_before_surrender": [Vector3(0.24,1.47,-13.48),Vector3(0,1.31,-14.86),34.0,0.29]
	}
	var shot: Array = shots.get(id,shots.emperor)
	if camera_tween:
		camera_tween.kill()
	# The player transform is never changed by an inspection or a dialogue shot.
	stage_camera.position=shot[0]
	stage_camera.look_at(shot[1])
	var centre: Vector3 = shot[1]-stage_camera.basis.x*shot[3]
	stage_camera.look_at(centre)
	stage_camera.fov=shot[2]+(3.0 if animate else 0.0)
	stage_camera.current=true
	if animate:
		camera_tween=create_tween()
		camera_tween.tween_property(stage_camera,"fov",shot[2],0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func end_presentation() -> void:
	veteran_voice_bound = false
	if veteran_animation:
		veteran_animation.get_animation("Speak").loop_mode = Animation.LOOP_NONE
		veteran_animation.clear_queue()
		veteran_animation.play("Wait",0.15)
	clear_gesture()
	if camera_tween:
		camera_tween.kill()
	if camera:
		camera.current=true

func begin_cinematic(id: String) -> void:
	set_active(false)
	end_presentation()
	cinematic_speaking = false
	if id == "surrender":
		present("surrender", false)
	else:
		motion(emperor, "Sit", true)
	cinematic_frame(id, 0.0)

func cinematic_frame(id: String, seconds: float) -> void:
	var progress := clampf(seconds / (8.0 if id == "arrival" else 12.0), 0, 1)
	var eased := progress * progress * (3.0 - 2.0 * progress)
	if id == "arrival":
		# End at the player's actual view, without moving their saved transform.
		stage_camera.global_transform = camera.global_transform
		stage_camera.global_position += Vector3(0, 0.08, 3.0) * (1.0 - eased)
		stage_camera.fov = camera.fov
	else:
		var petition := id == "petition_before_surrender"
		# Keep the same emperor, set, light and eyeline in both responses.
		var start := Vector3(0.38, 1.49, -13.05) if petition else Vector3(0.67, 1.58, -12.37)
		var end := Vector3(0.24, 1.47, -13.48)
		stage_camera.position = start.lerp(end, eased)
		var target := Vector3(0, 1.31, -14.86)
		stage_camera.look_at(target)
		stage_camera.look_at(target - stage_camera.basis.x * 0.10)
		stage_camera.fov = lerpf(36.0 if petition else 41.0, 34.0, eased)
		if not cinematic_speaking and seconds >= (6.0 if petition else 5.0):
			cinematic_speaking = true
			motion(emperor, "SpeakSeated")
			emperor.find_child("AnimationPlayer", true, false).queue("Sit")
	stage_camera.current = true

func sync_state(inventory: Array, decision: String) -> void:
	clear_gesture()
	collected_piece = inventory.has("old_chess_piece")
	if hidden_piece:
		hidden_piece.visible = not inventory.has("old_chess_piece")
	set_consequence(decision)
