class_name TangheGeometry
extends RefCounted
## Authored modular architecture. Primitive mesh/collision pattern derives from QIN.EXE (MIT).

var root: Node3D
var materials: Dictionary = {}

func _init(parent: Node3D) -> void:
	root = parent

func mat(hex: String, emission: float = 0) -> StandardMaterial3D:
	var key := hex + str(emission)
	if materials.has(key): return materials[key]
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(hex)
	result.roughness = 0.87
	if OS.has_feature("web") or "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
		result.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	if emission > 0:
		result.emission_enabled = true
		result.emission = Color(hex)
		result.emission_energy_multiplier = emission
	materials[key] = result
	return result

func mesh(shape: Mesh, pos: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	(parent if parent != null else root).add_child(node)
	node.position = pos
	return node

func box(pos: Vector3, dimensions: Vector3, color: String, solid: bool = false, parent: Node3D = null) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var node := mesh(shape, pos, mat(color), parent)
	if solid:
		var body := StaticBody3D.new()
		(parent if parent != null else root).add_child(body)
		body.position = pos
		var collision := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = dimensions
		collision.shape = bounds
		body.add_child(collision)
	return node

func cyl(pos: Vector3, bottom: float, top: float, height: float, color: String, sides: int = 12, parent: Node3D = null) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	return mesh(shape, pos, mat(color), parent)

func sphere(pos: Vector3, scale: Vector3, color: String, parent: Node3D = null) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 12
	shape.rings = 6
	var node := mesh(shape, pos, mat(color), parent)
	node.scale = scale
	return node

func label(text: String, pos: Vector3, size: int = 46, color: String = "e4d6b8") -> Label3D:
	var node := Label3D.new()
	node.text = text
	node.font = load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	node.font_size = size
	node.pixel_size = 0.004
	node.modulate = Color(color)
	node.position = pos
	root.add_child(node)
	return node

func lantern(pos: Vector3, hanging: bool = true) -> void:
	if hanging:
		box(pos + Vector3(0, 0.6, 0), Vector3(0.04, 0.7, 0.04), "2e2928")
	cyl(pos, 0.23, 0.23, 0.48, "d4a261", 8)
	box(pos, Vector3(0.30, 0.36, 0.30), "ffcd83").material_override = mat("f4bd6b", 1.6)
	for y in [-0.24, 0.24]: cyl(pos + Vector3(0, y, 0), 0.26, 0.26, 0.045, "302629", 8)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, -0.3, 0)
	light.light_color = Color("ffca83")
	light.light_energy = 0.85
	light.omni_range = 5.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 10
	light.distance_fade_length = 6
	root.add_child(light)

func roof(pos: Vector3, width: float, depth: float, color: String = "374951") -> void:
	# Four strips per slope give a gently rising eave, plus ridge and end ornaments.
	for side in [-1, 1]:
		for strip in range(4):
			var t0 := float(strip) / 4
			var t1 := float(strip + 1) / 4
			var x0: float = side * width * 0.5 * t0
			var x1: float = side * width * 0.5 * t1
			var y0 := pow(1.0 - t0, 1.5) * 1.7 + pow(t0, 8) * 0.35
			var y1 := pow(1.0 - t1, 1.5) * 1.7 + pow(t1, 8) * 0.35
			var length := Vector2(x1 - x0, y1 - y0).length()
			var tile := box(pos + Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0), Vector3(length + 0.04, 0.15, depth), color)
			tile.rotation.z = atan2(y1 - y0, x1 - x0)
			for z in range(int(-depth * 2), int(depth * 2) + 1):
				var seam := box(pos + Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.09, z * 0.25), Vector3(length + 0.02, 0.035, 0.035), "526369")
				seam.rotation.z = tile.rotation.z
	box(pos + Vector3(0, 1.78, 0), Vector3(0.23, 0.25, depth + 0.5), "788279")
	for z in [-1, 1]:
		cyl(pos + Vector3(0, 2.01, z * depth * 0.52), 0.12, 0.08, 0.4, "9a9277", 8)

func building(pos: Vector3, width: float, depth: float, palace: bool = false) -> void:
	var wall := "8b8170" if not palace else "703c34"
	box(pos + Vector3(0, 1.9, 0), Vector3(width, 3.8, depth), wall, true)
	box(pos + Vector3(0, 0.18, 0), Vector3(width + 0.8, 0.36, depth + 0.8), "777c79")
	roof(pos + Vector3(0, 3.8, 0), width + 1.8, depth + 1.8)
	box(pos + Vector3(0, 1.45, depth * 0.5 + 0.03), Vector3(1.4, 2.9, 0.12), "302f30")
	for side in [-1, 1]:
		box(pos + Vector3(side * width * 0.29, 1.9, depth * 0.5 + 0.08), Vector3(1.3, 1.5, 0.08), "303a40")
		for x in [-0.48, -0.16, 0.16, 0.48]:
			box(pos + Vector3(side * width * 0.29 + x, 1.9, depth * 0.5 + 0.14), Vector3(0.04, 1.5, 0.07), "aba58e")

func tree(pos: Vector3, scale_factor: float = 1.0) -> void:
	cyl(pos + Vector3(0, 1.6 * scale_factor, 0), 0.18 * scale_factor, 0.1 * scale_factor, 3.2 * scale_factor, "4f4942", 7)
	block_cylinder(pos + Vector3(0, 1.6 * scale_factor, 0), 0.18 * scale_factor, 3.2 * scale_factor)
	for y in [2.5, 3.3, 4.0]:
		cyl(pos + Vector3(0, y * scale_factor, 0), (4.8 - y) * scale_factor, 0.1, 2.0 * scale_factor, "3c574e" if int(y) % 2 else "486450", 7)

func block_cylinder(pos:Vector3,radius:float,height:float)->void:
	var body:=StaticBody3D.new();root.add_child(body);body.position=pos
	var collider:=CollisionShape3D.new();var shape:=CylinderShape3D.new();shape.radius=radius;shape.height=height;collider.shape=shape;body.add_child(collider)

func grass(pos: Vector3, count: int = 5) -> void:
	for i in range(count):
		var blade := box(pos + Vector3(sin(i * 4.2) * 0.3, 0.25, cos(i * 5.3) * 0.3), Vector3(0.04, 0.5, 0.1), "77856a")
		blade.rotation.z = sin(i * 3.1) * 0.3

func boat(pos: Vector3, size: float = 1) -> void:
	var hull := cyl(pos, 0.8 * size, 1.1 * size, 0.6 * size, "343b40", 6)
	hull.scale = Vector3(1, 1, 2.7)
	box(pos + Vector3(0, 1.8 * size, 0), Vector3(0.07, 3.6, 0.07) * size, "514b3f")
	box(pos + Vector3(0.65 * size, 2 * size, 0), Vector3(1.3, 2.3, 0.04) * size, "706b5c")

func batch() -> void:
	var groups: Dictionary = {}
	var remove: Array[Node] = []
	for child in root.get_children():
		if not child is MeshInstance3D or child.material_override == null or child.mesh.get_surface_count() != 1: continue
		var material: Material = child.material_override
		if not material is StandardMaterial3D: continue
		var key := material.get_instance_id()
		if not groups.has(key):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"surface": surface, "material": material}
		groups[key]["surface"].append_from(child.mesh, 0, child.transform)
		remove.append(child)
	for group in groups.values():
		mesh(group["surface"].commit(), Vector3.ZERO, group["material"])
	for child in remove:
		root.remove_child(child)
		child.free()
