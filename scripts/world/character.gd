class_name TangheCharacter
extends Node3D
## One expressive silhouette per role; imported hero meshes can share this motion driver.

var role := "soldier"
var moving := false
var speaking := false
var gesture := 0.0
var clock := 0.0
var torso: Node3D
var head: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var imported: Node3D
var skeleton: Skeleton3D
var bone_ids: Dictionary = {}
var base_poses: Dictionary = {}
var animation_player: AnimationPlayer
var seated := false
var active_motion := ""
var rest_height := 0.0
var combat_enabled := false
var combat_pose := "idle"
var pose_progress := 0.0
var gaze_down := 0.0
var weapon: Node3D
var pose_driver: TanghePoseDriver
var carried_object: Node3D
var waist_blade: Node3D
var offer_weight := 0.0
var bow_weight := 0.0
var performance_ready := false
var performance_meshes: Array[MeshInstance3D] = []
var performance_gaze := 0.0
var performance_offer := 0.0
var performance_bow := 0.0
var model_bounds := AABB()
var staged_moving := false
var standing_meshes: Dictionary = {}
var work_weight := 0.0
var work_target := 0.0
var handoff_weight := 0.0
var handoff_targets: Dictionary = {}
var handoff_contacts: Dictionary = {}

func build(kind: String) -> void:
	role = kind
	var palette := {"hero": "253f53", "emperor": "a26735", "veteran": "485357", "general": "535965", "eunuch": "615461", "soldier": "5a6668", "young_soldier": "677a7b", "villager": "655e4e", "farmer": "7a6a4b", "grandmother": "6e665d", "child": "8a7659", "envoy": "64513f"}
	var cloth: String = palette.get(role, "5f6765")
	var g := TangheGeometry.new(self)
	var models := {"hero":"tanghe_rig", "raider":"tanghe_rig", "emperor":"emperor", "veteran":"veteran", "general":"veteran", "eunuch":"eunuch", "grandmother":"grandmother", "soldier":"villager", "young_soldier":"villager", "villager":"villager", "farmer":"villager", "child":"villager", "envoy":"eunuch"}
	var model_path := "res://assets/models/" + str(models.get(role,"")) + ".glb"
	if not ResourceLoader.exists(model_path) and role in ["soldier","young_soldier","villager","farmer"]:
		model_path = "res://assets/models/veteran.glb"
	if model_path.ends_with(".glb") and ResourceLoader.exists(model_path):
		imported = load(model_path).instantiate()
		add_child(imported)
		_normalize(imported)
		rest_height=imported.position.y
		_contact_shadow()
		if role in ["soldier","young_soldier","general"]:
			g.sphere(Vector3(0,1.75,0),Vector3(0.39,0.25,0.38),"535d5b")
			for side in [-1,1]:g.sphere(Vector3(side*0.28,1.43,0),Vector3(0.22,0.15,0.30),"636c69")
			for col in range(5):
				for row in range(3):g.box(Vector3(-0.19+col*0.095,1.15+row*0.10,-0.20),Vector3(0.09,0.09,0.045),"636c69")
		var players := imported.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			animation_player = players[0]
			for name in animation_player.get_animation_list():
				animation_player.get_animation(name).loop_mode = Animation.LOOP_NONE if str(name).ends_with("sit") else Animation.LOOP_LINEAR
		skeleton = _skeleton(imported)
		if skeleton != null:
			for index in range(skeleton.get_bone_count()):
				var bone := skeleton.get_bone_name(index).to_lower().trim_suffix("_2").trim_suffix("_1")
				for suffix in ["hips","leftarm", "rightarm", "leftforearm", "rightforearm", "lefthand", "righthand", "leftupleg", "rightupleg", "leftleg","rightleg","leftfoot","rightfoot","lefttoebase","righttoebase","head", "spine"]:
					if bone.ends_with(suffix):
						bone_ids[suffix] = index
						base_poses[suffix] = skeleton.get_bone_pose_rotation(index)
			pose_driver = TanghePoseDriver.new(); pose_driver.actor = self
			skeleton.add_child(pose_driver)
		if role == "raider":
			# Reuse the delivered rig; separate the enemy silhouette with field equipment.
			g.cyl(Vector3(0, 1.22, 0), 0.33, 0.29, 0.48, "493b34", 12)
			g.sphere(Vector3(0, 1.80, 0), Vector3(0.43, 0.26, 0.40), "383b3b")
			g.box(Vector3(0, 1.64, -0.16), Vector3(0.32, 0.11, 0.09), "6a4a3e")
			for side in [-1,1]: g.sphere(Vector3(side * 0.27, 1.43, 0), Vector3(0.25, 0.20, 0.30), "51483b")
		return
	# Segmented original fallback assets are authored characters, including hands and faces.
	left_leg = _joint(Vector3(-0.13, 0.8, 0))
	right_leg = _joint(Vector3(0.13, 0.8, 0))
	for leg in [left_leg, right_leg]:
		g.box(Vector3(0, -0.36, 0), Vector3(0.18, 0.72, 0.20), "303a3d", false, leg)
		g.box(Vector3(0, -0.72, -0.07), Vector3(0.20, 0.12, 0.35), "242a2d", false, leg)
	torso = _joint(Vector3(0, 1.05, 0))
	g.cyl(Vector3(0, -0.16, 0), 0.36, 0.25, 0.83, cloth, 12, torso)
	g.box(Vector3(0, 0.20, 0), Vector3(0.57, 0.36, 0.30), cloth, false, torso)
	g.box(Vector3(0, -0.06, -0.255), Vector3(0.51, 0.07, 0.04), "ad9470", false, torso)
	var collar := g.box(Vector3(0, 0.24, -0.17), Vector3(0.06, 0.37, 0.035), "d3c4a3", false, torso)
	collar.rotation.z = -0.4
	left_arm = _joint(Vector3(-0.30, 1.3, 0))
	right_arm = _joint(Vector3(0.30, 1.3, 0))
	for arm in [left_arm, right_arm]:
		g.cyl(Vector3(0, -0.24, 0), 0.12, 0.14, 0.5, cloth, 8, arm)
		g.sphere(Vector3(0, -0.52, -0.015), Vector3(0.14, 0.2, 0.12), "b3997d", arm)
	head = _joint(Vector3(0, 1.59, 0))
	g.sphere(Vector3.ZERO, Vector3(0.34, 0.43, 0.32), "b49a7f", head)
	g.box(Vector3(0, -0.015, -0.17), Vector3(0.065, 0.1, 0.07), "b3997f", false, head)
	for x in [-0.077, 0.077]:
		g.box(Vector3(x, 0.035, -0.146), Vector3(0.06, 0.018, 0.02), "252c2a", false, head)
		g.box(Vector3(x, 0.075, -0.146), Vector3(0.075, 0.018, 0.02), "4a4a45", false, head)
	g.box(Vector3(0, -0.10, -0.146), Vector3(0.09, 0.015, 0.02), "765a4e", false, head)
	if role in ["hero", "general", "veteran", "emperor"]:
		g.cyl(Vector3(0, -0.22, -0.105), 0.035, 0.105, 0.27, "a2a19a" if role != "emperor" else "393a38", 7, head)
	if role == "grandmother":
		g.sphere(Vector3(0, 0.12, 0.075), Vector3(0.36, 0.26, 0.29), "b4b3a6", head)
		g.sphere(Vector3(0, 0.1, 0.22), Vector3(0.18, 0.16, 0.19), "a4a49a", head)
		g.box(Vector3(0, -0.1, 0.25), Vector3(0.4, 0.4, 0.15), "7d6c50", false, torso)
	elif role in ["soldier", "young_soldier"]:
		g.sphere(Vector3(0, 0.14, 0.01), Vector3(0.40, 0.26, 0.37), "535d5b", head)
		for x in [-0.14, 0, 0.14]:
			for y in [0.05, 0.17, 0.29]:
				g.box(Vector3(x, y, -0.18), Vector3(0.12, 0.10, 0.045), "636c69", false, torso)
	else:
		g.cyl(Vector3(0, 0.22, 0.02), 0.19, 0.15, 0.16, "252f33", 10, head)
	if role in ["child", "young_soldier"]: scale *= 0.82 if role == "child" else 0.95
	if role == "grandmother": torso.rotation.x = 0.15
	_contact_shadow()

