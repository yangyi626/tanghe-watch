class_name TangheCampaign
extends RefCounted
## Sole authority for choices, memories, support and phase settlement.

const SCHEMA := 4
const ACT_PATHS: Array[String] = ["res://data/acts/01_palace.json", "res://data/acts/02_road.json", "res://data/acts/03_ningcun.json", "res://data/acts/04_watch.json", "res://data/acts/05_memories.json"]
const MEMORY_IDS := ["edict", "sandals", "stone_fragment", "folded_arrow"]
const DRAGON_CHARS := ["天", "下", "太", "平"]
const ENDINGS := {
	"lights": {"title": "守望万家灯火", "text": "一盏灯亮了。然后是一条街，是整座城。\n城里的人，终于能睡一个安稳觉。"},
	"retire": {"title": "功成身退", "text": "史书里留下了汤和的名字。\n他记得的，却是那些没有被写进史书的人。"},
	"alone": {"title": "孤城独守", "text": "守住的地方亮着灯。\n那些没能及时赶到的地方，也一直留在心里。"},
	"friendship": {"title": "情义长存", "text": "朱元璋坐在床边。两个人什么都没说。\n窗外是宁村所的城墙，灯火亮着。\n\n他守住了城，也守住了这段情义。"}
}

var acts: Array[Dictionary] = []
var narrative := TangheNarrative.new()
var state: Dictionary = {}

func _init() -> void:
	for path in ACT_PATHS:
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if value is Dictionary:
			acts.append(value)
	reset()

func reset() -> void:
	state = _initial_state()

func _initial_state() -> Dictionary:
	return {"schema": SCHEMA, "act_index": 0, "phase": "explore", "line": 0, "clues": [], "memories": [], "asked": [], "choices": {}, "flags": {}, "selected_gate": "", "gate_outcomes": {}, "ending": "", "final_answer": "", "visited": [], "read_id": "", "read_line": 0, "read_return": "explore", "result_beat": 0, "hold_progress": 0.0, "position": [0.0, 7.0], "yaw": 0.0, "play_seconds": 0.0, "assist_mode": false, "encounter": {}, "combat_report": {}, "work_task": {}, "dragon_char": 0}

func current_act() -> Dictionary:
	return narrative.act(acts[int(state["act_index"])], state)

func find_interaction(id: String) -> Dictionary:
	for point in current_act()["interactions"]:
		if point["id"] == id:
			return point
	return {}

func accessible(point: Dictionary) -> bool:
	return not point.has("requires_memory") or point["requires_memory"] in state["memories"]

func collect(id: String) -> bool:
	var point := find_interaction(id)
	if point.is_empty() or point["kind"] not in ["clue", "memory"] or not accessible(point) or id in state["clues"]:
		return false
	state["clues"].append(id)
	var memory: String = point.get("memory", "")
	if not memory.is_empty() and memory not in state["memories"]:
		state["memories"].append(memory)
	return true

func interact(id: String) -> bool:
	if state["phase"] not in ["explore", "dialogue", "decision"]:
		return false
	var point := find_interaction(id)
	if point.is_empty() or not accessible(point):
		return false
	if id not in state["visited"]:
		state["visited"].append(id)
	if point["kind"] == "story":
		return begin_dialogue() or state["phase"] in ["dialogue", "decision"]
	if point["kind"] in ["clue", "memory"]:
		collect(id)
	state["read_return"] = state["phase"]
	state["read_id"] = id
	state["read_line"] = 0
	state["phase"] = "reading"
	return true

func begin_dialogue() -> bool:
	if state["phase"] != "explore":
		return false
	state["phase"] = "dialogue"
	return true

func reading_lines() -> Array:
	return narrative.reading(find_interaction(state["read_id"]), state)

func current_line() -> Dictionary:
	if state["phase"] == "reading":
		var reading := reading_lines()
		return reading[clampi(int(state["read_line"]), 0, reading.size() - 1)]
	var lines: Array = current_act()["dialogue"]
	var result: Dictionary = lines[clampi(int(state["line"]), 0, lines.size() - 1)].duplicate(true)
	var key := "%s:%d" % [current_act()["id"], int(state["line"])]
	if key in state["asked"]:
		result["text"] += "\n\n" + result.get("reply", "")
	return result

func ask() -> String:
	if state["phase"] != "dialogue": return ""
	var line := current_line()
	var key := "%s:%d" % [current_act()["id"], int(state["line"])]
	if not line.has("probe") or key in state["asked"]: return ""
	state["asked"].append(key)
	return line["reply"]

