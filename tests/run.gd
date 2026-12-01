extends SceneTree
## Headless smoke tests. Run with:
##   godot --headless --path . --script tests/run.gd
## Exit code 0 = all pass.

var passed := 0
var failed := 0

func check(label: String, result: bool) -> void:
	if result:
		print("PASS  ", label)
		passed += 1
	else:
		printerr("FAIL  ", label)
		failed += 1

func _init() -> void:
	var c := TangheCampaign.new()

	# Initial state
	check("initial act 0", int(c.state["act_index"]) == 0)
	check("initial phase explore", c.state["phase"] == "explore")
	check("no memories on start", c.state["memories"].is_empty())

	# Act 1: collect edict, gold choice
	check("collect edict", c.collect("edict"))
	check("edict in memories", "edict" in c.state["memories"])
	check("collect duplicate fails", not c.collect("edict"))
	check("begin_dialogue", c.begin_dialogue())
	check("next_line advances line 1", c.next_line() and int(c.state["line"]) == 1)
	check("next_line advances line 2", c.next_line() and int(c.state["line"]) == 2)
	# Last next_line: still returns true but switches phase to decision.
	check("next_line triggers decision", c.next_line() and c.state["phase"] == "decision")
	check("gold choice available", c.choice_available({"id": "show_edict", "requires_clue": "edict"}))
	check("gold choice locked without clue", not c.choice_available({"id": "show_edict", "requires_clue": "other_clue"}))
	check("choose show_edict", c.choose("show_edict"))
	check("phase is result", c.state["phase"] == "result")
	check("imperial_aid flag set", c.state["flags"].get("imperial_aid", false))

	# Act 2
	check("advance to act 2", c.advance())
	check("act_index is 1", int(c.state["act_index"]) == 1)
	check("begin dialogue act 2", c.begin_dialogue())
	c.next_line(); c.next_line(); c.next_line()
	check("choose bring_along", c.choose("bring_along"))
	check("wang_fu flag", c.state["flags"].get("wang_fu", false))

	# Act 3
	check("advance to act 3", c.advance())
	c.begin_dialogue(); c.next_line(); c.next_line(); c.next_line()
	check("listen locked without clue", not c.choice_available({"id": "listen", "requires_clue": "inscribed_stone", "gold": true}))
	check("choose promise_later", c.choose("promise_later"))

	# Act 4 (hold)
	check("advance to act 4", c.advance())
	c.begin_dialogue(); c.next_line(); c.next_line()
	check("choose south gate", c.choose("south"))
	check("phase is hold", c.state["phase"] == "hold")
	check("south gate supported (wang_fu)", c.gate_supported("south"))
	check("finish_watch", c.finish_watch())
	check("south held", c.state["gate_outcomes"].get("south", "") == "held")
	check("has_loss true", c.has_loss())

	# Act 5
	check("advance to act 5", c.advance())
	c.begin_dialogue(); c.next_line()
	check("alone choice available (has_loss)", c.choice_available({"id": "alone", "requires_loss": true}))
	check("choose alone", c.choose("alone"))
	check("phase ending", c.state["phase"] == "ending")
	check("ending is alone", c.state["ending"] == "alone")

	# Save / restore round-trip
	var c2 := TangheCampaign.new()
	check("restore from state", c2.restore(c.state.duplicate(true)))
	check("restored ending matches", c2.state["ending"] == c.state["ending"])
	check("restored act_index matches", int(c2.state["act_index"]) == int(c.state["act_index"]))

	# Hidden ending: needs show_edict + all 4 memories
	var c3 := TangheCampaign.new()
	c3.collect("edict")
	c3.begin_dialogue(); c3.next_line(); c3.next_line(); c3.next_line()
	c3.choose("show_edict")
	c3.advance()
	c3.collect("sandals")
	c3.begin_dialogue(); c3.next_line(); c3.next_line(); c3.next_line()
	c3.choose("bring_along")
	c3.advance()
	c3.collect("inscribed_stone")
	c3.begin_dialogue(); c3.next_line(); c3.next_line(); c3.next_line()
	c3.choose("listen")
	c3.advance()
	c3.collect("wall_name")
	c3.begin_dialogue(); c3.next_line(); c3.next_line()
	c3.choose("north")
	c3.finish_watch()
	c3.advance()
	c3.begin_dialogue(); c3.next_line()
	check("hidden ending unlocked with all conditions", c3.hidden_ending_unlocked())
	c3.choose("lights")
	check("ending is friendship (hidden)", c3.state["ending"] == "friendship")

	print("---")
	print("%d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
