class_name TangheCampaign
extends RefCounted
## Owns all narrative state. World and UI code never grant or change story decisions.

const SCHEMA := 1

const ACT_PATHS: Array[String] = [
	"res://data/acts/01_palace.json",
	"res://data/acts/02_road.json",
	"res://data/acts/03_ningcun.json",
	"res://data/acts/04_watch.json",
	"res://data/acts/05_memories.json",
]

const ENDINGS: Dictionary = {
	"lights": {
		"title": "守望万家灯火",
		"text": "天色暗下来，一盏灯亮了。然后是一条街，是整座城。\n你望见过他们，也守住了他们。"
	},
	"retire": {
		"title": "功成身退",
		"text": "史书翻过一页，留下汤和的名字。\n那些没有写进史书的人，仍记得有人为他们停下过脚步。"
	},
	"alone": {
		"title": "孤城独守",
		"text": "汤和望着窗外，没有再说话。\n守住的地方亮着灯，没能赶到的地方，也一直留在心里。"
	},
	"friendship": {
		"title": "情义长存",
		"text": "朱元璋坐在床边。两个人什么都没说。\n窗外是宁村所的城墙，灯火亮着。\n\n他守住了城，也守住了这段情义。"
	},
}

var acts: Array[Dictionary] = []
var state: Dictionary = {}

func _init() -> void:
	acts = _load_acts()
	reset()

func _load_acts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for path in ACT_PATHS:
		var text := FileAccess.get_file_as_string(path)
		if text.is_empty():
			push_error("TangheCampaign: cannot read %s" % path)
			continue
		var parsed: Variant = JSON.parse_string(text)
		if not parsed is Dictionary:
			push_error("TangheCampaign: invalid JSON in %s" % path)
			continue
		result.append(parsed)
	return result

func reset() -> void:
	state = {
		"schema": SCHEMA,
		"act_index": 0,
		"phase": "explore",
		"line": 0,
		"clues": [],
		"memories": [],
		"asked": [],
		"choices": {},
		"flags": {},
		"selected_gate": "",
		"gate_outcomes": {},
		"ending": "",
		"final_answer": "",
	}

func current_act() -> Dictionary:
	return acts[int(state["act_index"])]

func find_interaction(id: String) -> Dictionary:
	for point in current_act()["interactions"]:
		if point["id"] == id:
			return point
	return {}

func collect(id: String) -> bool:
	var point := find_interaction(id)
	if point.is_empty() or point["kind"] not in ["clue", "memory"]:
		return false
	if id in state["clues"]:
		return false
	if point.has("requires_memory") and point["requires_memory"] not in state["memories"]:
		return false
	state["clues"].append(id)
	var memory: String = point.get("memory", "")
	if not memory.is_empty() and memory not in state["memories"]:
		state["memories"].append(memory)
	return true

func begin_dialogue() -> bool:
	if state["phase"] != "explore":
		return false
	state["phase"] = "dialogue"
	return true

func current_line() -> Dictionary:
	var lines: Array = current_act()["dialogue"]
	return lines[clampi(int(state["line"]), 0, lines.size() - 1)]

func ask() -> String:
	if state["phase"] != "dialogue":
		return ""
	var line := current_line()
	var key := "%s:%s" % [current_act()["id"], state["line"]]
	if not line.has("probe") or key in state["asked"]:
		return ""
	state["asked"].append(key)
	return line["reply"]

func next_line() -> bool:
	if state["phase"] != "dialogue":
		return false
	if int(state["line"]) + 1 < current_act()["dialogue"].size():
		state["line"] = int(state["line"]) + 1
	else:
		state["phase"] = "decision"
	return true

func choice_available(choice: Dictionary) -> bool:
	if choice.has("requires_clue") and choice["requires_clue"] not in state["clues"]:
		return false
	if choice.get("requires_loss", false) and not has_loss():
		return false
	return true

