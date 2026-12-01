class_name TanghePoseDriver
extends SkeletonModifier3D
## Additive, hand-anchored poses run after the existing idle/walk clips.
var actor: TangheCharacter

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if actor == null or skeleton == null or not actor.is_inside_tree() or not skeleton.is_inside_tree() or actor.is_queued_for_deletion(): return
	if actor.combat_enabled:
		var pose := actor.combat_pose
		var p := clampf(actor.pose_progress, 0, 1)
		var right := Vector3(0.35, -0.82, 0.42)
		var forearm := Vector3(0.85, 0.35, -0.15)
		var left := Vector3(0.12, -0.95, -0.22)
		var left_fore := Vector3(0.65, -0.72, 0.20)
		var twist := 0.0
		match pose:
			"carry", "offer":
				right = Vector3(0.82,-0.55,0.22);forearm = Vector3(0.88,0.30,-0.10)
				left = Vector3(0.82,-0.55,-0.22);left_fore = Vector3(0.88,0.30,0.10)
				if pose == "offer":forearm.y=lerpf(0.30,-0.12,p);left_fore.y=forearm.y
			"place_stone":
				right=Vector3(0.90,-0.72,0.18);left=Vector3(0.90,-0.72,-0.18)
				forearm=Vector3(0.50,-0.90,-0.05);left_fore=Vector3(0.50,-0.90,0.05)
			"guard":
				right = Vector3(0.75, -0.15, 0.55); forearm = Vector3(0.8, 0.55, -0.22)
				left = Vector3(0.70, -0.28, -0.45); left_fore = Vector3(0.9, 0.48, 0.2)
			"charge", "windup":
				right = right.lerp(Vector3(0.1, 0.62, 0.9), p)
				forearm = forearm.lerp(Vector3(0.70, 0.6, -0.10), p)
				left = Vector3(0.3, -0.7, -0.65); left_fore = Vector3(0.75, 0.25, 0.0)
				twist = -0.28 * p
			"strike":
				right = Vector3(0.95, 0.15, 0.2).lerp(Vector3(0.65, -0.60, -0.55), p)
				forearm = Vector3(1.0, 0.1, -0.05).lerp(Vector3(0.7, -0.50, -0.5), p)
				left = Vector3(0.30, -0.65, -0.65); left_fore = Vector3(0.75, 0.20, 0.0)
				twist = lerpf(-0.20, 0.28, p)
			"recover":
				right = Vector3(0.65, -0.60, -0.55).lerp(right, p)
				forearm = Vector3(0.7, -0.5, -0.5).lerp(forearm, p)
				twist = 0.28 * (1.0 - p)
			"hurt":
				right = Vector3(0.15, -0.55, 0.70); left = Vector3(0.2, -0.5, -0.8)
				twist = sin(p * PI) * 0.18
			"evade":
				right = Vector3(0.1, -0.9, 0.4); left = Vector3(0.1, -0.9, -0.4)
				_bend(skeleton, "spine", Vector3.BACK, -0.30 * sin(p * PI))
			"rescue":
				right = Vector3(0.8, -0.65, 0.1); forearm = Vector3(0.4, -0.9, 0)
				left = Vector3(0.8, -0.65, -0.1); left_fore = Vector3(0.4, -0.9, 0)
				_bend(skeleton, "spine", Vector3.BACK, -0.32)
			"down":
				right = Vector3(0.1, -0.9, 0.4); left = Vector3(0.1, -0.9, -0.4)
		_bend(skeleton, "spine", Vector3.UP, twist)
		if actor.work_weight>0:
			var weight:=actor.work_weight
			_bend(skeleton,"spine",Vector3.BACK,-0.35*weight)
			if actor.bone_ids.has("hips"):
				var hips:int=actor.bone_ids["hips"]
				skeleton.set_bone_pose_position(hips,skeleton.get_bone_pose_position(hips)+Vector3(0,-0.11*weight,0))
			for side in ["left","right"]:
				_aim(skeleton,side+"upleg",side+"leg",Vector3(0.60*weight,-1.0+0.20*weight,0))
				_aim(skeleton,side+"leg",side+"foot",Vector3(-0.60*weight,-1.0+0.20*weight,0))
				_aim(skeleton,side+"foot",side+"toebase",Vector3.RIGHT)
		_aim(skeleton, "rightarm", "rightforearm", right)
		_aim(skeleton, "rightforearm", "righthand", forearm)
		_aim(skeleton, "leftarm", "leftforearm", left)
		_aim(skeleton, "leftforearm", "lefthand", left_fore)
		_bend(skeleton, "head", Vector3.BACK, -0.06 if pose != "hurt" else 0.15)
	elif actor.gaze_down > 0:
		_bend(skeleton, "head", Vector3.BACK, -actor.gaze_down * 0.24)
	actor.sync_weapon()
	actor.sync_carried_object()

func _bend(skeleton: Skeleton3D, key: String, axis: Vector3, angle: float) -> void:
	if not actor.bone_ids.has(key): return
	var id: int = actor.bone_ids[key]
	skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id) * Quaternion(axis, angle))

func _aim(skeleton: Skeleton3D, key: String, child_key: String, desired: Vector3) -> void:
	if not actor.bone_ids.has(key) or not actor.bone_ids.has(child_key): return
	var id: int = actor.bone_ids[key]
	var child: int = actor.bone_ids[child_key]
	var pose := skeleton.get_bone_global_pose(id)
	var direction := skeleton.get_bone_global_pose(child).origin - pose.origin
	if direction.length() < 0.0001: return
	var rotation := Quaternion(direction.normalized(), desired.normalized())
	var parent := skeleton.get_bone_parent(id)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := parent_basis.inverse() * Basis(rotation) * pose.basis
	skeleton.set_bone_pose_rotation(id, local.orthonormalized().get_rotation_quaternion())
