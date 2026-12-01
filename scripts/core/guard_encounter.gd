class_name TangheGuardEncounter
extends RefCounted
## The same combat simulation drives play, rendered recording and deterministic checks.
## Positions are metres on the wall. Damage is resolved once, inside a timed facing arc.

const VERSION := 1
const ENEMY_COUNT := 5
const GATE_NAMES := {"east": "东门", "south": "南门", "north": "北门"}
const ALLY_NAMES := {"east": "阿成", "south": "王福", "north": "年轻守军"}
const BARRIER := Vector2(0, 2.3)
const WOUNDED := Vector2(-2.5, 2.0)

var gate := "east"
var supported := false
var assisted := false
var status := "ready"
var phase := "first_wave"
var elapsed := 0.0
var wave_clock := 0.0
var player_position := Vector2(0, -0.5)
var facing := Vector2(0, -1)
var health := 100.0
var stamina := 100.0
var barrier_health := 100.0
var ally_health := 90.0
var action := "idle"
var action_clock := 0.0
var action_duration := 0.0
var windup := 0.0
var active_seconds := 0.0
var damage := 0.0
var heavy := false
var combo := 0
var charging := 0.0
var guarding := false
var guard_clock := 10.0
var evade_direction := Vector2.ZERO
var attack_buffer := 0.0
var hitstop := 0.0
var hit_ids: Array[int] = []
var enemies: Array[Dictionary] = []
var spawned := 0
var defeated := 0
var wounded := false
var rescued := false
var rescue_progress := 0.0
var support_clock := 0.0
var helper_position := Vector2(3.3, 2.2)
var helper_action := "waiting"
var helper_clock := 0.0
var events: Array[Dictionary] = []
var failure_reason := ""
var recovered := false
var statistics := {"hits": 0, "blocks": 0, "parries": 0, "evades": 0, "rescues": 0, "support_actions": 0, "damage_taken": 0.0, "barrier_damage": 0.0}
var obstacles: Array[Dictionary] = [
	{"position": Vector2(-3.8, -1.7), "radius": 0.65, "health": 45.0},
	{"position": Vector2(3.8, 0.0), "radius": 0.65, "health": 45.0}
]

func configure(selected: String, has_support: bool, assist: bool = false) -> void:
	gate = selected if GATE_NAMES.has(selected) else "east"
	supported = has_support
	assisted = assist
	barrier_health = 120.0 if supported else 100.0

func begin() -> bool:
	if status != "ready": return false
	status = "active"
	_spawn(Vector2(-2.1, -6.5))
	_spawn(Vector2(2.0, -8.0))
	_emit("begin", BARRIER, {"supported": supported})
	return true

func advance(seconds: float, controls: Dictionary) -> void:
	if status != "active" or seconds <= 0 or not is_finite(seconds): return
	# Substeps preserve hit windows under a slow frame; menu/focus pauses do not call this.
	var remaining := minf(seconds, 0.25)
	var first := true
	while remaining > 0.00001 and status == "active":
		var dt := minf(remaining, 1.0 / 60.0)
		var input: Dictionary = controls.duplicate()
		if not first:
			input["attack"] = false
			input["evade"] = false
		_step(dt, input)
		remaining -= dt
		first = false

