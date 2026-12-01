class_name TangheCommunityWork
extends RefCounted
## A promise becomes a performed action before the story can advance.
const VERSION := 1
var choice := "return_stones"
var step := 0
var status := "active"
var progress := 0.0
var events: Array[Dictionary] = []

func configure(selected: String, saved: Dictionary = {}) -> void:
	choice = selected
	step = int(saved.get("step",0))
	status = saved.get("status","active")

func goal() -> Vector2:
	if choice == "return_stones": return Vector2(5.3,-1.3) if step == 0 else Vector2(3,2)
	return [Vector2(3,2),Vector2(-4,-1),Vector2(0,-7)][mini(step,2)]

func carrying() -> bool:
	return choice == "return_stones" and step == 1 and status == "active"

func reach_radius() -> float:
	return 0.9 if choice=="return_stones" and step==0 else 1.7

func title() -> String:
	if choice == "return_stones": return "拿起军中的石料" if step == 0 else "把石料送还老人"
	return ["走近老人，听她说完","走到井边，看清留下的刻字","回到陈大身边，听完乡亲们的话"][mini(step,2)]

func caption() -> String:
	if choice == "return_stones":return "军中还有石料。先还给她，再谈修墙。" if step == 0 else "这一次，别让她等不到。走近老人，按住 E 放下。"
	return ["她背着柴，仍没有离开这里。","他们等过一次，井边还留着那一年的话。","听过这些人的处境，再商量第一道墙。"][mini(step,2)]

func advance(seconds: float, position: Vector2, interacting: bool, speech_finished: bool = true) -> void:
	if status != "active" or seconds <= 0 or not is_finite(seconds):return
	var near := position.distance_to(goal()) < reach_radius()
	if near and interacting:
		progress += minf(seconds,0.25)/(1.2 if choice == "return_stones" else 1.6)
		if choice == "listen" and not speech_finished:progress = minf(progress,0.99)
		if progress >= 1:
			var event := {"type":"stone_taken" if choice == "return_stones" and step == 0 else "stone_returned" if choice == "return_stones" else "heard", "position":goal(),"step":step}
			events.append(event)
			step += 1;progress = 0
			if step >= (2 if choice == "return_stones" else 3):status = "complete"
	else:progress = maxf(0,progress-seconds*0.5)

func checkpoint() -> Dictionary:
	return {"version":VERSION,"choice":choice,"step":step,"status":status}

func drain_events() -> Array[Dictionary]:
	var result := events.duplicate();events.clear();return result
