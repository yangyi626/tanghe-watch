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
	var surfaces := {
		"687475":"stone", "5b686c":"stone", "687575":"stone", "949790":"stone",
		"8c9390":"stone", "777c79":"stone", "687678":"stone", "617172":"stone",
		"84928a":"stone", "949d8f":"stone", "727d77":"stone", "888c80":"stone",
		"939588":"stone", "929686":"stone", "959a8d":"stone", "99947a":"stone",
		"864c40":"timber", "79483c":"timber", "8d5b45":"timber", "703c34":"timber",
		"633c36":"timber", "633c38":"timber", "70573f":"timber", "584732":"timber",
		"654b3c":"timber", "493f36":"timber", "74634c":"timber", "302f30":"timber",
		"6c5945":"timber", "5f4937":"timber", "514e46":"timber", "8b8170":"plaster", "a69c86":"plaster",
		"374951":"roof", "526369":"roof", "39484e":"roof"
	}
	surfaces["87765e"]="soil";surfaces["686852"]="soil";surfaces["8a8c71"]="plaster"
	if surfaces.has(hex):
		var finish: String = surfaces[hex]
		var path := "res://assets/materials/" + finish
		if ResourceLoader.exists(path + "_color.png"):
			result.albedo_texture = load(path + "_color.png")
			result.normal_enabled = true
			result.normal_texture = load(path + "_normal.png")
			result.normal_scale = 0.20 if finish == "timber" else 0.40
			result.roughness_texture = load(path + "_roughness.png")
			result.uv1_triplanar = true
			result.uv1_world_triplanar = true
			result.uv1_scale = Vector3.ONE * (0.32 if finish == "timber" else 0.6)
			result.roughness = 0.9 if finish == "plaster" else 0.76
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
	node.font = load("res://assets/fonts/TangHeStorySerif.otf")
	node.font_size = size
	node.pixel_size = 0.004
	node.modulate = Color(color)
	node.position = pos
	root.add_child(node)
	return node

func lantern(pos: Vector3, hanging: bool = true) -> void:
	if hanging:
		box(pos + Vector3(0, 0.57, 0), Vector3(0.025, 0.65, 0.025), "2e2928")
	var paper := cyl(pos, 0.19, 0.19, 0.5, "f4bd6b", 12)
	var warm_paper:=StandardMaterial3D.new();warm_paper.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;warm_paper.albedo_color=Color("edc484")
	paper.material_override = warm_paper
	for i in range(12):
		var angle := i * TAU / 12
		box(pos + Vector3(cos(angle)*0.195, 0, sin(angle)*0.195), Vector3(0.015, 0.5, 0.015), "65482e")
	for y in [-0.25, 0.25]: cyl(pos + Vector3(0, y, 0), 0.23, 0.23, 0.055, "302629", 12)
	cyl(pos+Vector3(0,0.31,0),0.30,0.08,0.10,"302629",8)
	for i in range(3):
		box(pos+Vector3((i-1)*0.022,-0.40,0),Vector3(0.014,0.22,0.014),"ae6b40")
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, -0.3, 0)
	light.light_color = Color("ffca83")
	light.light_energy = 2.1
	light.omni_range = 6.4
	light.omni_attenuation = 1.8
	light.distance_fade_enabled = true
	light.distance_fade_begin = 10
	light.distance_fade_length = 6
	root.add_child(light)

func beam(a: Vector3, b: Vector3, radius: float, color: String, sides: int = 8) -> void:
	var node := cyl((a+b)*0.5, radius, radius, a.distance_to(b), color, sides)
	node.quaternion = Quaternion(Vector3.UP, (b-a).normalized())

func roof(pos: Vector3, width: float, depth: float, color: String = "374951") -> void:
	# A ridge across the facade, with curved tiled slopes and upturned eaves.
	var height := minf(1.8, depth*0.32)
	for side in [-1,1]:
		for strip in range(7):
			var t0 := float(strip)/7; var t1 := float(strip+1)/7
			var z0:float=side*depth*0.5*t0;var z1:float=side*depth*0.5*t1
			var y0:=pow(1-t0,1.45)*height+pow(t0,7)*0.32
			var y1:=pow(1-t1,1.45)*height+pow(t1,7)*0.32
			var span0:=width*(0.82+0.18*t0);var span1:=width*(0.82+0.18*t1)
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var vertices:=[Vector3(-span0/2,y0,z0),Vector3(span0/2,y0,z0),Vector3(span1/2,y1,z1),Vector3(-span1/2,y1,z1)]
			var order:=[0,2,1,0,3,2] if side==1 else [0,1,2,0,2,3]
			for index in order:
				st.set_uv(Vector2(vertices[index].x,vertices[index].z)*0.5);st.add_vertex(vertices[index])
			st.generate_normals();mesh(st.commit(),pos,mat(color))
			for rib in range(int(width/0.26)):
				var fraction:float=(float(rib)/maxf(1,floorf(width/0.26)-1)-0.5)
				beam(pos+Vector3(fraction*span0,y0+0.035,z0),pos+Vector3(fraction*span1,y1+0.035,z1),0.025,"526369",6)
		box(pos+Vector3(0,0.19,side*depth*0.5),Vector3(width,0.19,0.17),"79483c")
		for x in range(int(width/0.24)):
			var cap:=cyl(pos+Vector3(-width/2+0.12+x*0.24,0.31,side*depth*0.5),0.06,0.06,0.06,"788279",8)
			cap.rotation.x=PI/2
	beam(pos+Vector3(-width*0.43,height+0.10,0),pos+Vector3(width*0.43,height+0.10,0),0.10,"788279")
	for side in [-1,1]:
		beam(pos+Vector3(side*width*0.43,height,0),pos+Vector3(side*width*0.46,height+0.52,0),0.075,"9a9277")