func _step(real_delta: float, controls: Dictionary) -> void:
	elapsed += real_delta
	var dt := real_delta
	if hitstop > 0:
		hitstop = maxf(0, hitstop - real_delta)
		dt *= 0.08
	wave_clock += dt
	var movement: Vector2 = controls.get("move", Vector2.ZERO)
	if movement.length() > 1: movement = movement.normalized()
	var wants_guard: bool = controls.get("guard", false)
	if controls.get("attack", false): attack_buffer = 0.16
	else: attack_buffer = maxf(0, attack_buffer - dt)
	var can_evade := action in ["idle", "guard", "charge"] or (action == "attack" and action_clock > windup + active_seconds + 0.12)
	if controls.get("evade", false) and can_evade and stamina >= 24:
		stamina -= 24
		action = "evade"; action_clock = 0; action_duration = 0.44
		evade_direction = movement.normalized() if movement.length() > 0.1 else -facing
		guarding = false; charging = 0
		statistics["evades"] += 1
		_emit("evade", player_position)
	if action in ["idle", "guard", "charge"]:
		var closest := nearest_enemy(4.8)
		if not closest.is_empty():
			var direction: Vector2 = closest["position"] - player_position
			if direction.length() > 0.01: facing = direction.normalized()
		elif movement.length() > 0.1: facing = movement.normalized()
		if wants_guard:
			if not guarding: guard_clock = 0
			guarding = true; action = "guard"; charging = 0
		else:
			guarding = false
			if action == "guard": action = "idle"
			if controls.get("charge", false):
				action = "charge"; charging = minf(1.2, charging + dt)
			elif action == "charge":
				_start_attack(charging / 1.2)
				charging = 0
			elif attack_buffer > 0: _start_attack(0)
	guard_clock += dt
	var speed := 3.7
	if action == "guard": speed = 1.9
	elif action == "charge": speed = 1.1
	elif action == "attack": speed = 1.0 if action_clock < windup else 0.5
	elif action == "hurt": speed = 0.35
	if action == "evade": movement = evade_direction; speed = 7.0
	player_position = _move_position(player_position, movement * speed * dt)
	if action in ["attack", "evade", "hurt"]:
		action_clock += dt
		if action == "attack" and action_clock >= windup and action_clock <= windup + active_seconds:
			_resolve_player_attack()
		if action_clock >= action_duration:
			action = "idle"; action_clock = 0
	stamina = minf(100, stamina + dt * (6.0 if guarding else 18.0 if action == "idle" else 3.0))
	for enemy in enemies:
		if enemy["health"] > 0: _enemy_step(enemy, dt)
		else: enemy["clock"] += dt; enemy["moving"] = false
	_separate_bodies()
	_support_step(dt)
	_rescue_step(dt, controls.get("interact", false))
	if defeated >= 2 and phase == "first_wave":
		phase = "rescue_wave"; wave_clock = 0; wounded = true
		health = minf(100, health + 16)
		# A flanker reaches the timber while the player is attending the wounded.
		_spawn(Vector2(3.5, -3.6))
		_emit("wounded", WOUNDED)
	if phase == "rescue_wave" and spawned < ENEMY_COUNT and living_enemies() < 2 and wave_clock > (spawned - 2) * 3.2:
		_spawn(Vector2(-1.8 if spawned % 2 == 0 else 2.2, -8.2))
	if health <= 0: _fail("你倒下了。身后的守军还在等你回来。")
	elif barrier_health <= 0: _fail("挡板被撞开，守军退回了内街。")
	elif ally_health <= 0: _fail("伤者没能及时撤下城墙。")
	elif defeated == ENEMY_COUNT and rescued:
		status = "victory"; phase = "dawn"; guarding = false; action = "idle"
		_emit("victory", BARRIER)

func _start_attack(power: float) -> void:
	var cost := 18.0 + 20.0 * power
	if stamina < cost: return
	stamina -= cost
	attack_buffer = 0; guarding = false
	heavy = power >= 0.35
	windup = 0.22 + power * 0.18
	active_seconds = 0.16 + power * 0.08
	action_duration = windup + active_seconds + 0.35 + power * 0.20
	damage = 30.0 + 30.0 * power
	action = "attack"; action_clock = 0; combo = (combo + 1) % 2
	hit_ids.clear()
	_emit("swing", player_position, {"heavy": heavy})

func _resolve_player_attack() -> void:
	var reach := 2.1 if heavy else 1.85
	for enemy in enemies:
		if enemy["health"] <= 0 or enemy["id"] in hit_ids: continue
		var offset: Vector2 = enemy["position"] - player_position
		if offset.length() > reach or (offset.length() > 0.05 and facing.dot(offset.normalized()) < (0.15 if heavy else 0.40)): continue
		hit_ids.append(enemy["id"])
		statistics["hits"] += 1
		_damage_enemy(enemy, damage, "hit")
		hitstop = 0.065 if heavy else 0.045
	if heavy:
		for index in range(obstacles.size()):
			var obstacle: Dictionary = obstacles[index]
			var offset: Vector2 = obstacle["position"] - player_position
			if obstacle["health"] <= 0 or -index - 1 in hit_ids or offset.length() > 2.1 or facing.dot(offset.normalized()) < 0.1: continue
			hit_ids.append(-index - 1)
			obstacle["health"] = maxf(0, obstacle["health"] - damage)
			_emit("wood_hit", obstacle["position"], {"index": index, "broken": obstacle["health"] <= 0})

func _spawn(pos: Vector2) -> void:
	enemies.append({"id": spawned, "position": pos, "facing": Vector2(0, 1), "health": 75.0, "phase": "approach", "clock": 0.0, "target": "player", "target_position": player_position, "moving": false})
	_emit("arrival", pos, {"id": spawned})
	spawned += 1

