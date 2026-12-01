class_name TangheWorld
extends Node3D
## Procedural 3D scene with WASD locomotion and proximity-triggered interactions.
## Adapted from palace_world.gd (QIN.EXE, MIT) — see docs/ASSETS.md.
## Reports proximity; never touches campaign state.

signal approached(id: String)

const SPEED := 4.0
const CAM_DIST := 7.5

var player: CharacterBody3D
var actor: Node3D
var camera: Camera3D
var geometry: Node3D
var markers: Node3D
var points: Array = []
var triggered: Dictionary = {}
var labels: Dictionary = {}
var input_enabled := false
var yaw := 0.0
var pitch := 0.42
var elapsed := 0.0
var shake := 0.0
var material_cache: Dictionary = {}

func _ready() -> void:
	geometry = Node3D.new()
	add_child(geometry)
	markers = Node3D.new()
	add_child(markers)
	player = CharacterBody3D.new()
	add_child(player)
	var cap_col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cap_col.shape = cap
	cap_col.position.y = 0.9
	player.add_child(cap_col)
	actor = _person(player, Vector3.ZERO, Color("273b53"))
	camera = Camera3D.new()
	camera.fov = 56
	camera.far = 120
	add_child(camera)
	camera.make_current()

# ── material helpers ──────────────────────────────────────────────────────────

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.82) -> StandardMaterial3D:
	var key := str(color) + str(metallic) + str(roughness)
	if material_cache.has(key):
		return material_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	material_cache[key] = m
	return m

func _mesh(parent: Node3D, shape: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid: bool = false) -> MeshInstance3D:
	var s := BoxMesh.new()
	s.size = size
	var mi := _mesh(parent, s, pos, mat)
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		parent.add_child(body)
		var col := CollisionShape3D.new()
		var cs := BoxShape3D.new()
		cs.size = size
		col.shape = cs
		body.add_child(col)
	return mi

func _cyl(parent: Node3D, pos: Vector3, r0: float, r1: float, h: float, mat: Material, seg: int = 10) -> void:
	var s := CylinderMesh.new()
	s.bottom_radius = r0
	s.top_radius = r1
	s.height = h
	s.radial_segments = seg
	_mesh(parent, s, pos, mat)

