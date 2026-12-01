class_name YongchangStoryState
extends RefCounted
## This product owns its state. No dependency on the original Qin campaign/autoload.
# The cinematic project has its own Godot user directory; never import another variant's save.
const SAVE_PATH := "user://tanghe_campaign_v1.json"
const VALID_PHASES := ["explore", "dialogue", "decision", "response", "departure", "complete"]
const ACTS := ["act01","act02","act03","act04","act05"]
const ITEMS := ["old_chess_piece","shuttle","wedge","watch_tag"]
const BOUNDS := [Rect2(-9.6,-16.4,19.2,29.4), Rect2(-3,-11.5,8.6,23), Rect2(-3.6,-8,7.2,18), Rect2(-8.7,-2.1,17.4,4.2), Rect2(-3.1,-2.6,6.2,5.2)]
const START := [Vector3(0,0.25,9),Vector3(0,0.12,9),Vector3(0,0.12,8.3),Vector3(-7,0.12,1.5),Vector3(0,0.12,2.5)]
var act := 0
var history: Dictionary = {}
var phase := "explore"
var observations: Array[String] = []
var inventory: Array[String] = []
var inquiries: Array[int] = []
# Ordered replies; -1 marks dialogue passed in a legacy save.
var replies: Array[int] = []
var line_index := 0
var decision := ""
var player_position := Vector3(0, 1.7, 9)
var camera_angles := Vector2.ZERO
var elapsed := 0.0
var content: Dictionary
var save_path := SAVE_PATH
var load_error := ""

func _init(path: String = SAVE_PATH) -> void:
	save_path = path
	content = chapter(0)

