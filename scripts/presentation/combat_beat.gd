class_name TangheCombatBeat
extends RefCounted
## Godot adaptation of charge/impact/recovery timing studied in Small Magic v2.2.1.
## Reference: third_party/small-magic/src/blast.js, © 2026 Patch, MIT.
## This local clock never changes Engine.time_scale or campaign/save state.
signal phase_changed(value:String)
signal impacted(point:Vector3,power:float)

const CHARGE_SECONDS:=1.4
const TRAVEL_SECONDS:=0.42
const IMPACT_SECONDS:=0.11
const AFTER_SECONDS:=1.8
var phase:="idle"
var charge:=0.0
var clock:=0.0
var target:=Vector3.ZERO
var power:=0.0

func _enter(value:String)->void:
	phase=value;clock=0.0;phase_changed.emit(value)

func press(point:Vector3)->bool:
	if phase!="idle":return false
	target=point;charge=0.0;power=0.0;_enter("charge");return true

func release()->bool:
	if phase!="charge":return false
	power=lerpf(0.15,1.0,charge)
	_enter("flight");return true

func reset()->void:
	charge=0;power=0;_enter("idle")

func cancel()->void:
	if phase=="charge":reset()

func advance(real_delta:float)->void:
	if real_delta<=0:return
	if phase=="charge":
		charge=minf(1,charge+real_delta/CHARGE_SECONDS)
		return
	if phase=="idle":return
	var left:=real_delta
	while left>0 and phase!="idle":
		var duration:float={"flight":TRAVEL_SECONDS,"impact":IMPACT_SECONDS,"after":AFTER_SECONDS}[phase]
		var used:=minf(left,maxf(0,duration-clock))
		clock+=used;left-=used
		if clock<duration:break
		match phase:
			"flight":
				_enter("impact")
				impacted.emit(target,power)
			"impact":_enter("after")
			"after":_enter("idle")

func travel_progress()->float:
	return clampf(clock/TRAVEL_SECONDS,0,1) if phase=="flight" else 0.0

func world_pace()->float:
	if phase=="impact":return 0.06
	if phase=="after":return 1.0-0.94*exp(-clock*14.0)
	return 1.0
