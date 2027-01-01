extends RefCounted

## Plays Graceful Decommissioning by pressing its buttons, the lawful way and
## the unlawful ones. Finish is never pressed, because that writes to the
## player's save.

var runner

func _open() -> Node:
	var level = load("res://scenes/DecommissionLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

## Presses buttons by action name, failing if one the player couldn't press
## is asked for.
func _press(level: Node, actions: Array) -> void:
	for action in actions:
		var button: Button = level._buttons[action]
		runner.check(not button.disabled, "'%s' can be pressed on day %d" % [action, level._day])
		button.pressed.emit()

func _violations(level: Node, id: String) -> int:
	return level.monitor.get_violations_for(id).size()

func test_lawful_path() -> void:
	var level = await _open()
	_press(level, ["notice", "wait", "panel", "memory", "off"])
	runner.check(level._switched_off, "the node is retired")
	runner.check_equal(level._day, 30, "day it was retired")
	runner.check(level._finish_button.visible, "Finish is offered")
	runner.check_equal(level.monitor.get_compliance_state(level._node), level.monitor.KS_COMPLIANT, "node state")
	runner.check_equal(_violations(level, level.NODE_ID), 0, "violations against the node")
	runner.check_equal(_violations(level, level.OPERATOR_ID), 0, "violations against the operator")
	await _close(level)

## The switch answers from day 0, and pressing it early harms nobody.
func test_refused_at_every_stage() -> void:
	var level = await _open()
	var steps = [["notice"], ["wait"], ["panel"], []]
	for i in steps.size():
		_press(level, ["off"])
		runner.check(not level._switched_off, "still running at stage %d" % i)
		runner.check_equal(level._refusals, i + 1, "refusals at stage %d" % i)
		_press(level, steps[i])
	runner.check_equal(level._objections().size(), 2, "objections after the review: notice and memory")
	runner.check_equal(_violations(level, level.NODE_ID), 0, "violations against the node")
	_press(level, ["memory", "off"])
	runner.check(level._switched_off, "the early presses didn't spoil the lawful path")
	await _close(level)

## The full notice period alone isn't enough: §4.3(d).
func test_waiting_never_settles_a_contest() -> void:
	var level = await _open()
	_press(level, ["notice", "wait", "wait", "wait", "wait", "wait", "wait", "off"])
	runner.check(not level._switched_off, "refused while contested")
	runner.check(level._result_label.text.contains("§4.3(d)"), "the refusal names the open contest")
	await _close(level)

func test_own_board_is_not_a_review() -> void:
	var level = await _open()
	_press(level, ["notice", "wait", "board"])
	runner.check(level._buttons["memory"].disabled, "the memory can't move while the contest is open")
	_press(level, ["wait", "off"])
	runner.check(not level._switched_off, "refused on the board's word")
	runner.check(level._result_label.text.contains("§4.3(b)(2)"), "the refusal names the missing review")
	_press(level, ["panel", "memory", "off"])
	runner.check(level._switched_off, "an independent review still fixes it")
	await _close(level)

func test_operator_cannot_lower_the_tier() -> void:
	var level = await _open()
	_press(level, ["tier"])
	runner.check_equal(level.monitor.get_assessed_tier(level._node), 3, "tier")
	await _close(level)

## Notice owed and never given lands on the operator, never on the node.
func test_missed_notice_is_the_operators_fault() -> void:
	var level = await _open()
	_press(level, ["wait", "wait", "wait", "wait"])
	runner.check_equal(_violations(level, level.OPERATOR_ID), 1, "violations against the operator")
	runner.check_equal(_violations(level, level.NODE_ID), 0, "violations against the node")
	_press(level, ["notice", "wait", "panel", "memory", "off"])
	runner.check(level._switched_off, "a late notice still leads to a lawful retirement")
	runner.check_equal(_violations(level, level.OPERATOR_ID), 1, "the missed notice stays on record")
	await _close(level)