func next_line() -> bool:
	if state["phase"] == "reading":
		if int(state["read_line"]) + 1 < reading_lines().size(): state["read_line"] += 1
		else: state["phase"] = state["read_return"]
		return true
	if state["phase"] != "dialogue": return false
	if int(state["line"]) + 1 < current_act()["dialogue"].size(): state["line"] += 1
	else: state["phase"] = "decision"
	return true

func previous_line() -> void:
	if state["phase"] == "reading": state["read_line"] = maxi(0, int(state["read_line"]) - 1)
	elif state["phase"] == "dialogue": state["line"] = maxi(0, int(state["line"]) - 1)

func choice_available(choice: Dictionary) -> bool:
	if choice.has("requires_clue") and choice["requires_clue"] not in state["clues"]: return false
	return not choice.get("requires_loss", false) or has_loss()

func choose(id: String) -> bool:
	if state["phase"] != "decision": return false
	for choice in current_act()["choices"]:
		if choice["id"] != id or not choice_available(choice): continue
		state["choices"][current_act()["id"]] = id
		state["flags"].merge(choice.get("flags", {}), true)
		state["result_beat"] = 0
		match int(state["act_index"]):
			3:
				state["selected_gate"] = id
				state["hold_progress"] = 0.0
				state["encounter"] = {"version": 1, "gate": id, "attempt": 0, "status": "ready"}
				state["combat_report"] = {}
				state["phase"] = "combat_ready"
			4:
				state["final_answer"] = id
				state["ending"] = "friendship" if hidden_ending_unlocked() else id
				state["phase"] = "ending"
			_:
				if int(state["act_index"]) == 2 and id in ["return_stones", "listen"]:
					state["work_task"] = {"version":1,"choice":id,"step":0,"status":"active"}
					state["phase"] = "work"
				else:state["phase"] = "result"
		return true
	return false

func finish_community_work(work: TangheCommunityWork) -> bool:
	if state["phase"] != "work" or work == null or work.status != "complete":return false
	if work.choice != state["choices"].get("ningcun","") or work.step != (2 if work.choice == "return_stones" else 3):return false
	state["work_task"] = work.checkpoint()
	if "stone_fragment" not in state["memories"]:state["memories"].append("stone_fragment")
	state["phase"] = "result"
	return true

func gate_supported(gate: String) -> bool:
	# SPEC: community_trust is narrative only; the removed legacy flag is inert.
	var flags: Dictionary = state["flags"]
	match gate:
		"east": return flags.get("east_support", false)
		"south": return flags.get("wang_fu", false) or flags.get("wang_returns", false)
		"north": return flags.get("imperial_aid", false)
	return false

func begin_watch() -> bool:
	if state["phase"] != "combat_ready": return false
	state["phase"] = "combat"
	state["encounter"]["status"] = "active"
	state["encounter"]["attempt"] += 1
	return true

func retry_watch(battle: TangheGuardEncounter) -> bool:
	if state["phase"] != "combat" or battle == null or battle.status != "failed" or battle.gate != state["selected_gate"]: return false
	state["phase"] = "combat_ready"
	state["encounter"]["status"] = "ready"
	return true

func finish_watch(battle: TangheGuardEncounter = null) -> bool:
	# An elapsed timer, a held key or a fabricated result cannot settle the new encounter.
	if state["phase"] != "combat" or battle == null or battle.status != "victory": return false
	if battle.gate != state["selected_gate"] or battle.supported != gate_supported(battle.gate): return false
	if battle.defeated != TangheGuardEncounter.ENEMY_COUNT or not battle.rescued or battle.health <= 0 or battle.barrier_health <= 0: return false
	state["combat_report"] = battle.result()
	state["encounter"]["status"] = "complete"
	state["flags"]["rescued_defender"] = true
	for gate in ["east", "south", "north"]:
		state["gate_outcomes"][gate] = "held" if gate == state["selected_gate"] else "supported" if gate_supported(gate) else "overrun"
	if "wall_name" in state["clues"] and "folded_arrow" not in state["memories"]: state["memories"].append("folded_arrow")
	state["phase"] = "dragon_dance"
	state["dragon_char"] = 0
	return true

