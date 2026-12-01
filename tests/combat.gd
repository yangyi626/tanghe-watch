extends SceneTree
const Driver = preload("res://tests/combat_driver.gd")
var passed := 0
var failed := 0

func _initialize() -> void:call_deferred("run")
func check(name: String, condition: bool) -> void:
	if condition:passed += 1
	else:failed += 1;printerr("FAIL: ",name)

func encounter(support: bool = false, assist: bool = false) -> TangheGuardEncounter:
	var battle := TangheGuardEncounter.new();battle.configure("east",support,assist);battle.begin();return battle

func run() -> void:
	var idle := encounter()
	for i in range(1800):idle.advance(1.0/60.0,{})
	check("standing idle loses the actual encounter",idle.status == "failed" and idle.defeated == 0)
	var aided_idle := encounter(true,true)
	for i in range(3600):aided_idle.advance(1.0/60.0,{})
	check("support and assistance do not win without the player",aided_idle.status == "failed")
	var distant := encounter()
	for i in range(20):distant.advance(1.0/60.0,{"attack":i==0})
	check("swing outside range causes no damage",distant.statistics["hits"] == 0)
	var connected := encounter()
	# Controlled proximity fixture checks one attack window, independently of the driver.
	connected.enemies[0]["position"] = Vector2(0,-1.7)
	connected.enemies[1]["position"] = Vector2(4,-7)
	for i in range(38):connected.advance(1.0/60.0,{"attack":i==0})
	check("single window damages the opponent once",connected.statistics["hits"] == 1 and connected.enemies[0]["health"] == 45)
	check("attack consumes stamina and has recovery",connected.stamina < 100)
	var guard := encounter()
	guard.enemies[0]["position"] = Vector2(0,-1.6)
	guard.enemies[1]["position"] = Vector2(4,-7)
	for i in range(90):guard.advance(1.0/60.0,{"guard":true})
	check("held guard costs stamina and takes reduced damage",guard.statistics["blocks"] > 0 and guard.health > 90 and guard.stamina < 95)
	var parry := encounter()
	parry.enemies[0]["position"] = Vector2(0,-1.6)
	parry.enemies[1]["position"] = Vector2(4,-7)
	for i in range(60):parry.advance(1.0/60.0,{"guard":i>=38})
	check("timed guard staggers the attacker",parry.statistics["parries"] == 1 and parry.enemies[0]["phase"] == "stunned")
	var evade := encounter()
	evade.enemies[0]["position"] = Vector2(0,-1.6);evade.enemies[0]["phase"] = "windup";evade.enemies[0]["clock"] = 0.70
	evade.enemies[1]["position"] = Vector2(4,-7)
	for i in range(9):evade.advance(1.0/60.0,{"evade":i==0,"move":Vector2.RIGHT})
	var evaded_hit := false
	for event in evade.drain_events():
		if event["type"] == "evaded":evaded_hit = true
	check("evade protects against an in-range attack",evaded_hit and evade.health == 100 and evade.statistics["evades"] == 1)
	check("evade costs stamina",evade.stamina < 90)
	var collision := encounter()
	collision.player_position = Vector2(2.5,0)
	for i in range(20):collision.advance(1.0/60.0,{"move":Vector2.RIGHT})
	check("movement respects intact wood collision",collision.player_position.x < 2.9)
	var charged := encounter()
	charged.enemies[0]["position"] = Vector2(0,-1.6);charged.enemies[0]["phase"] = "recover";charged.enemies[0]["clock"] = -2.0
	charged.enemies[1]["position"] = Vector2(4,-7)
	for i in range(72):charged.advance(1.0/60.0,{"charge":true})
	for i in range(40):charged.advance(1.0/60.0,{})
	check("held and released charge makes a stronger actual hit",charged.heavy and charged.enemies[0]["health"] < 20 and charged.statistics["hits"] == 1)
	var wood := encounter()
	wood.obstacles[0]["position"] = Vector2(0,-1.7)
	for i in range(72):wood.advance(1.0/60.0,{"charge":true})
	for i in range(40):wood.advance(1.0/60.0,{})
	check("heavy attack breaks an in-range wood obstacle",wood.obstacles[0]["health"] == 0)
	var assisted := encounter(false,true)
	check("assist mode widens timing without changing story support",assisted.assisted and not assisted.supported)
	var unsupported := encounter()
	check("operation and rescue can win without support",Driver.finish(unsupported))
	check("victory requires five opponents and an actual rescue",unsupported.defeated == 5 and unsupported.rescued and unsupported.statistics["rescues"] == 1)
	check("no phantom support actions",unsupported.statistics["support_actions"] == 0)
	var supported := encounter(true)
	check("operation and rescue can win with support",Driver.finish(supported))
	check("earlier help causes real supporting action",supported.statistics["support_actions"] > 0)
	var c := TangheCampaign.new()
	c.state["act_index"] = 3;c.state["phase"] = "decision"
	check("gate choice starts a checkpoint",c.choose("east") and c.state["phase"] == "combat_ready")
	check("no elapsed-key settlement bypass",not c.finish_watch())
	check("failed or wrong-gate encounter cannot settle",c.begin_watch() and not c.finish_watch(idle))
	var snapshot := c.state.duplicate(true)
	var restored := TangheCampaign.new()
	check("active save restores the encounter checkpoint",restored.restore(JSON.parse_string(JSON.stringify(snapshot))) and restored.state["phase"] == "combat_ready" and restored.state["encounter"]["attempt"] == 1)
	check("failure retry retains story",c.retry_watch(idle) and c.state["choices"]["watch"] == "east")
	check("completed real encounter settles exactly once",c.begin_watch() and c.finish_watch(unsupported) and not c.finish_watch(unsupported))
	check("actual result persists through JSON",restored.restore(JSON.parse_string(JSON.stringify(c.state))) and restored.state["combat_report"]["rescues"] == 1)
	var malformed := c.state.duplicate(true);malformed["combat_report"]["health"] = "healthy"
	check("malformed combat report rejected",not restored.restore(malformed))
	malformed = c.state.duplicate(true);malformed["encounter"]["attempt"] = 1.5
	check("fractional attempt count rejected",not restored.restore(malformed))
	var old := snapshot.duplicate(true);old["schema"] = 2;old["phase"] = "hold";old["hold_progress"] = 9.99
	old.erase("encounter");old.erase("combat_report");old.erase("assist_mode")
	check("legacy hold save cannot skip combat",restored.restore(old) and restored.state["phase"] == "combat_ready" and restored.state["gate_outcomes"].is_empty())
	check("local hitstop never changes engine time scale",Engine.time_scale == 1.0)
	print("TangHe combat: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