func _contact_shadow() -> void:
	var plane:=PlaneMesh.new();plane.size=Vector2(1.1,0.85)
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture=load("res://assets/materials/contact_shadow.png")
	material.no_depth_test=false
	var shadow:=MeshInstance3D.new();shadow.mesh=plane;shadow.material_override=material
	shadow.position.y=0.014;shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(shadow)

func _joint(pos: Vector3) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.position = pos
	return node

func _normalize(node: Node3D) -> void:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	var bounds := AABB()
	var first := true
	for mi in meshes:
		for surface in range(mi.mesh.get_surface_count()):
			var source: Material=mi.get_active_material(surface)
			if source is StandardMaterial3D:
				var detailed: StandardMaterial3D=source.duplicate()
				detailed.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
				detailed.roughness=maxf(0.72,detailed.roughness)
				mi.set_surface_override_material(surface,detailed)
		var local: AABB = (node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		bounds = local if first else bounds.merge(local)
		first = false
	if not first and bounds.size.y > 0:
		model_bounds = bounds
		var ratio := (1.12 if role=="child" else 1.60 if role=="grandmother" else 1.82) / bounds.size.y
		node.scale = Vector3.ONE * ratio
		node.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * ratio
		# These delivered character meshes face +X; the actor's forward is -Z.
		node.rotation.y = PI / 2

func _skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var found := _skeleton(child)
		if found != null: return found
	return null

func _process(delta: float) -> void:
	clock += delta
	work_weight = move_toward(work_weight,work_target,delta*2.5)
	if combat_pose=="place_stone" and work_weight<0.001 and work_target==0:clear_combat_pose()
	if moving and not seated and imported!=null and skeleton==null and not performance_ready:prepare_performance()
	if performance_ready:
		performance_gaze = move_toward(performance_gaze,gaze_down,delta*3.0)
		performance_offer = move_toward(performance_offer,offer_weight,delta*2.0)
		performance_bow = move_toward(performance_bow,bow_weight,delta*2.0)
		for mi in performance_meshes:
			mi.set_blend_shape_value(0,performance_gaze)
			mi.set_blend_shape_value(1,performance_offer)
			mi.set_blend_shape_value(2,performance_bow)
			mi.set_blend_shape_value(3,maxf(0,sin(clock*6.5))*0.8 if moving else 0)
			mi.set_blend_shape_value(4,maxf(0,-sin(clock*6.5))*0.8 if moving else 0)
	var stride := sin(clock * 7.5) * (0.38 if moving else 0.015)
	var nod := sin(clock * 2.1) * 0.025
	if imported != null:
		imported.position.y=rest_height+sin(clock*1.8)*0.002
		if animation_player==null and not seated:
			imported.rotation.z=sin(clock*1.65)*0.004
			imported.rotation.x=sin(clock*1.3)*0.006+(sin(clock*2.2)*0.012 if speaking else 0.0)
		if animation_player != null:
			animation_player.speed_scale = 0.55 if staged_moving else 1.6 if combat_pose=="evade" else 1.0
			var target := "sit" if seated else "walk" if moving else "idle"
			for name in animation_player.get_animation_list():
				if str(name).ends_with(target) and active_motion != target:
					animation_player.play(name, 0.18)
					active_motion=target
			return
		if skeleton != null:
			for name in bone_ids:
				var angle := nod
				var axis := Vector3.RIGHT
				if name.ends_with("upleg"): angle = stride * (1 if name.begins_with("left") else -1)
				elif name.ends_with("arm"):
					angle = (0.95 if name.begins_with("left") else -0.95)
					axis = Vector3.FORWARD
					angle += stride * 0.15 + (sin(clock * 2) * 0.08 if speaking else 0)
				skeleton.set_bone_pose_rotation(bone_ids[name], base_poses[name] * Quaternion(axis, angle))
		return
	if torso == null: return
	left_leg.rotation.x = stride
	right_leg.rotation.x = -stride
	left_arm.rotation.x = -stride * 0.6
	right_arm.rotation.x = stride * 0.6 - gesture
	head.rotation.x = nod + (sin(clock * 3) * 0.025 if speaking else 0)
	if role == "veteran": head.rotation.x += 0.12

func sit_down() -> void:
	if seated:return
	seated=true
	if imported!=null and skeleton==null:
		performance_ready=false;performance_meshes.clear()
		# The delivered figure faces +X: fold thighs forward, then shins down.
		for mi in imported.find_children("*","MeshInstance3D",true,false):
			standing_meshes[mi.get_instance_id()]=mi.mesh
			var posed:=ArrayMesh.new()
			for surface in range(mi.mesh.get_surface_count()):
				var arrays:Array=mi.mesh.surface_get_arrays(surface)
				var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				var bounds:AABB=mi.mesh.get_aabb()
				var h:float=bounds.size.y
				var hip:=Vector3(bounds.get_center().x,bounds.position.y+h*0.52,bounds.get_center().z)
				var knee:=hip+Basis(Vector3.BACK,PI/2)*Vector3(0,-h*0.26,0)
				for i in range(vertices.size()):
					var p:Vector3=vertices[i]
					var y:float=(p.y-bounds.position.y)/h
					var hip_angle:float=PI/2*clampf((0.58-y)/0.10,0,1)
					var knee_angle:float=-PI/2*clampf((0.30-y)/0.08,0,1)
					p=hip+Basis(Vector3.BACK,hip_angle)*(p-hip)
					if knee_angle!=0:p=knee+Basis(Vector3.BACK,knee_angle)*(p-knee)
					p.y-=h*0.25
					vertices[i]=p
					if normals.size()==vertices.size():normals[i]=(Basis(Vector3.BACK,hip_angle+knee_angle)*normals[i]).normalized()
				arrays[Mesh.ARRAY_VERTEX]=vertices
				arrays[Mesh.ARRAY_NORMAL]=normals
				posed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
				posed.surface_set_material(posed.get_surface_count()-1,mi.mesh.surface_get_material(surface))
			mi.mesh=posed

func stand_up() -> void:
	seated=false;active_motion=""
	if imported!=null and skeleton==null:
		for mi in imported.find_children("*","MeshInstance3D",true,false):
			if standing_meshes.has(mi.get_instance_id()):mi.mesh=standing_meshes[mi.get_instance_id()]
		performance_ready=false;performance_meshes.clear()

func equip_blade() -> void:
	combat_enabled = true
	if weapon != null: weapon.show(); return
	weapon = Node3D.new(); add_child(weapon)
	var g := TangheGeometry.new(weapon)
	var blade := SurfaceTool.new(); blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(7):
		var t0 := float(i) / 7.0; var t1 := float(i + 1) / 7.0
		var x0 := 0.075 * t0 * t0; var x1 := 0.075 * t1 * t1
		var w0 := 0.046 * (1.0 - t0 * 0.7); var w1 := 0.046 * (1.0 - t1 * 0.7)
		for side in [-1,1]:
			var points := [Vector3(x0 - w0, 0.1 + t0, side * 0.006), Vector3(x0 + w0, 0.1 + t0, side * 0.006), Vector3(x1 + w1, 0.1 + t1, side * 0.003), Vector3(x1 - w1, 0.1 + t1, side * 0.003)]
			for id in ([0,1,2,0,2,3] if side == 1 else [0,2,1,0,3,2]): blade.add_vertex(points[id])
	blade.generate_normals()
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color("a7b6bd"); steel.metallic = 0.78; steel.roughness = 0.27
	g.mesh(blade.commit(), Vector3.ZERO, steel)
	g.cyl(Vector3(0, -0.09, 0), 0.023, 0.023, 0.24, "302d29", 10)
	g.box(Vector3(0, 0.05, 0), Vector3(0.17, 0.03, 0.07), "b59b63")
	for i in range(9): g.cyl(Vector3(0, -0.18 + i * 0.023, 0), 0.025, 0.025, 0.011, "736a54", 8)
	g.sphere(Vector3(0, -0.23, 0), Vector3(0.065, 0.055, 0.055), "9a875e")
	weapon.position = Vector3(0.35, 1.1, -0.25)

func sync_weapon() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or weapon == null or skeleton == null: return
	if not weapon.is_inside_tree() or not skeleton.is_inside_tree() or not weapon.visible or not bone_ids.has("righthand"): return
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(bone_ids["righthand"])
	weapon.global_position = hand.origin
	var blade_direction := Vector3(0.30, 0.75, -0.55)
	var p := clampf(pose_progress, 0, 1)
	match combat_pose:
		"guard": blade_direction = Vector3(-0.25, 0.85, -0.45)
		"charge", "windup": blade_direction = blade_direction.lerp(Vector3(0.35, 0.90, 0.25), p)
		"strike": blade_direction = Vector3(0.55, 0.70, -0.30).lerp(Vector3(-0.45, -0.20, -0.85), p)
		"recover": blade_direction = Vector3(-0.45, -0.20, -0.85).lerp(blade_direction, p)
		"down": blade_direction = Vector3(0.7, 0.1, -0.6)
	weapon.global_basis = global_basis.orthonormalized() * Basis(Quaternion(Vector3.UP, blade_direction.normalized()))

func clear_combat_pose() -> void:
	combat_enabled = false; combat_pose = "idle"; pose_progress = 0
	clear_handoff()
	staged_moving = false
	work_weight=0;work_target=0
	if weapon != null: weapon.hide()
	if carried_object != null:carried_object.queue_free();carried_object = null

func clear_handoff() -> void:
	handoff_weight = 0
	handoff_targets.clear()
	handoff_contacts.clear()

func hand_position(side: String) -> Vector3:
	if handoff_contacts.has(side):return handoff_contacts[side]
	if skeleton == null or not bone_ids.has(side+"hand"):return global_position+Vector3(0,1,0)
	return skeleton.to_global(skeleton.get_bone_global_pose(bone_ids[side+"hand"]).origin)

func sync_carried_object() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or carried_object == null or skeleton == null:return
	if not carried_object.is_inside_tree() or not skeleton.is_inside_tree() or not bone_ids.has("righthand") or not bone_ids.has("lefthand"):return
	var right := skeleton.global_transform * skeleton.get_bone_global_pose(bone_ids["righthand"])
	var left := skeleton.global_transform * skeleton.get_bone_global_pose(bone_ids["lefthand"])
	carried_object.global_position = (right.origin + left.origin)*0.5
	carried_object.global_basis = global_basis.orthonormalized()

func show_waist_blade(value: bool) -> void:
	if waist_blade == null:
		waist_blade = Node3D.new();add_child(waist_blade)
		waist_blade.position = Vector3(-0.30,0.97,0.06);waist_blade.rotation.z = -0.20
		var g := TangheGeometry.new(waist_blade)
		g.box(Vector3(0,-0.36,0),Vector3(0.075,0.84,0.07),"383b3b")
		g.cyl(Vector3(0,0.18,0),0.025,0.025,0.23,"302d29",10)
		g.box(Vector3(0,0.04,0),Vector3(0.17,0.028,0.065),"b59b63")
		for y in [-0.05,-0.44,-0.75]:g.box(Vector3(0,y,0),Vector3(0.08,0.025,0.08),"9a875e")
	waist_blade.visible = value

func prepare_performance() -> void:
	if performance_ready or imported == null:return
	performance_ready = true
	if skeleton != null:return
	for mi in imported.find_children("*","MeshInstance3D",true,false):
		var source: Mesh = mi.mesh
		var posed := ArrayMesh.new();posed.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for label in ["gaze","offer","bow","left_step","right_step"]:posed.add_blend_shape(label)
		var relative: Transform3D = imported.global_transform.affine_inverse()*mi.global_transform
		for surface in range(source.get_surface_count()):
			var arrays: Array = source.surface_get_arrays(surface)
			var shapes: Array[Array] = []
			for kind in ["gaze","offer","bow","left_step","right_step"]:shapes.append(_performance_shape(arrays,relative,kind))
			posed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
			posed.surface_set_material(surface,mi.get_active_material(surface))
		mi.mesh = posed;performance_meshes.append(mi)

func _performance_shape(source: Array, relative: Transform3D, kind: String) -> Array:
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX].duplicate()
	var normals := PackedVector3Array()
	if source[Mesh.ARRAY_NORMAL] != null:normals = source[Mesh.ARRAY_NORMAL].duplicate()
	var height := maxf(0.001,model_bounds.size.y)
	var inverse := relative.affine_inverse()
	for i in range(vertices.size()):
		var p := relative*vertices[i]
		var y := (p.y-model_bounds.position.y)/height
		var centre := model_bounds.get_center()
		var rotation := Basis.IDENTITY
		var pivot := Vector3(centre.x,model_bounds.position.y+height*0.77,centre.z)
		if kind == "gaze":rotation = Basis(Vector3.BACK,-0.24*clampf((y-0.77)/0.07,0,1))
		elif kind == "bow":
			pivot.y = model_bounds.position.y+height*0.53
			rotation = Basis(Vector3.BACK,-0.18*clampf((y-0.52)/0.13,0,1))
		elif kind in ["left_step","right_step"]:
			var side := 1.0 if p.z>centre.z else -1.0
			var forward := (kind=="right_step" and side>0) or (kind=="left_step" and side<0)
			var mask := clampf((0.51-y)/0.10,0,1)
			pivot = Vector3(centre.x,model_bounds.position.y+height*0.51,centre.z+side*height*0.11)
			rotation = Basis(Vector3.BACK,(0.28 if forward else -0.20)*mask)
		else:
			var side := 1.0 if p.z>centre.z else -1.0
			var mask := clampf((absf(p.z-centre.z)/height-0.11)/0.13,0,1)*clampf((y-0.48)/0.09,0,1)*(1.0-clampf((y-0.80)/0.05,0,1))
			pivot = Vector3(centre.x,model_bounds.position.y+height*0.74,centre.z+side*height*0.16)
			rotation = Basis(Vector3.UP,side*1.05*mask)
			p.y += height*0.055*mask
		p = pivot+rotation*(p-pivot)
		vertices[i] = inverse*p
		if normals.size()==vertices.size():normals[i] = (inverse.basis*rotation*relative.basis*normals[i]).normalized()
	var shape: Array = [];shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = vertices
	if not normals.is_empty():shape[Mesh.ARRAY_NORMAL] = normals
	if source[Mesh.ARRAY_TANGENT] != null:shape[Mesh.ARRAY_TANGENT] = source[Mesh.ARRAY_TANGENT].duplicate()
	return shape

func _exit_tree()->void:
	if animation_player!=null:animation_player.stop()
	if imported!=null:
		for mi in imported.find_children("*","MeshInstance3D",true,false):
			for surface in range(mi.mesh.get_surface_count()):mi.set_surface_override_material(surface,null)