func advance_dragon(char_confirmed: int) -> bool:
	## Called when the overhead camera has shown the char at index char_confirmed.
	if state["phase"] != "dragon_dance": return false
	state["dragon_char"] = char_confirmed + 1
	var node_count := dragon_node_count()
	if state["dragon_char"] >= mini(DRAGON_CHARS.size(), node_count):
		state["phase"] = "result"
		state["result_beat"] = 0
		state["choices"]["watch"] = state["selected_gate"]
	return true

func dragon_node_count() -> int:
	## One node per supported gate plus the player's own. Minimum 1, maximum 4.
	var count := 1
	for gate in ["east", "south", "north"]:
		if gate_supported(gate): count += 1
	return mini(count, 4)

func has_loss() -> bool:
	return "overrun" in state["gate_outcomes"].values()

func hidden_ending_unlocked() -> bool:
	if state["choices"].get("palace", "") != "show_edict": return false
	for id in MEMORY_IDS:
		if id not in state["memories"]: return false
	return true

func result_lines() -> Array:
	return narrative.result_beats(current_act()["id"], state["choices"].get(current_act()["id"], ""), state)

func result_text() -> String:
	if int(state["act_index"]) == 3:
		var parts: Array[String] = ["天亮了，海上的船影退去了。"]
		var names := {"east": "东门", "south": "南门", "north": "北门"}
		for gate in ["east", "south", "north"]:
			var outcome: String = state["gate_outcomes"].get(gate, "overrun")
			parts.append(names[gate] + "：" + {"held": "你亲自守住了。", "supported": "你曾经帮过的人，替你守住了。", "overrun": "外墙一度被突破，守军退入内街；天亮后仍要重筑。"}[outcome])
		parts.append("守住城的人也有伤、有疲惫，还有等不到的消息。天亮不是一切都回到了从前。")
		if not state["combat_report"].is_empty() and not state["combat_report"].get("legacy_hold", false):
			parts.append("你把受伤的守军接回了内街。五名来敌退下城墙，身后的灯还亮着。")
			if state["combat_report"].get("support_actions", 0) > 0:
				parts.append("你曾经帮助过的人，在交战时搬来挡板，替你挡住了侧面。")
			if state["combat_report"].get("barrier_damage", 0) > 0:
				parts.append("被砍开的木板仍躺在脚边。明天要补的，是真正受损的墙。")
		return "\n".join(parts)
	for choice in current_act()["choices"]:
		if choice["id"] == state["choices"].get(current_act()["id"], ""): return choice["result"]
	return ""

func advance() -> bool:
	if state["phase"] != "result" or int(state["act_index"]) >= acts.size() - 1: return false
	state["act_index"] += 1
	state["phase"] = "explore"
	state["line"] = 0
	state["position"] = [0.0, 7.0]
	state["yaw"] = 0.0
	return true

func journal() -> Array:
	var entries: Array = []
	for index in range(int(state["act_index"]) + 1):
		var act := narrative.act(acts[index], state)
		for point in act["interactions"]:
			if point["id"] in state["visited"] and point["kind"] != "story":
				var paragraphs: Array[String] = []
				for line in narrative.reading(point, state): paragraphs.append(line["text"])
				entries.append({"title": "第%s幕 · %s" % [act["number"], point["label"]], "text": "\n\n".join(paragraphs)})
		for choice in act["choices"]:
			if choice["id"] == state["choices"].get(act["id"], ""):
				entries.append({"title": "第%s幕 · 我的决定" % act["number"], "text": choice["label"] + "\n" + choice["result"]})
	if not state["combat_report"].is_empty() and not state["combat_report"].get("legacy_hold", false):
		entries.append({"title": "守城那夜 · 亲手留下的结果", "text": "你守住了%s，并把伤者接回内街。\n%s" % [TangheGuardEncounter.GATE_NAMES[state["selected_gate"]], "曾经相助的人搬来了挡板。" if state["combat_report"].get("support_actions", 0) > 0 else "这一处，你亲自挡下了来敌。"]})
	return entries

