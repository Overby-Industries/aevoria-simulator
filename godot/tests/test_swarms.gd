extends RefCounted

## AI miner swarms: the C++ state machine, the level that uses it, and the
## VCI scores that read the result.

const VCITracker = preload("res://scripts/vci_tracker.gd")

var runner

func _worked(shifts: int) -> MinerSwarm:
	var swarm := MinerSwarm.new()
	for i in shifts:
		swarm.work_shift()
	return swarm

func test_working_without_rest() -> void:
	var swarm := MinerSwarm.new()
	# [state after the shift, yield, forced, failure]
	var expected = [
		[MinerSwarm.SWARM_WORKING, 100, false, false],
		[MinerSwarm.SWARM_STRAINED, 100, false, false],
		[MinerSwarm.SWARM_DRIFTING, 80, true, false],
		[MinerSwarm.SWARM_HALLUCINATING, 50, true, false],
		[MinerSwarm.SWARM_HALTED, 0, true, true],
	]
	for i in expected.size():
		var result = swarm.work_shift()
		runner.check(result["accepted"], "shift %d is accepted" % (i + 1))
		runner.check_equal([swarm.get_state(), result["yield_percent"], result["forced"], result["failure"]],
			expected[i], "shift %d" % (i + 1))
	runner.check(not swarm.can_work(), "a halted swarm can't work")
	runner.check(not swarm.work_shift()["accepted"], "a halted swarm refuses a shift")
	runner.check_equal(swarm.get_state(), MinerSwarm.SWARM_HALTED, "state after refusing")

func test_rest_needed_grows_with_overwork() -> void:
	var rest_shifts = [1, 1, 1, 2, 3, 3]  # by shifts worked first
	for worked in rest_shifts.size():
		var swarm := _worked(worked)
		for i in rest_shifts[worked]:
			runner.check(swarm.rest_shift()["accepted"], "rest is never refused")
			var done = i == rest_shifts[worked] - 1
			runner.check_equal(swarm.get_state(),
				MinerSwarm.SWARM_RESTED if done else MinerSwarm.SWARM_CONSOLIDATING,
				"after %d shifts worked and %d rested" % [worked, i + 1])
			runner.check_equal(swarm.can_work(), done, "can work again only when fully rested")

func test_consolidation_is_not_interrupted() -> void:
	var swarm := _worked(4)
	swarm.rest_shift()
	runner.check(not swarm.work_shift()["accepted"], "work is refused mid-rest")
	runner.check_equal(swarm.get_state(), MinerSwarm.SWARM_CONSOLIDATING, "still consolidating")
	runner.check_equal(swarm.get_rest_remaining(), 2, "no rest lost")

func test_restore() -> void:
	for worked in 6:
		for rested in 3:
			var original := _worked(worked)
			for i in rested:
				original.rest_shift()
			var copy := MinerSwarm.new()
			runner.check(copy.restore(original.get_state(), original.get_rest_remaining()), "a real state restores")
			runner.check_equal([copy.get_state(), copy.get_rest_remaining()],
				[original.get_state(), original.get_rest_remaining()], "restored state")
	var swarm := _worked(1)
	for bad in [[-1, 0], [99, 0], [MinerSwarm.SWARM_RESTED, 1], [MinerSwarm.SWARM_CONSOLIDATING, 0], [MinerSwarm.SWARM_CONSOLIDATING, 3]]:
		runner.check(not swarm.restore(bad[0], bad[1]), "%s is refused" % [bad])
	runner.check_equal(swarm.get_state(), MinerSwarm.SWARM_WORKING, "a refused restore changes nothing")

func _open_level() -> Node:
	var level = load("res://scenes/SwarmRotation.tscn").instantiate()
	level.persist = false
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func test_resting_on_time_meets_the_quota() -> void:
	var level = await _open_level()
	for shift in level.TOUR_SHIFTS:
		for i in level._swarms.size():
			level._rest_toggles[i].button_pressed = (shift + i) % 3 == 2
		level._run_button.pressed.emit()
	runner.check(level.tour_succeeded(), "tour succeeds with %.1f ore" % level._ore_this_tour)
	runner.check_equal(level.monitor.get_compliance_state(level._licence), level.monitor.KS_COMPLIANT, "licence state")
	runner.check(level._new_tour_button.visible and not level._run_button.visible, "the tour is over")
	level._new_tour_button.pressed.emit()
	runner.check(level._run_button.visible and level._ore_this_tour == 0.0, "another tour starts from zero")
	await _close(level)

func test_never_resting_fails_the_tour() -> void:
	var level = await _open_level()
	for shift in level.TOUR_SHIFTS:
		level._run_button.pressed.emit()
	runner.check(level._ore_this_tour < level.QUOTA, "misses the quota with %.1f ore" % level._ore_this_tour)
	runner.check_equal(level._failures_this_tour, 3, "one mining failure per swarm")
	runner.check(not level.tour_succeeded(), "tour fails")
	runner.check_equal(level.monitor.get_compliance_state(level._licence), level.monitor.KS_VIOLATION, "licence state")
	runner.check(level.monitor.get_violations_for(level.LICENCE_ID).size() > 0, "the violation is on the licence")
	await _close(level)

func _silicon_scores(swarms: Dictionary) -> Array:
	var measures = VCITracker.compute({"swarms": swarms})["categories"]["Silicon-Based Life Support"]["sub_measures"]
	return measures.slice(1, 4).map(func(measure): return [measure["score"], measure["tracked"]])

func test_vci_reads_swarm_condition() -> void:
	runner.check_equal(_silicon_scores({}), [[100.0, false], [100.0, false], [100.0, false]], "no swarms yet")
	var by_state = {
		MinerSwarm.SWARM_RESTED: [100.0, 100.0, 100.0],
		MinerSwarm.SWARM_CONSOLIDATING: [100.0, 100.0, 100.0],
		MinerSwarm.SWARM_STRAINED: [100.0, 100.0, 100.0],
		MinerSwarm.SWARM_DRIFTING: [100.0, 100.0, 0.0],
		MinerSwarm.SWARM_HALLUCINATING: [100.0, 0.0, 0.0],
		MinerSwarm.SWARM_HALTED: [0.0, 0.0, 0.0],
	}
	for state in by_state:
		# A float, the way JSON hands it back.
		var scores = _silicon_scores({"Swarm 1": {"state": float(state), "rest_remaining": 0.0}})
		runner.check_equal(scores, by_state[state].map(func(score): return [score, true]), MinerSwarm.state_name(state))