func _enemy_step(enemy: Dictionary, dt: float) -> void:
	enemy["clock"] += dt
	enemy["moving"] = false
	var position: Vector2 = enemy["position"]
	if enemy["phase"] == "stunned":
		if enemy["clock"] > 0.95: enemy["phase"] = "approach"; enemy["clock"] = 0
		return
	if enemy["phase"] == "recover":
		if enemy["clock"] > (1.35 if assisted else 1.05): enemy["phase"] = "approach"; enemy["clock"] = 0
		return
	if enemy["phase"] == "windup":
		if enemy["clock"] >= (1.10 if assisted else 0.78):
			_enemy_strike(enemy)
			if enemy["phase"] != "stunned": enemy["phase"] = "recover"; enemy["clock"] = 0
		return
	var breach := int(enemy["id"]) in [2,4]
	var target := "player" if position.distance_to(player_position) < (1.8 if breach else 3.7) else "barrier"
	if wounded and not rescued and position.distance_to(WOUNDED) < 3.4 and position.distance_to(player_position) > 2.6: target = "ally"
	var goal: Vector2 = player_position if target == "player" else WOUNDED if target == "ally" else BARRIER
	var direction := goal - position
	if direction.length() > 0.01: enemy["facing"] = direction.normalized()
	if direction.length() > 1.4:
		enemy["position"] = _move_position(position, direction.normalized() * dt * (1.65 if assisted else 2.05))
		enemy["moving"] = true
	else:
		enemy["phase"] = "windup"; enemy["clock"] = 0; enemy["target"] = target; enemy["target_position"] = goal
		_emit("windup", position, {"id": enemy["id"], "target": target})

func _enemy_strike(enemy: Dictionary) -> void:
	var position: Vector2 = enemy["position"]
	var target: String = enemy["target"]
	var goal: Vector2 = player_position if target == "player" else WOUNDED if target == "ally" else BARRIER
	var offset := goal - position
	if offset.length() > 1.9 or (offset.length() > 0.01 and enemy["facing"].dot(offset.normalized()) < 0.30):
		_emit("miss", position, {"id": enemy["id"]}); return
	var force := 0.65 if assisted else 1.0
	if target == "player":
		if action == "evade" and action_clock < 0.32:
			_emit("evaded", player_position, {"id": enemy["id"]}); return
		var towards := (position - player_position).normalized()
		if guarding and facing.dot(towards) > 0.1:
			if guard_clock < (0.34 if assisted else 0.22):
				enemy["phase"] = "stunned"; enemy["clock"] = 0
				stamina = minf(100, stamina + 12)
				statistics["parries"] += 1
				_emit("parry", player_position, {"id": enemy["id"]}); hitstop = 0.075; return
			if stamina >= 26:
				stamina -= 26; health = maxf(0, health - 2 * force)
				statistics["blocks"] += 1; statistics["damage_taken"] += 2 * force
				_emit("block", player_position, {"id": enemy["id"]}); hitstop = 0.035; return
			stamina = 0; _emit("guard_break", player_position)
		health = maxf(0, health - 22 * force)
		statistics["damage_taken"] += 22 * force
		action = "hurt"; action_clock = 0; action_duration = 0.50
		guarding = false; charging = 0; rescue_progress = 0
		_emit("hurt", player_position, {"id": enemy["id"]}); hitstop = 0.045
	elif target == "ally" and not rescued:
		ally_health = maxf(0, ally_health - 18 * force)
		_emit("ally_hit", WOUNDED, {"id": enemy["id"]})
	elif target == "barrier":
		barrier_health = maxf(0, barrier_health - 19 * force)
		statistics["barrier_damage"] += 19 * force
		_emit("barrier_hit", BARRIER, {"id": enemy["id"]})

func _damage_enemy(enemy: Dictionary, amount: float, event: String) -> void:
	enemy["health"] = maxf(0, enemy["health"] - amount)
	enemy["phase"] = "stunned" if enemy["health"] > 0 else "down"
	enemy["clock"] = 0
	_emit(event, enemy["position"], {"id": enemy["id"], "heavy": heavy})
	if enemy["health"] <= 0:
		defeated += 1
		_emit("defeated", enemy["position"], {"id": enemy["id"]})

func _support_step(dt: float) -> void:
	if not supported: return
	support_clock += dt
	if helper_action == "waiting" and support_clock > 7.5:
		helper_action = "carrying"; helper_clock = 0; support_clock = 0
	if helper_action != "waiting":
		helper_clock += dt
		var t := clampf(helper_clock / 1.4, 0, 1)
		helper_position = Vector2(3.3, 2.2).lerp(Vector2(0.8, 2.0), t if helper_action == "carrying" else 1.0 - t)
		if helper_clock >= 1.4:
			if helper_action == "carrying":
				barrier_health = minf(120, barrier_health + 18)
				var opponent := nearest_enemy_from(helper_position, 2.15)
				if not opponent.is_empty(): _damage_enemy(opponent, 16, "support_hit")
				statistics["support_actions"] += 1
				_emit("support_brace", BARRIER)
				helper_action = "returning"; helper_clock = 0
			else: helper_action = "waiting"; helper_position = Vector2(3.3, 2.2)

