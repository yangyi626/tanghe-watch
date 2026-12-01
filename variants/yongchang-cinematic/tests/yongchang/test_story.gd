extends SceneTree
const Story = preload("res://scripts/yongchang/story_state.gd")
const PATH := "user://shouwang_yongchang/test_story.json"
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func reach_decision(state) -> void:
	check(state.begin_dialogue(), "start dialogue")
	for i in range(4):
		check(not state.advance_line(), "cannot skip unanswered dialogue")
		check(not state.reply(-1) and not state.reply(2), "reject invalid reply")
		check(state.reply(i % 2), "normal reply without inquiry")
		check(not state.reply(0), "reply cannot be replaced")
		check(state.advance_line(), "advance after reply")

func _init() -> void:
	for id in ["surrender", "petition_before_surrender"]:
		var state = Story.new(PATH)
		check(not state.choose(id), "cannot choose before dialogue")
		check(not state.collect("chess"), "must inspect before collecting")
		check(not state.observe("missing"), "unknown object")
		check(state.observe("chess") and state.collect("chess"), "collect hidden item")
		check(not state.collect("chess"), "unique hidden item")
		reach_decision(state)
		check(not state.choose("missing"), "unknown final choice")
		check(state.choose(id), "both final routes available")
		check(not state.choose(id), "final choice irreversible")
		check(not state.observe("veteran") and not state.inquire(), "phase guards")
		for phase in ["response", "departure", "complete"]:
			state.phase = phase
			check(state.save() == OK, "save " + phase)
			var loaded = Story.new(PATH)
			check(loaded.load_save(), "load " + phase)
			check(loaded.phase == phase and loaded.decision == id and loaded.replies == state.replies and loaded.inventory == state.inventory, "preserve consequence/replies/item")
	var state = Story.new(PATH)
	check(state.begin_dialogue() and state.inquire(), "optional inquiry")
	check(not state.inquire(), "inquiry recorded once")
	check(state.return_to_exploration(), "dialogue may be interrupted")
	check(state.save() == OK, "save interrupted exploration")
	var loaded = Story.new(PATH)
	check(loaded.load_save() and loaded.phase == "explore", "resume interrupted exploration")
	check(loaded.begin_dialogue() and loaded.reply(1), "resume and reply")
	check(loaded.save() == OK, "save after reply before advancing")
	check(state.load_save() and state.has_reply() and state.replies == [1], "resume pending response")
	var file := FileAccess.open(PATH, FileAccess.READ)
	var good: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	for patch in [{"phase":"other"}, {"inventory":["old_chess_piece"]}, {"replies":[9]}, {"replies":[0,0]}, {"position":[0,"bad",1]}, {"elapsed":-1}, {"decision":"surrender"}, {"inquiries":[0,0]}]:
		var bad := good.duplicate(true)
		bad.merge(patch, true)
		file = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(bad))
		file.close()
		state.elapsed = 77
		check(not state.load_save(), "reject malformed save: " + str(patch.keys()))
		check(state.elapsed == 77 and state.replies == [1] and state.phase == "dialogue", "failed load is atomic")
	# Legacy progress remains valid, without fabricating a new player reply.
	good.erase("replies")
	good.line_index = 2
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(good))
	file.close()
	check(state.load_save() and state.replies == [-1,-1], "legacy save migration")
	check(state.reply(0), "continue legacy dialogue")
	DirAccess.remove_absolute(PATH)
	print("YONGCHANG STORY: %s checks, %s failures" % [checks, failures])
	quit(1 if failures else 0)