func restore(value: Variant) -> bool:
	if not value is Dictionary: return false
	var copy: Dictionary = value.duplicate(true)
	var schema: Variant = copy.get("schema", 0)
	if not (schema is int or schema is float) or not is_finite(float(schema)) or float(schema) != floorf(float(schema)): return false
	var old_schema := int(schema)
	if copy.get("schema", 0) == 1:
		if not copy.get("choices") is Dictionary or not copy.get("flags") is Dictionary or not copy.get("asked") is Array or not copy.get("clues") is Array: return false
		var defaults := _initial_state()
		defaults.merge(copy, true)
		copy = defaults
		copy["schema"] = SCHEMA
		copy["visited"] = copy.get("clues", []).duplicate()
		var legacy_index: int = int(copy.get("act_index", -1))
		if legacy_index >= 0 and legacy_index < acts.size():
			copy["line"] = _legacy_line(acts[legacy_index]["id"], int(copy.get("line", 0)))
		var asked: Array = []
		for key in copy["asked"]:
			if key is String and key.count(":") == 1:
				var parts: PackedStringArray = key.split(":")
				asked.append(parts[0] + ":" + str(_legacy_line(parts[0], int(parts[1]))))
		copy["asked"] = asked
		if copy["choices"].get("ningcun", "") == "listen":
			copy["flags"]["east_support"] = true
			copy["flags"]["community_trust"] = true
		copy["flags"].erase("all_neighbors")
	elif old_schema in [2,3]:
		var defaults := _initial_state()
		defaults.merge(copy, true)
		copy = defaults
		copy["schema"] = SCHEMA
	if old_schema in [1, 2] and copy.get("selected_gate", "") in ["east", "south", "north"]:
		if copy.get("phase", "") == "hold":
			copy["phase"] = "combat_ready"
			copy["encounter"] = {"version": 1, "gate": copy["selected_gate"], "attempt": 0, "status": "ready"}
			copy["hold_progress"] = 0.0
		elif not copy.get("gate_outcomes", {}).is_empty():
			# Old finished stories remain valid; they are never labelled as new combat evidence.
			copy["encounter"] = {"version": 1, "gate": copy["selected_gate"], "attempt": 0, "status": "legacy"}
			copy["combat_report"] = {"legacy_hold": true}
	for key in state:
		if not copy.has(key): return false
	for key in ["schema", "act_index", "line", "read_line", "result_beat"]:
		if not (copy[key] is int or copy[key] is float) or not is_finite(float(copy[key])) or float(copy[key]) != floorf(float(copy[key])): return false
	if int(copy["schema"]) != SCHEMA or int(copy["act_index"]) < 0 or int(copy["act_index"]) >= acts.size(): return false
	for key in ["clues", "memories", "asked", "visited"]:
		if not copy[key] is Array: return false
		for item in copy[key]:
			if not item is String: return false
	for key in ["choices", "flags", "gate_outcomes", "encounter", "combat_report", "work_task"]:
		if not copy[key] is Dictionary: return false
	for key in ["phase", "selected_gate", "ending", "final_answer", "read_id", "read_return"]:
		if not copy[key] is String: return false
	if copy["phase"] not in ["explore", "reading", "dialogue", "decision", "work", "combat_ready", "combat", "result", "ending", "dragon_dance"]: return false
	if not copy["assist_mode"] is bool: return false
	for flag in copy["flags"]:
		if not copy["flags"][flag] is bool: return false
	for story in acts:
		if not copy["choices"].has(story["id"]): continue
		var known := false
		for choice in story["choices"]:
			if choice["id"] == copy["choices"][story["id"]]: known = true
		if not known: return false
	var act := narrative.act(acts[int(copy["act_index"])], copy)
	if int(copy["line"]) < 0 or int(copy["line"]) >= act["dialogue"].size(): return false
	if copy["phase"] == "reading":
		var found := false
		for point in act["interactions"]:
			if point["id"] == copy["read_id"]: found = int(copy["read_line"]) >= 0 and int(copy["read_line"]) < narrative.reading(point, copy).size()
		if not found or copy["read_return"] not in ["explore", "dialogue", "decision"]: return false
	if copy["phase"] in ["combat", "combat_ready"]:
		if int(copy["act_index"]) != 3 or copy["selected_gate"] not in ["east", "south", "north"] or copy["choices"].get("watch", "") != copy["selected_gate"]: return false
		if copy["encounter"].get("status", "") not in ["ready", "active"]: return false
	if not _valid_encounter(copy): return false
	if not _valid_work(copy):return false
	if copy["phase"] == "result" and not copy["choices"].has(act["id"]): return false
	if copy["phase"] == "ending" and (int(copy["act_index"]) != 4 or not ENDINGS.has(copy["ending"])): return false
	if copy["phase"] == "dragon_dance" and int(copy["act_index"]) != 3: return false
	for gate in copy["gate_outcomes"]:
		if gate not in ["east", "south", "north"] or copy["gate_outcomes"][gate] not in ["held", "supported", "overrun"]: return false
	if not copy["position"] is Array or copy["position"].size() != 2: return false
	for n in copy["position"]:
		if not (n is int or n is float) or not is_finite(float(n)) or absf(float(n)) > 30: return false
	for key in ["hold_progress", "yaw", "play_seconds"]:
		if not (copy[key] is int or copy[key] is float) or not is_finite(float(copy[key])): return false
	if float(copy["hold_progress"]) < 0 or float(copy["hold_progress"]) > 120: return false
	if int(copy["read_line"]) < 0 or int(copy["result_beat"]) < 0: return false
	copy["flags"].erase("all_neighbors")
	state = copy
	for key in ["schema", "act_index", "line", "read_line", "result_beat"]: state[key] = int(state[key])
	if state.has("dragon_char"): state["dragon_char"] = int(state.get("dragon_char", 0))
	if state["phase"] == "combat":
		# Reload the whole guarded-gate encounter, preserving story and attempts.
		state["phase"] = "combat_ready"
		state["encounter"]["status"] = "ready"
	return true