func _rescue_step(dt: float, interacting: bool) -> void:
	if not wounded or rescued: return
	if interacting and player_position.distance_to(WOUNDED) < 1.7 and action in ["idle", "guard"]:
		rescue_progress += dt / (1.1 if supported else 1.8)
		if rescue_progress >= 1:
			rescued = true; rescue_progress = 1; statistics["rescues"] = 1
			_emit("rescued", WOUNDED)
	else: rescue_progress = maxf(0, rescue_progress - dt * 0.6)

func _move_position(position: Vector2, displacement: Vector2) -> Vector2:
	var result := position + displacement
	result.x = clampf(result.x, -5.0, 5.0); result.y = clampf(result.y, -8.5, 4.3)
	for obstacle in obstacles:
		if obstacle["health"] <= 0: continue
		var offset: Vector2 = result - obstacle["position"]
		var radius: float = obstacle["radius"] + 0.32
		if offset.length() < radius:
			result = obstacle["position"] + (offset.normalized() if offset.length() > 0.01 else Vector2.RIGHT) * radius
	return result

func _separate_bodies() -> void:
	for i in range(enemies.size()):
		if enemies[i]["health"] <= 0: continue
		var offset: Vector2 = enemies[i]["position"] - player_position
		if offset.length() < 0.64:
			enemies[i]["position"] = _move_position(enemies[i]["position"], (offset.normalized() if offset.length() > 0.01 else Vector2.RIGHT) * (0.64 - offset.length()))
		for j in range(i):
			if enemies[j]["health"] <= 0: continue
			offset = enemies[i]["position"] - enemies[j]["position"]
			if offset.length() < 0.72:
				enemies[i]["position"] = _move_position(enemies[i]["position"], (offset.normalized() if offset.length() > 0.01 else Vector2.LEFT) * (0.72 - offset.length()))

func nearest_enemy(distance: float = 100.0) -> Dictionary:
	return nearest_enemy_from(player_position, distance)

func nearest_enemy_from(position: Vector2, distance: float) -> Dictionary:
	var result: Dictionary = {}
	for enemy in enemies:
		var d: float = position.distance_to(enemy["position"])
		if enemy["health"] > 0 and d < distance: result = enemy; distance = d
	return result

func living_enemies() -> int:
	var result := 0
	for enemy in enemies:
		if enemy["health"] > 0: result += 1
	return result

func _fail(reason: String) -> void:
	status = "failed"; failure_reason = reason; guarding = false
	_emit("failed", player_position)

func _emit(kind: String, position: Vector2, extra: Dictionary = {}) -> void:
	var event := {"type": kind, "position": position, "seconds": elapsed}
	event.merge(extra, true); events.append(event)

func drain_events() -> Array[Dictionary]:
	var result := events.duplicate()
	events.clear(); return result

func result() -> Dictionary:
	if status != "victory": return {}
	var report := statistics.duplicate()
	report.merge({"version": VERSION, "gate": gate, "supported": supported, "assisted": assisted, "defeated": defeated, "rescued": rescued, "health": health, "barrier_health": barrier_health, "ally_health": ally_health, "elapsed": elapsed})
	return report

func restore_finished(report: Dictionary) -> bool:
	if report.get("defeated",0)!=ENEMY_COUNT or not report.get("rescued",false):return false
	configure(report.get("gate","east"),report.get("supported",false),report.get("assisted",false))
	status="victory";phase="dawn";defeated=ENEMY_COUNT;spawned=ENEMY_COUNT;wounded=true;rescued=true
	recovered=true
	health=float(report["health"]);barrier_health=float(report["barrier_health"]);ally_health=float(report["ally_health"]);elapsed=float(report["elapsed"])
	for key in statistics:statistics[key]=report.get(key,statistics[key])
	for id in range(ENEMY_COUNT):
		enemies.append({"id":id,"position":Vector2(-2.2+(id%3)*1.6,-3.5+(id/3.0)*1.4),"facing":Vector2(0,1),"health":0.0,"phase":"down","clock":1.5,"target":"player","target_position":player_position,"moving":false})
	return true

func snapshot() -> Dictionary:
	return {"status": status, "phase": phase, "elapsed": elapsed, "gate": gate, "supported": supported, "assisted": assisted, "player": [player_position.x, player_position.y], "health": health, "stamina": stamina, "barrier": barrier_health, "ally": ally_health, "wounded": wounded, "rescued": rescued, "rescue_progress": rescue_progress, "action": action, "action_clock": action_clock, "charging": charging, "spawned": spawned, "defeated": defeated, "statistics": statistics.duplicate(), "enemies": enemies.duplicate(true)}