func choose(id: String) -> bool:
	if state["phase"] != "decision":
		return false
	for choice in current_act()["choices"]:
		if choice["id"] != id:
			continue
		if not choice_available(choice):
			return false
		state["choices"][current_act()["id"]] = id
		state["flags"].merge(choice.get("flags", {}), true)
		var idx := int(state["act_index"])
		if idx == 3:
			# Act 4: pick which gate to hold.
			state["selected_gate"] = id
			state["phase"] = "hold"
		elif idx == 4:
			# Act 5: final answer decides the ending.
			state["final_answer"] = id
			state["ending"] = "friendship" if hidden_ending_unlocked() else id
			state["phase"] = "ending"
		else:
			# Acts 1-3: apply memory side-effects, then show result.
			if idx == 2 and id in ["return_stones", "listen"]:
				if "stone_fragment" not in state["memories"]:
					state["memories"].append("stone_fragment")
			state["phase"] = "result"
		return true
	return false

func gate_supported(gate: String) -> bool:
	var flags: Dictionary = state["flags"]
	if flags.get("all_neighbors", false):
		return true
	match gate:
		"east":  return flags.get("east_support", false)
		"south": return flags.get("wang_fu", false) or flags.get("wang_returns", false)
		"north": return flags.get("imperial_aid", false)
	return false

func finish_watch() -> bool:
	if state["phase"] != "hold":
		return false
	for gate in ["east", "south", "north"]:
		if gate == state["selected_gate"]:
			state["gate_outcomes"][gate] = "held"
		elif gate_supported(gate):
			state["gate_outcomes"][gate] = "supported"
		else:
			state["gate_outcomes"][gate] = "overrun"
	# Wall clue unlocks folded_arrow memory retroactively.
	if "wall_name" in state["clues"] and "folded_arrow" not in state["memories"]:
		state["memories"].append("folded_arrow")
	state["phase"] = "result"
	return true

func has_loss() -> bool:
	return "overrun" in state["gate_outcomes"].values()

func hidden_ending_unlocked() -> bool:
	if state["choices"].get("palace", "") != "show_edict":
		return false
	for id in ["edict", "sandals", "stone_fragment", "folded_arrow"]:
		if id not in state["memories"]:
			return false
	return true

func result_text() -> String:
	if int(state["act_index"]) == 3:
		var parts: Array[String] = ["天亮了，海上的船影退去了。"]
		var names := {"east": "东门", "south": "南门", "north": "北门"}
		for gate in ["east", "south", "north"]:
			var outcome: String = state["gate_outcomes"].get(gate, "overrun")
			parts.append(names[gate] + "：" + {
				"held": "你亲自守住了。",
				"supported": "你曾帮过的人，在那里等你。",
				"overrun": "一度失守，留下了没能及时赶到的遗憾。",
			}[outcome])
		return "\n".join(parts)
	for choice in current_act()["choices"]:
		if choice["id"] == state["choices"].get(current_act()["id"], ""):
			return choice["result"]
	return ""

func advance() -> bool:
	if state["phase"] != "result" or int(state["act_index"]) >= acts.size() - 1:
		return false
	state["act_index"] = int(state["act_index"]) + 1
	state["phase"] = "explore"
	state["line"] = 0
	return true

func restore(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var required := ["schema", "act_index", "line", "phase", "clues", "memories",
			"asked", "choices", "flags", "selected_gate", "gate_outcomes", "ending", "final_answer"]
	for key in required:
		if not value.has(key):
			return false
	for key in ["schema", "act_index", "line"]:
		if not (value[key] is int or value[key] is float):
			return false
	if int(value["schema"]) != SCHEMA:
		return false
	var idx := int(value["act_index"])
	if idx < 0 or idx >= acts.size():
		return false
	for key in ["clues", "memories", "asked"]:
		if not value[key] is Array:
			return false
		for item in value[key]:
			if not item is String:
				return false
	for key in ["choices", "flags", "gate_outcomes"]:
		if not value[key] is Dictionary:
			return false
	for key in ["phase", "selected_gate", "ending", "final_answer"]:
		if not value[key] is String:
			return false
	if value["phase"] not in ["explore", "dialogue", "decision", "hold", "result", "ending"]:
		return false
	var act: Dictionary = acts[idx]
	var line_count: int = act["dialogue"].size()
	if int(value["line"]) < 0 or int(value["line"]) >= line_count:
		return false
	if value["phase"] == "hold" and (idx != 3 or value["selected_gate"] not in ["east", "south", "north"]):
		return false
	if value["phase"] == "ending" and (idx != 4 or not ENDINGS.has(value["ending"])):
		return false
	state = value.duplicate(true)
	for key in ["schema", "act_index", "line"]:
		state[key] = int(state[key])
	return true



