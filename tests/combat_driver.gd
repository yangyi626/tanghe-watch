extends RefCounted
## QA policy reads the opponent; it never edits combat/campaign state or damage.

static func controls(battle: TangheGuardEncounter) -> Dictionary:
	var result := {"move":Vector2.ZERO,"attack":false,"guard":false,"evade":false,"interact":false,"charge":false}
	if battle.status != "active": return result
	var enemy := battle.nearest_enemy()
	if battle.wounded and not battle.rescued:
		var delta := TangheGuardEncounter.WOUNDED-battle.player_position
		if delta.length() > 1.3:result["move"] = delta.normalized()
		else:result["interact"] = true
		if not enemy.is_empty() and enemy["phase"] == "windup" and enemy["clock"] > (0.80 if battle.assisted else 0.61):result["guard"] = true
		return result
	if enemy.is_empty(): return result
	var distance:float = battle.player_position.distance_to(enemy["position"])
	if distance > 1.48:result["move"] = (enemy["position"]-battle.player_position).normalized()
	if enemy["phase"] == "windup" and enemy["clock"] > (0.80 if battle.assisted else 0.61):
		result["guard"] = true
	elif distance < 1.8 and battle.action in ["idle","guard"] and battle.stamina >= 18:result["attack"] = true
	return result

static func finish(battle: TangheGuardEncounter) -> bool:
	for i in range(9000):
		battle.advance(1.0/60.0,controls(battle))
		battle.drain_events()
		if battle.status != "active":break
	return battle.status == "victory"

static func apply_actions(input: Dictionary) -> void:
	var move:Vector2 = input.get("move",Vector2.ZERO)
	for pair in [["move_left",move.x < -0.25],["move_right",move.x > 0.25],["move_forward",move.y < -0.25],["move_back",move.y > 0.25],["combat_attack",input.get("attack",false)],["combat_guard",input.get("guard",false)],["combat_evade",input.get("evade",false)],["combat_charge",input.get("charge",false)],["interact",input.get("interact",false)]]:
		if pair[1]:Input.action_press(pair[0])
		else:Input.action_release(pair[0])