func lattice(pos:Vector3,width:float,height:float,illuminated:bool=true)->void:
	box(pos,Vector3(width,height,0.09),"c8ac79").material_override=mat("ba9b68",0.16) if illuminated else mat("787b70")
	for x in [-width/2,width/2]:box(pos+Vector3(x,0,0.09),Vector3(0.09,height+0.16,0.13),"79483c")
	for y in [-height/2,height/2]:box(pos+Vector3(0,y,0.09),Vector3(width,0.09,0.13),"79483c")
	for col in range(1,int(width/0.20)):
		box(pos+Vector3(-width/2+col*0.20,0,0.10),Vector3(0.025,height,0.08),"302f30")
	for row in range(1,int(height/0.24)):
		box(pos+Vector3(0,-height/2+row*0.24,0.10),Vector3(width,0.025,0.08),"302f30")

func building(pos: Vector3, width: float, depth: float, palace: bool = false) -> void:
	var wall := "8b8170" if not palace else "703c34"
	box(pos + Vector3(0, 1.9, 0), Vector3(width, 3.8, depth), wall, true)
	box(pos + Vector3(0, 0.18, 0), Vector3(width + 0.8, 0.36, depth + 0.8), "777c79")
	box(pos + Vector3(0, 0.40, depth/2+0.15),Vector3(width+0.35,0.13,0.55),"949790")
	var front:=pos+Vector3(0,0,depth/2+0.12)
	box(front+Vector3(0,1.63,0),Vector3(2.25,2.85,0.17),"302f30")
	for side in [-1,1]:
		box(front+Vector3(side*1.18,1.7,0.12),Vector3(0.16,3.0,0.24),"79483c")
		for board in range(5):
			box(front+Vector3(side*(0.13+board*0.21),1.65,0.12),Vector3(0.195,2.75,0.035),"633c36" if palace else "74634c")
		for y in [0.6,1.1,2.2,2.7]:box(front+Vector3(side*0.57,y,0.17),Vector3(1.0,0.08,0.08),"79483c")
		if palace:
			for y in [0.72,1.2,1.68,2.16,2.64]:
				for x in [0.22,0.54,0.86]:sphere(front+Vector3(side*x,y,0.23),Vector3(0.048,0.048,0.028),"b39b68")
		var ring:=TorusMesh.new();ring.inner_radius=0.065;ring.outer_radius=0.085;ring.rings=12;ring.ring_segments=6
		var handle:=mesh(ring,front+Vector3(side*0.17,1.37,0.24),mat("b39b68"));handle.rotation.x=PI/2
	box(front+Vector3(0,3.16,0.14),Vector3(2.7,0.17,0.26),"79483c")
	var bays:=maxi(1,int((width-3.2)/3.2))
	for i in range(bays+1):
		var x:float=-width*0.5+0.45+i*(width-0.9)/bays
		cyl(front+Vector3(x,2.0,0.38),0.16,0.14,3.5,"864c40" if palace else "74634c",12)
		cyl(front+Vector3(x,0.40,0.38),0.27,0.23,0.24,"949790",12)
		for offset in [-1,1]:
			beam(front+Vector3(x,2.95,0.38),front+Vector3(x+offset*0.5,3.5,0.38),0.07,"79483c")
	for side in [-1,1]:
		var available:=width*0.5-1.65
		if available>0.7:
			var count:=maxi(1,int(available/2.6))
			for i in range(count):
				var cx:float=side*(1.7+(i+0.5)*available/count)
				lattice(front+Vector3(cx,2.0,0),minf(2.05,available/count-0.20),1.45,palace)
	box(front+Vector3(0,3.65,0.30),Vector3(width+0.4,0.24,0.38),"79483c")
	box(front+Vector3(0,3.89,0.30),Vector3(width+0.8,0.12,0.46),"b6975c")
	roof(pos + Vector3(0, 4.0, 0), width + 1.8, depth + 1.8)