func chapter(index: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/yongchang/%s.json" % ACTS[index]))

func advance_act() -> bool:
	if phase != "complete" or act + 1 >= ACTS.size():
		return false
	history[ACTS[act]] = decision
	act += 1
	content = chapter(act)
	phase = "explore"
	decision = ""
	observations.clear()
	inquiries.clear()
	replies.clear()
	line_index = 0
	player_position = START[act]
	camera_angles = Vector2.ZERO
	return true

func valid_choice(value: String, chapter_data: Dictionary) -> bool:
	for option in chapter_data.choices:
		if option.id == value:
			return true
	return false

func observe(id: String) -> bool:
	if phase != "explore" or not content.objects.has(id):
		return false
	if not observations.has(id):
		observations.append(id)
	return true

func collect(id: String) -> bool:
	if phase != "explore" or not observations.has(id):
		return false
	var object: Dictionary = content.objects.get(id, {})
	var item: String = object.get("item_id", "")
	if item.is_empty() or inventory.has(item):
		return false
	inventory.append(item)
	return true

func begin_dialogue() -> bool:
	if phase != "explore":
		return false
	phase = "dialogue"
	return true

func return_to_exploration() -> bool:
	if phase not in ["dialogue", "decision"]:
		return false
	phase = "explore"
	return true

func inquire() -> bool:
	if phase != "dialogue" or inquiries.has(line_index):
		return false
	inquiries.append(line_index)
	return true

func reply(index: int) -> bool:
	if phase != "dialogue" or replies.size() != line_index:
		return false
	if index < 0 or index >= content.dialogue[line_index].replies.size():
		return false
	replies.append(index)
	return true

func has_reply() -> bool:
	return replies.size() > line_index

func advance_line() -> bool:
	if phase != "dialogue" or not has_reply():
		return false
	if line_index < content.dialogue.size() - 1:
		line_index += 1
	else:
		phase = "decision"
	return true

func choose(id: String) -> bool:
	if phase != "decision" or not decision.is_empty():
		return false
	for option in content.choices:
		if option.id == id:
			decision = id
			phase = "response"
			return true
	return false

func chosen() -> Dictionary:
	for option in content.choices:
		if option.id == decision:
			return option
	return {}

func save() -> Error:
	var root := save_path.get_base_dir()
	var error := DirAccess.make_dir_recursive_absolute(root)
	if error != OK:
		return error
	var data := {
		"version": 2, "product": "shouwang-yongchang", "act": ACTS[act], "phase": phase, "history": history,
		"observations": observations, "inventory": inventory, "inquiries": inquiries,
		"line_index": line_index, "decision": decision, "replies": replies,
		"position": [player_position.x, player_position.y, player_position.z],
		"angles": [camera_angles.x, camera_angles.y], "elapsed": elapsed
	}
	var temp := save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return write_error
	return DirAccess.rename_absolute(temp, save_path)

func load_save() -> bool:
	load_error = "进度文件损坏或与本幕不匹配。"
	if not FileAccess.file_exists(save_path):
		load_error = "没有找到本机进度。"
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if not file:
		load_error = "无法打开本机进度。"
		return false
	if file.get_length() > 1048576:
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("product") != "shouwang-yongchang":
		return false
	var version: Variant = data.get("version")
	if not _integer(version) or int(version) not in [1, 2]:
		return false
	var next_act := ACTS.find(data.get("act"))
	if next_act < 0 or data.get("phase") not in VALID_PHASES or (next_act > 0 and (data.version == 1 or data.phase == "departure")):
		return false
	var next_content := chapter(next_act)
	var next_history: Variant = data.get("history",{})
	if not next_history is Dictionary or next_history.size() != next_act:
		return false
	for i in range(next_act):
		var previous: Variant = next_history.get(ACTS[i])
		if not previous is String or not valid_choice(previous,chapter(i)):
			return false
	var next_line: Variant = data.get("line_index")
	if not _integer(next_line) or next_line < 0 or next_line >= next_content.dialogue.size():
		return false
	var next_decision: Variant = data.get("decision")
	if not next_decision is String:
		return false
	if not next_decision.is_empty() and not valid_choice(next_decision,next_content):
		return false
	if (data.phase in ["response", "departure", "complete"]) != (not next_decision.is_empty()):
		return false
	if data.phase in ["decision", "response", "departure", "complete"] and next_line != next_content.dialogue.size() - 1:
		return false
	var next_elapsed: Variant = data.get("elapsed")
	if not _number(next_elapsed) or next_elapsed < 0:
		return false
	var pos: Variant = data.get("position")
	var angles: Variant = data.get("angles")
	if not _number_array(pos, 3) or not _number_array(angles, 2):
		return false
	for key in ["observations", "inventory", "inquiries"]:
		if not data.get(key) is Array:
			return false
	var next_observations: Array[String] = []
	var next_inventory: Array[String] = []
	var next_inquiries: Array[int] = []
	for id in data.observations:
		if not id is String or not next_content.objects.has(id) or next_observations.has(id):
			return false
		next_observations.append(id)
	for id in data.inventory:
		var origin := ITEMS.find(id)
		if origin < 0 or origin > next_act or next_inventory.has(id):
			return false
		if origin == next_act and not next_observations.has("chess" if origin == 0 else id):
			return false
		next_inventory.append(id)
	for index in data.inquiries:
		if not _integer(index) or index < 0 or index > next_line or next_inquiries.has(int(index)):
			return false
		next_inquiries.append(int(index))
	var next_replies: Array[int] = []
	if data.has("replies"):
		if not data.replies is Array or data.replies.size() < next_line or data.replies.size() > next_line + 1:
			return false
		for i in range(data.replies.size()):
			var answer: Variant = data.replies[i]
			if not _integer(answer) or answer < -1 or answer >= next_content.dialogue[i].replies.size():
				return false
			next_replies.append(int(answer))
		if data.phase in ["decision", "response", "departure", "complete"] and next_replies.size() != next_content.dialogue.size():
			return false
	else:
		# Preserve progress from the first sample without inventing spoken replies.
		var count: int = next_content.dialogue.size() if data.phase in ["decision", "response", "departure", "complete"] else int(next_line)
		for i in range(count):
			next_replies.append(-1)
	# Commit only after the entire document has passed validation.
	act = next_act
	content = next_content
	history = next_history
	phase = data.phase
	line_index = int(next_line)
	decision = next_decision
	observations = next_observations
	inventory = next_inventory
	inquiries = next_inquiries
	replies = next_replies
	var bounds: Rect2 = BOUNDS[act]
	player_position = Vector3(clampf(pos[0],bounds.position.x,bounds.end.x),clampf(pos[1],0.03,0.35),clampf(pos[2],bounds.position.y,bounds.end.y))
	camera_angles = Vector2(angles[0], clampf(angles[1], -1.1, 1.1))
	elapsed = next_elapsed
	load_error = ""
	return true

func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)

func _integer(value: Variant) -> bool:
	return _number(value) and value == floor(value)

func _number_array(value: Variant, length: int) -> bool:
	if not value is Array or value.size() != length:
		return false
	for number in value:
		if not _number(number):
			return false
	return true
