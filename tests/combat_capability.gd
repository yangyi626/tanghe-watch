extends SceneTree
## Exercise adaptation boundaries: exactly-once impacts, unscaled recovery, cancellation,
## bounded pool pressure and real input through the standalone production lab.
var failed:=0
var passed:=0
func check(ok:bool,message:String)->void:
	if ok:passed+=1
	else:failed+=1;printerr("FAIL: ",message)

func _initialize()->void:call_deferred("run")

func key(code:Key,pressed:bool)->void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed;Input.parse_input_event(event)
	await process_frame

func run()->void:
	var beat:=TangheCombatBeat.new()
	var hits:Array=[]
	beat.impacted.connect(func(point:Vector3,power:float):hits.append([point,power]))
	check(beat.press(Vector3(1,2,3)),"first press accepted")
	check(not beat.press(Vector3.ZERO),"second press cannot restart active charge")
	beat.advance(2);check(is_equal_approx(beat.charge,1),"full charge clamps")
	check(hits.is_empty(),"charging alone cannot hit")
	beat.cancel();beat.advance(10);check(hits.is_empty() and beat.phase=="idle","cancelled charge never fires")
	beat.press(Vector3(1,2,3));beat.advance(0.7);beat.release()
	beat.advance(TangheCombatBeat.TRAVEL_SECONDS-0.01);check(hits.is_empty(),"projectile flight precedes damage")
	beat.advance(0.02);check(hits.size()==1 and hits[0][0]==Vector3(1,2,3),"hit reaches intended point exactly once")
	check(beat.world_pace()<0.1 and Engine.time_scale==1.0,"impact slows local effects without changing global clock")
	beat.advance(10);check(hits.size()==1 and beat.phase=="idle" and beat.world_pace()==1.0,"unscaled time recovers without repeated hit")
	var effects:=TangheImpactEffects.new();root.add_child(effects)
	for i in range(12):effects.emit_impact(Vector3(0,1,0),Vector3.BACK,1,true)
	check(effects.active_count()<=204 and effects.dropped>0,"repeated impacts respect fixed particle capacity")
	for i in range(120):effects.advance(1.0/30)
	check(effects.active_count()==0,"all emitted particles expire")
	effects.queue_free();await process_frame
	var lab=load("res://scenes/combat_lab.tscn").instantiate();root.add_child(lab)
	await process_frame
	await key(KEY_SPACE,true)
	for i in range(5):await process_frame
	await key(KEY_SPACE,false)
	await create_timer(0.8).timeout
	check(lab.impacts==1 and lab.health<100,"normal space input creates a real damaging impact")
	check(lab.target_parts.any(func(node:Node3D):return not node.visible),"impact leaves a persistent hole in the target")
	await key(KEY_R,true);await key(KEY_R,false)
	check(lab.health==100 and lab.impacts==0 and lab.effects.active_count()==0,"reset restores target and clears effect pool")
	await key(KEY_2,true);await key(KEY_2,false)
	check(lab.wood and lab.target_parts.size()==7,"target selection switches to wooden construction")
	await key(KEY_SPACE,true);await key(KEY_ESCAPE,true);await key(KEY_SPACE,false);await key(KEY_ESCAPE,false)
	check(lab.paused and lab.beat.phase=="idle","pause cancels held input before it can release a stale projectile")
	lab.queue_free();await create_timer(0.1).timeout
	print("Combat capability: %d passed, %d failed" % [passed,failed]);quit(1 if failed else 0)
