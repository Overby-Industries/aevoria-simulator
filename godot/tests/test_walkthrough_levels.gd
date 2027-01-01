extends RefCounted

## Plays each scripted governance walkthrough to its last step by pressing
## Next, then checks what the compliance machine ended up with. Finish is
## never pressed, because that writes to the player's save.

var runner

func _play(scene_path: String) -> Node:
	var level = load(scene_path).instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	for i in level._steps.size():
		runner.check_equal(level._step, i, "%s step" % scene_path.get_file())
		if level._next_button.visible:
			level._next_button.pressed.emit()
			await runner.get_tree().process_frame
	runner.check(level._finish_button.visible, "%s offers Finish on its last step" % scene_path.get_file())
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func test_first_violation() -> void:
	var level = await _play("res://scenes/GovernanceLevel.tscn")
	var monitor: CURComplianceMonitor = level.monitor
	runner.check_equal(monitor.get_compliance_state(level._charter), monitor.KS_VIOLATION, "charter state")
	runner.check_equal(monitor.get_violations_for("charter-prospector-01").size(), 1, "charter violations")
	await _close(level)

func test_reefs_advocate() -> void:
	var level = await _play("res://scenes/AdvocateLevel.tscn")
	var monitor: CURComplianceMonitor = level.monitor
	runner.check_equal(monitor.advocate_for(level.PROCEEDING_ID, level._reef), level._independent_advocate, "the reef's advocate")
	runner.check_equal(monitor.get_compliance_state(level._reef), monitor.KS_COMPLIANT, "reef state")
	await _close(level)

func test_standing_review() -> void:
	var level = await _play("res://scenes/ObligationLevel.tscn")
	var monitor: CURComplianceMonitor = level.monitor
	runner.check_equal(monitor.get_violations_for(level._oversight_office_id).size(), 1, "violations against the office")
	runner.check_equal(monitor.get_violations_for(level._restricted_being_id).size(), 0, "violations against the detained being")
	await _close(level)
