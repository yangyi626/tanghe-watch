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

func build(kind: String) -> void:
	role = kind
	var palette := {"hero": "253f53", "emperor": "a26735", "veteran": "485357", "general": "535965", "eunuch": "615461", "soldier": "5a6668", "young_soldier": "677a7b", "villager": "655e4e", "farmer": "7a6a4b", "grandmother": "6e665d", "child": "8a7659", "envoy": "64513f"}
	var cloth: String = palette.get(role, "5f6765")
	var g := TangheGeometry.new(self)
	var model_path := "res://assets/models/" + ("tanghe_rig.glb" if role == "hero" else "emperor.glb" if role == "emperor" else "veteran.glb" if role == "veteran" else "")
	if model_path.ends_with(".glb") and ResourceLoader.exists(model_path):
		imported = load(model_path).instantiate()
		add_child(imported)
		_normalize(imported)
		var players := imported.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			animation_player = players[0]
			for name in animation_player.get_animation_list():
				animation_player.get_animation(name).loop_mode = Animation.LOOP_NONE if str(name).ends_with("sit") else Animation.LOOP_LINEAR
		skeleton = _skeleton(imported)
		if skeleton != null:
			for index in range(skeleton.get_bone_count()):
				var bone := skeleton.get_bone_name(index).to_lower()
				for suffix in ["leftarm", "rightarm", "leftupleg", "rightupleg", "head", "spine"]:
					if bone.ends_with(suffix):
						bone_ids[suffix] = index
						base_poses[suffix] = skeleton.get_bone_pose_rotation(index)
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
		if OS.has_feature("web") or "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
			for surface in range(mi.mesh.get_surface_count()):
				var source: Material=mi.get_active_material(surface)
				if source is StandardMaterial3D:
					var efficient: StandardMaterial3D=source.duplicate()
					efficient.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
					mi.set_surface_override_material(surface,efficient)
		var local: AABB = (node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		bounds = local if first else bounds.merge(local)
		first = false
	if not first and bounds.size.y > 0:
		var ratio := 1.82 / bounds.size.y
		node.scale = Vector3.ONE * ratio
		node.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * ratio
		# Tripo front is +Z; our actors face -Z.
		node.rotation.y = PI / 2 if role == "hero" else PI

func _skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var found := _skeleton(child)
		if found != null: return found
	return null

func _process(delta: float) -> void:
	clock += delta
	var stride := sin(clock * 7.5) * (0.38 if moving else 0.015)
	var nod := sin(clock * 2.1) * 0.025
	if imported != null:
		if animation_player != null:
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
	seated=true
	if imported!=null and skeleton==null:
		# Pose a rigid robe mesh at the hips/knees for the seated bedside tableau.
		for mi in imported.find_children("*","MeshInstance3D",true,false):
			var posed:=ArrayMesh.new()
			for surface in range(mi.mesh.get_surface_count()):
				var arrays:Array=mi.mesh.surface_get_arrays(surface)
				var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var bounds:AABB=mi.mesh.get_aabb()
				var h:float=bounds.size.y
				for i in range(vertices.size()):
					var p:Vector3=vertices[i]
					var y:float=(p.y-bounds.position.y)/h
					if y<0.51:
						p.y-=minf(0.16,maxf(0,(y-0.15)*0.5))*h
						p.z+=minf(0.20,maxf(0,(0.51-y)*0.8))*h
					vertices[i]=p
				arrays[Mesh.ARRAY_VERTEX]=vertices
				posed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
				posed.surface_set_material(posed.get_surface_count()-1,mi.mesh.surface_get_material(surface))
			mi.mesh=posed

func _exit_tree()->void:
	if animation_player!=null:animation_player.stop()
	if imported!=null:
		for mi in imported.find_children("*","MeshInstance3D",true,false):
			for surface in range(mi.mesh.get_surface_count()):mi.set_surface_override_material(surface,null)
