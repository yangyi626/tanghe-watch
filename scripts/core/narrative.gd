class_name TangheNarrative
extends RefCounted
## Production additions leave the four frozen act documents unchanged.

var book: Dictionary = {}

func _init() -> void:
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	if value is Dictionary:
		book = value

func act(source: Dictionary, state: Dictionary) -> Dictionary:
	var result: Dictionary = source.duplicate(true)
	var addition: Dictionary = book.get("acts", {}).get(source["id"], {})
	result["intro"] = addition.get("intro", source["intro"])
	result["objective"] = addition.get("objective", source["objective"])
	var lines: Array = []
	for entry in addition.get("dialogue", []):
		var line: Dictionary = source["dialogue"][int(entry["original"])].duplicate(true) if entry.has("original") else entry.duplicate(true)
		lines.append(resolve(line, state))
	if not lines.is_empty():
		result["dialogue"] = lines
	for point in result["interactions"]:
		point.merge(resolve(addition.get("points", {}).get(point["id"], {}), state), true)
		if point["id"] in ["inscribed_stone", "wall_name"]:
			point.erase("memory")
	return result

func resolve(source: Dictionary, state: Dictionary) -> Dictionary:
	var result := source.duplicate(true)
	for variant in source.get("variants", []):
		var flag: bool = state["flags"].get(variant.get("flag", ""), false)
		var choice: bool = state["choices"].get(variant.get("act", ""), "") == variant.get("choice", "__none__")
		var clue: bool = variant.get("clue", "__none__") in state["clues"]
		var outcome: bool = state["gate_outcomes"].get(variant.get("gate", ""), "") == variant.get("outcome", "__none__")
		if flag or choice or clue or outcome:
			result.merge(variant, true)
	return result

func reading(point: Dictionary, state: Dictionary) -> Array:
	var lines: Array = []
	var content: Array = point.get("lines", [])
	if content.is_empty():
		content = [{"speaker": point["label"], "text": point.get("text", "")}]
	for line in content:
		lines.append(resolve(line, state))
	return lines

func result_beats(act_id: String, choice_id: String, state: Dictionary) -> Array:
	var result: Array = []
	for beat in book.get("results", {}).get(act_id + ":" + choice_id, []):
		result.append(resolve(beat, state))
	return result
