class_name TangheCampaign
extends RefCounted
## Sole authority for choices, memories, support and phase settlement.

const SCHEMA := 2
const ACT_PATHS: Array[String] = ["res://data/acts/01_palace.json", "res://data/acts/02_road.json", "res://data/acts/03_ningcun.json", "res://data/acts/04_watch.json", "res://data/acts/05_memories.json"]
const MEMORY_IDS := ["edict", "sandals", "stone_fragment", "folded_arrow"]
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
	state = {"schema": SCHEMA, "act_index": 0, "phase": "explore", "line": 0, "clues": [], "memories": [], "asked": [], "choices": {}, "flags": {}, "selected_gate": "", "gate_outcomes": {}, "ending": "", "final_answer": "", "visited": [], "read_id": "", "read_line": 0, "read_return": "explore", "result_beat": 0, "hold_progress": 0.0, "position": [0.0, 7.0], "yaw": 0.0, "play_seconds": 0.0}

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
				state["phase"] = "hold"
			4:
				state["final_answer"] = id
				state["ending"] = "friendship" if hidden_ending_unlocked() else id
				state["phase"] = "ending"
			_:
				if int(state["act_index"]) == 2 and id in ["return_stones", "listen"] and "stone_fragment" not in state["memories"]:
					state["memories"].append("stone_fragment")
				state["phase"] = "result"
		return true
	return false

func gate_supported(gate: String) -> bool:
	# SPEC: community_trust is narrative only; the removed legacy flag is inert.
	var flags: Dictionary = state["flags"]
	match gate:
		"east": return flags.get("east_support", false)
		"south": return flags.get("wang_fu", false) or flags.get("wang_returns", false)
		"north": return flags.get("imperial_aid", false)
	return false

func finish_watch() -> bool:
	if state["phase"] != "hold": return false
	for gate in ["east", "south", "north"]:
		state["gate_outcomes"][gate] = "held" if gate == state["selected_gate"] else "supported" if gate_supported(gate) else "overrun"
	if "wall_name" in state["clues"] and "folded_arrow" not in state["memories"]: state["memories"].append("folded_arrow")
	state["phase"] = "result"
	return true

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
	return entries

func restore(value: Variant) -> bool:
	if not value is Dictionary: return false
	var copy: Dictionary = value.duplicate(true)
	if copy.get("schema", 0) == 1:
		if not copy.get("choices") is Dictionary or not copy.get("flags") is Dictionary or not copy.get("asked") is Array or not copy.get("clues") is Array: return false
		var defaults := state.duplicate(true)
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
	for key in state:
		if not copy.has(key): return false
	for key in ["schema", "act_index", "line", "read_line", "result_beat"]:
		if not (copy[key] is int or copy[key] is float) or not is_finite(float(copy[key])) or float(copy[key]) != floorf(float(copy[key])): return false
	if int(copy["schema"]) != SCHEMA or int(copy["act_index"]) < 0 or int(copy["act_index"]) >= acts.size(): return false
	for key in ["clues", "memories", "asked", "visited"]:
		if not copy[key] is Array: return false
		for item in copy[key]:
			if not item is String: return false
	for key in ["choices", "flags", "gate_outcomes"]:
		if not copy[key] is Dictionary: return false
	for key in ["phase", "selected_gate", "ending", "final_answer", "read_id", "read_return"]:
		if not copy[key] is String: return false
	if copy["phase"] not in ["explore", "reading", "dialogue", "decision", "hold", "result", "ending"]: return false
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
	if copy["phase"] == "hold" and (int(copy["act_index"]) != 3 or copy["selected_gate"] not in ["east", "south", "north"]): return false
	if copy["phase"] == "result" and not copy["choices"].has(act["id"]): return false
	if copy["phase"] == "ending" and (int(copy["act_index"]) != 4 or not ENDINGS.has(copy["ending"])): return false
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
	return true

func _legacy_line(act_id: String, index: int) -> int:
	var lines: Array = narrative.book.get("acts", {}).get(act_id, {}).get("dialogue", [])
	for i in range(lines.size()):
		if lines[i].get("original", -1) == index: return i
	return 0