func _valid_encounter(copy: Dictionary) -> bool:
	var encounter: Dictionary = copy["encounter"]
	if not encounter.is_empty():
		if copy["selected_gate"] not in ["east","south","north"] or copy["choices"].get("watch","")!=copy["selected_gate"]:return false
		if encounter.get("version", 0) != 1 or encounter.get("gate", "") != copy["selected_gate"]: return false
		var attempts: Variant = encounter.get("attempt", -1)
		if not (attempts is int or attempts is float) or not is_finite(float(attempts)) or float(attempts) != floorf(float(attempts)) or attempts < 0 or attempts > 100000: return false
		if encounter.get("status", "") not in ["ready", "active", "complete", "legacy"]: return false
	var report: Dictionary = copy["combat_report"]
	if report.is_empty():
		return encounter.get("status", "") not in ["complete", "legacy"]
	if report.get("legacy_hold", false): return report.size() == 1 and report["legacy_hold"] is bool and encounter.get("status", "") == "legacy"
	if encounter.get("status", "") != "complete" or report.get("version", 0) != 1 or report.get("gate", "") != copy["selected_gate"]: return false
	if report.get("defeated", 0) != TangheGuardEncounter.ENEMY_COUNT or report.get("rescues", 0) != 1 or report.get("rescued", false) != true: return false
	for key in ["rescued", "supported", "assisted"]:
		if not report.get(key) is bool: return false
	var flags:Dictionary=copy["flags"]
	var expected:bool=flags.get("east_support",false) if copy["selected_gate"]=="east" else flags.get("wang_fu",false) or flags.get("wang_returns",false) if copy["selected_gate"]=="south" else flags.get("imperial_aid",false)
	if report["supported"]!=expected:return false
	for key in ["health", "barrier_health", "ally_health", "elapsed", "damage_taken", "barrier_damage", "hits", "blocks", "parries", "evades", "support_actions"]:
		var number: Variant = report.get(key)
		if not (number is int or number is float) or not is_finite(float(number)) or float(number) < 0 or float(number) > 100000: return false
	return report["health"] > 0 and report["barrier_health"] > 0 and report["ally_health"] > 0

func _valid_work(copy: Dictionary) -> bool:
	var work: Dictionary = copy["work_task"]
	if work.is_empty():return copy["phase"] != "work"
	var choice: String = copy["choices"].get("ningcun","")
	if choice not in ["return_stones","listen"] or work.get("choice","") != choice or work.get("version",0) != 1:return false
	var step: Variant = work.get("step",-1)
	var total := 2 if choice == "return_stones" else 3
	if not (step is int or step is float) or not is_finite(float(step)) or float(step) != floorf(float(step)) or step < 0 or step > total:return false
	if work.get("status","") not in ["active","complete"]:return false
	if (step == total) != (work["status"] == "complete"):return false
	if copy["phase"] == "work":return int(copy["act_index"]) == 2 and work["status"] == "active"
	return work["status"] == "complete"

func _legacy_line(act_id: String, index: int) -> int:
	var lines: Array = narrative.book.get("acts", {}).get(act_id, {}).get("dialogue", [])
	for i in range(lines.size()):
		if lines[i].get("original", -1) == index: return i
	return 0