func tree(pos: Vector3, scale_factor: float = 1.0, autumn:bool=false) -> void:
	beam(pos,pos+Vector3(0.25,3.4,-0.12)*scale_factor,0.14*scale_factor,"4f4942",8)
	block_cylinder(pos + Vector3(0, 1.6 * scale_factor, 0), 0.18 * scale_factor, 3.2 * scale_factor)
	for i in range(7):
		var offset:=Vector3(sin(i*2.4)*1.3,3.0+(i%3)*0.55,cos(i*2.4)*1.0)*scale_factor
		beam(pos+Vector3(0,2.1,0)*scale_factor,pos+offset,0.055*scale_factor,"4f4942",6)
		sphere(pos+offset,Vector3(2.0,1.1,1.65)*scale_factor,(["a99c57","b9a366","918d59"][i%3] if autumn else ["536451","65735a","445a50"][i%3]))

func block_cylinder(pos:Vector3,radius:float,height:float)->void:
	var body:=StaticBody3D.new();root.add_child(body);body.position=pos
	var collider:=CollisionShape3D.new();var shape:=CylinderShape3D.new();shape.radius=radius;shape.height=height;collider.shape=shape;body.add_child(collider)

func grass(pos: Vector3, count: int = 5) -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(count):
		var base:=Vector3(sin(i*4.2)*0.3,0,cos(i*5.3)*0.3)
		var tip:=base+Vector3(sin(i*2.3)*0.13,0.25+fmod(i*0.13,0.25),cos(i*1.7)*0.10)
		for p in [base+Vector3(-0.025,0,0),tip,base+Vector3(0.025,0,0),base+Vector3(0,0,-0.025),tip,base+Vector3(0,0,0.025)]:st.add_vertex(p)
	st.generate_normals()
	var green:=mat("77856a").duplicate();green.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh(st.commit(),pos,green)

func ridge(pos:Vector3,width:float,height:float,color:String,seed_value:int)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(18):
		var x0:float=-width/2+i*width/18;var x1:float=x0+width/18
		var y0:float=height*(0.50+sin(i*0.7+seed_value)*0.21+sin(i*1.8)*0.10)
		var y1:float=height*(0.50+sin((i+1)*0.7+seed_value)*0.21+sin((i+1)*1.8)*0.10)
		for p in [Vector3(x0,-8,12),Vector3(x0,y0,0),Vector3(x1,y1,0),Vector3(x0,-8,12),Vector3(x1,y1,0),Vector3(x1,-8,12)]:st.add_vertex(p)
	st.generate_normals()
	var haze:=mat(color).duplicate();haze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh(st.commit(),pos,haze)

func candle(pos:Vector3)->void:
	cyl(pos,0.10,0.10,0.025,"9a9277",12)
	cyl(pos+Vector3(0,0.12,0),0.045,0.045,0.24,"d5c6a3",12)
	sphere(pos+Vector3(0,0.28,0),Vector3(0.045,0.12,0.045),"edc484").material_override=mat("edc484",0.8)
	var light:=OmniLight3D.new();light.position=pos+Vector3(0,0.38,0);light.light_color=Color("efbf7b");light.light_energy=1.0;light.omni_range=4.5;root.add_child(light)

func tent(pos:Vector3,side:int)->void:
	var a:=pos+Vector3(-1.8,0.1,0);var b:=pos+Vector3(0,2.4,0);var c:=pos+Vector3(1.8,0.1,0)
	for pair in [[a,b],[b,c]]:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var corners:=[pair[0]+Vector3(0,0,-1.8),pair[1]+Vector3(0,0,-1.8),pair[1]+Vector3(0,0,1.8),pair[0]+Vector3(0,0,1.8)]
		for i in [0,2,1,0,3,2]:st.add_vertex(corners[i])
		st.generate_normals()
		var cloth:=mat("8a8c71").duplicate();cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
		mesh(st.commit(),Vector3.ZERO,cloth)
	for z in [-1.85,1.85]:
		beam(pos+Vector3(0,0,z),pos+Vector3(0,2.5,z),0.045,"74634c")
		beam(pos+Vector3(0,2.4,z),pos+Vector3(side*2.6,0.03,z+0.7),0.012,"b7ad8e",5)
		beam(pos+Vector3(side*2.6,0.03,z+0.7),pos+Vector3(side*2.6,0.25,z+0.7),0.025,"74634c")

func jar(pos:Vector3,scale_factor:float=1.0)->void:
	cyl(pos+Vector3(0,0.25,0)*scale_factor,0.22*scale_factor,0.35*scale_factor,0.50*scale_factor,"6d6657",12)
	cyl(pos+Vector3(0,0.55,0)*scale_factor,0.35*scale_factor,0.19*scale_factor,0.16*scale_factor,"6d6657",12)
	cyl(pos+Vector3(0,0.65,0)*scale_factor,0.21*scale_factor,0.21*scale_factor,0.06*scale_factor,"a69c86",12)
	cyl(pos+Vector3(0,0.68,0)*scale_factor,0.15*scale_factor,0.15*scale_factor,0.01*scale_factor,"282f31",12)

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