func _person(parent: Node3D, pos: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_cyl(root, Vector3(0, 0.65, 0), 0.32, 0.23, 1.15, _mat(color))
	_box(root, Vector3(0, 1.11, 0), Vector3(0.7, 0.17, 0.32), _mat(color))
	_cyl(root, Vector3(0, 1.49, 0), 0.19, 0.17, 0.35, _mat(Color("b48d6e")))
	_box(root, Vector3(0, 1.73, 0), Vector3(0.44, 0.18, 0.4), _mat(Color("24252d")))
	return root

func _lantern(pos: Vector3) -> void:
	var glow := _mat(Color("df9c44"))
	glow.emission_enabled = true
	glow.emission = Color("e0923b")
	glow.emission_energy_multiplier = 1.3
	_box(geometry, pos, Vector3(0.32, 0.5, 0.32), glow)
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = Color("ffc881")
	lamp.light_energy = 1.4
	lamp.omni_range = 5
	geometry.add_child(lamp)

# ── world builder ─────────────────────────────────────────────────────────────

func build(act: Dictionary, campaign: TangheCampaign) -> void:
	for g in [geometry, markers]:
		for c in g.get_children():
			g.remove_child(c)
			c.queue_free()
	triggered.clear()
	labels.clear()
	points = act["interactions"]
	yaw = 0.0
	pitch = 0.42
	player.position = Vector3(0, 0.05, 7)
	player.velocity = Vector3.ZERO

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(act["background"])
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(act["light"])
	e.ambient_light_energy = 0.55
	env.environment = e
	geometry.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -30, 0)
	sun.light_color = Color(act["light"])
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	geometry.add_child(sun)

	var stone := _mat(Color(act["ground"]))
	var wood  := _mat(Color("4f3030"))
	var dark  := _mat(Color("29313b"))
	_box(geometry, Vector3(0, -0.2, 0), Vector3(23, 0.4, 29), stone, true)
	for side in [-1, 1]:
		_box(geometry, Vector3(side * 11.5, 1, 0), Vector3(0.4, 2, 29), stone, true)
		_box(geometry, Vector3(0, 1, side * 14.5), Vector3(23, 2, 0.4), stone, true)

	match act.get("world", "palace"):
		"palace", "temple":
			for side in [-1, 1]:
				for z in [-10, -5, 0, 5, 10]:
					_cyl(geometry, Vector3(side * 7.6, 2.2, z), 0.28, 0.25, 4.4, wood)
					_box(geometry, Vector3(side * 7.6, 0.2, z), Vector3(0.8, 0.4, 0.8), stone, true)
					_box(geometry, Vector3(0, 4.6, z), Vector3(16, 0.22, 0.35), wood)
					if z in [-5, 5]:
						_lantern(Vector3(side * 7.1, 2.3, z))
			_box(geometry, Vector3(0, 2.5, -12), Vector3(16, 5, 0.6), wood, true)
			_box(geometry, Vector3(0, 2.0, -11.65), Vector3(3.6, 4, 0.15), dark)
			_box(geometry, Vector3(0, 0.02, 0), Vector3(2.2, 0.03, 23), _mat(Color("653b36")))
		"road":
			for side in [-1, 1]:
				for z in [-11, -5, 1, 7]:
					_cyl(geometry, Vector3(side * 9, 1.6, z), 0.18, 0.12, 3.2, wood)
					_cyl(geometry, Vector3(side * 9, 3.7, z), 1.5, 0.1, 3, _mat(Color("455b4f")))
			for x in [-1, 1]:
				_box(geometry, Vector3(x, 0.17, -1), Vector3(0.4, 0.3, 1.5), wood)
			_lantern(Vector3(0, 0.5, -1))
		"village":
			_cyl(geometry, Vector3(-4, 0.4, -1), 0.9, 0.9, 0.8, stone)
			_cyl(geometry, Vector3(-4, 0.81, -1), 0.62, 0.62, 0.04, dark)
			for side in [-1, 1]:
				_box(geometry, Vector3(side * 8, 1.4, -10), Vector3(5, 2.8, 4), _mat(Color("b09e7e")), true)
				var roof := _box(geometry, Vector3(side * 8, 3.1, -10), Vector3(5.8, 0.35, 5), dark)
				roof.rotation_degrees.z = side * 8
		"wall":
			for x in range(-11, 12, 2):
				_box(geometry, Vector3(x, 1.35, -12), Vector3(0.9, 0.7, 0.8), stone)
			for x in [-8, 0, 8]:
				_box(geometry, Vector3(x, 1.1, -5), Vector3(0.12, 2.2, 0.12), wood)
				_lantern(Vector3(x, 2.3, -5))
			_box(geometry, Vector3(0, -2, -38), Vector3(100, 0.2, 40), _mat(Color("162739")))
			for x in [-18, -8, 12, 22]:
				_box(geometry, Vector3(x, -0.8, -30), Vector3(3, 0.7, 1.2), dark)

	# Interaction markers and NPC figures
	for point in points:
		if point.has("requires_memory") and point["requires_memory"] not in campaign.state["memories"]:
			continue
		var pd: Array = point["position"]
		var p3 := Vector3(pd[0], 0, pd[2])
		var is_item: bool = point["kind"] in ["clue", "memory"]
		if is_item:
			_box(markers, p3 + Vector3(0, 0.35, 0), Vector3(0.5, 0.12, 0.35), _mat(Color("ccae6b")))
		else:
			_person(markers, p3, Color("735c4b") if point["kind"] == "npc" else Color("794247"))
		var lbl := Label3D.new()
		lbl.font = load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
		lbl.text = point["label"]
		lbl.font_size = 44
		lbl.pixel_size = 0.005
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = false
		lbl.position = p3 + Vector3(0, 1.1 if is_item else 2.2, 0)
		lbl.modulate = Color("e6c67f") if is_item else Color("e0d9c9")
		markers.add_child(lbl)
		labels[point["id"]] = lbl
		if point["id"] in campaign.state["clues"]:
			mark_found(point["id"])

	_update_camera(1.0)

func mark_found(id: String) -> void:
	triggered[id] = true
	if labels.has(id):
		labels[id].modulate = Color("849387")
		labels[id].text += " · 已记下"

# ── input / physics ───────────────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, 0.18, 0.95)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		pitch = clampf(pitch - 0.05, 0.18, 0.95)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		pitch = clampf(pitch + 0.05, 0.18, 0.95)

func _physics_process(delta: float) -> void:
	if player == null:
		return
	elapsed += delta
	var direction := Vector3.ZERO
	if input_enabled:
		var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = Vector3(axis.x, 0, axis.y).rotated(Vector3.UP, yaw)
	player.velocity.x = direction.x * SPEED
	player.velocity.z = direction.z * SPEED
	player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y - delta * 20.0
	player.move_and_slide()
	if direction.length() > 0.1:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(-direction.x, -direction.z), delta * 12.0)
		actor.position.y = absf(sin(elapsed * 9.0)) * 0.035
	_update_camera(delta)
	if not input_enabled:
		return
	for point in points:
		if not labels.has(point["id"]) or triggered.has(point["id"]):
			continue
		var pd: Array = point["position"]
		var dist := Vector2(player.position.x - float(pd[0]), player.position.z - float(pd[2])).length()
		if dist < 1.55:
			triggered[point["id"]] = true
			approached.emit(point["id"])
			break

func _update_camera(delta: float) -> void:
	var focus := player.position + Vector3(0, 1.3, 0)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * CAM_DIST
	var desired := focus + offset
	camera.position = camera.position.lerp(desired, minf(delta * 8.0, 1.0))
	if shake > 0.0:
		camera.position.x += sin(elapsed * 43.0) * shake
	camera.look_at(focus)



