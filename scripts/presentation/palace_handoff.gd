class_name TanghePalaceHandoff
extends RefCounted
## A world-space object path and two hand targets share the same scene clock.
## The object reaches the table before release; there is no detached flight.
const REST := Vector3(0,0.954,-9.12)
const RELEASE_TIME := 3.25
const FINISH_TIME := 4.5
var world: TangheWorld
var object: Node3D
var start := Vector3.ZERO
var hero_start := Vector3.ZERO
var edict := false
var released := false
var finished := false
var contact_error := INF
var samples: Array[Dictionary] = []
var events: Array[Dictionary] = []
var camera_shot := ""

func begin(owner_world: TangheWorld, offer_edict: bool) -> Node3D:
	world = owner_world;edict = offer_edict
	hero_start = world.player.position
	world.actor.show_waist_blade(false)
	world.actor.clear_combat_pose()
	object = Node3D.new();object.name="PalaceOffering"
	world.dynamic.add_child(object);world.make_offering(object,edict)
	start=world.actor.to_global(Vector3(-0.28,0.99,0.03))
	object.global_position=start
	world.palace_offering=object
	advance(0)
	return object

func _smooth(from: float, to: float, time: float) -> float:
	return smoothstep(from,to,time)

func advance(time: float) -> void:
	if finished or not is_instance_valid(object):return
	var hero := world.actor
	world.player.position=hero_start+Vector3(0,0,-0.40)*_smooth(0,0.85,time)
	hero.staged_moving=time<0.85
	var carried := world.player.position+Vector3(0,1.15,-0.34)
	var above := REST+Vector3(0,0.18,0)
	if time<1.4:object.global_position=start.lerp(carried,_smooth(0.25,1.4,time))
	elif time<2.6:object.global_position=carried.lerp(above,_smooth(1.4,2.6,time))
	else:object.global_position=above.lerp(REST,_smooth(2.6,3.15,time))
	object.global_rotation=Vector3(0,0,lerpf(PI/2,0,_smooth(0.25,1.4,time))) if not edict else Vector3.ZERO
	hero.handoff_weight=_smooth(0,0.55,time)*(1.0-_smooth(3.5,4.4,time))
	for side in ["left","right"]:
		var offset:=Vector3(-0.24 if side=="left" else 0.24,0.025,0.14)
		hero.handoff_targets[side]=object.to_global(offset)
	if time>=2.6 and not released:
		contact_error=0
		for side in ["left","right"]:
			contact_error=maxf(contact_error,hero.hand_position(side).distance_to(hero.handoff_targets[side]))
		if samples.size()<24:samples.append({"time":time,"error":contact_error})
	if time>=RELEASE_TIME and not released:
		released=true
		events.append({"type":"object_set_down","time":time,"contactError":contact_error,"position":[object.position.x,object.position.y,object.position.z]})
		if world.people.has("emperor"):world.people["emperor"].gaze_down=0.8
	if time<1.4:_shot("offer",Vector3(1.9,1.70,-7.4),Vector3(-0.06,1.15,-9.1),43)
	elif time<3.55:_shot("hands",Vector3(1.42,1.48,-8.30),Vector3(0,1.02,-9.10),40)
	else:_shot("reaction",Vector3(1.25,1.72,-7.85),Vector3(0,1.40,-9.86),39)
	if time>=FINISH_TIME:finish()

func _shot(id: String, camera: Vector3, target: Vector3, fov: float) -> void:
	world.focused=true;world.target_camera=camera;world.target_look=target
	if camera_shot!=id:
		camera_shot=id
		# Motivated cuts use a fixed axis; avoid flying through the actors/table.
		world.camera.position=camera;world.camera.look_at(target);world.camera.fov=fov
		events.append({"type":"handoff_shot","shot":id})

func finish() -> void:
	if finished:return
	finished=true;released=true
	if is_instance_valid(object):object.global_position=REST;object.global_rotation=Vector3.ZERO
	world.actor.clear_handoff();world.actor.staged_moving=false
	if world.people.has("emperor"):world.people["emperor"].gaze_down=0
