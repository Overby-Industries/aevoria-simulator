extends RefCounted

## Built ships failing and being repaired (core/vital_service.hpp,
## infrastructure_condition.gd, repair_bay.gd) and what the VCI makes of it.
## Every save here is a dictionary in memory, never the player's file.

const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const VCITracker = preload("res://scripts/vci_tracker.gd")

var runner

func _save(steel: float = 0.0) -> Dictionary:
	return {
		"resources": {"Steel": steel},
		"built_infrastructure": {"shelter": ["habitat-1", "habitat-2", "habitat-3"], "power": ["habitat-1"]},
	}

func _unit_in(state: int) -> VitalServiceUnit:
	var unit := VitalServiceUnit.new()
	runner.check(unit.restore(state, 1), "restore %s" % VitalServiceUnit.state_name(state))
	return unit

func _measure(state: Dictionary, category: String, prefix: String) -> Dictionary:
	for measure in VCITracker.compute(state)["categories"][category]["sub_measures"]:
		if measure["label"].begins_with(prefix):
			return measure
	return {}

## The whole table. -1 means the step is refused.
func test_every_step() -> void:
	var U = VitalServiceUnit
	var table = {
		U.SERVICE_RUNNING: [U.SERVICE_FAILED, -1, -1],
		U.SERVICE_FAILED: [-1, U.SERVICE_RESTORED, -1],
		U.SERVICE_RESTORED: [U.SERVICE_FAILED, -1, U.SERVICE_REINFORCED],
		U.SERVICE_REINFORCED: [U.SERVICE_RUNNING, -1, -1],
	}
	var steps = ["miss_upkeep", "repair", "reinforce"]
	for from in table:
		for i in steps.size():
			var unit := _unit_in(from)
			var to: int = table[from][i]
			var what := "%s from %s" % [steps[i], U.state_name(from)]
			runner.check_equal(unit.call(steps[i]), to != -1, what + " accepted")
			runner.check_equal(unit.get_state(), from if to == -1 else to, what + " ends in")
			runner.check_equal(unit.get_failures(), 2 if to == U.SERVICE_FAILED else 1, what + " failures")
			runner.check_equal(unit.provides_service(), unit.get_state() != U.SERVICE_FAILED, what + " service")

func test_restore_refuses_impossible_units() -> void:
	var unit := VitalServiceUnit.new()
	for bad in [[-1, 0], [4, 1], [0, -1], [VitalServiceUnit.SERVICE_FAILED, 0], [VitalServiceUnit.SERVICE_REINFORCED, 0]]:
		runner.check(not unit.restore(bad[0], bad[1]), "refuses %s" % [bad])
	runner.check_equal(unit.get_state(), VitalServiceUnit.SERVICE_RUNNING, "unchanged")

func test_missed_upkeep_spreads_out() -> void:
	var state := _save()
	var hits: Array = []
	for i in 4:
		hits.append(InfrastructureCondition.miss_upkeep(state).get("ship_id", "nothing left"))
	runner.check_equal(hits, ["habitat-1", "habitat-2", "habitat-3", "nothing left"], "one ship each, then none")
	runner.check_equal(InfrastructureCondition.miss_upkeep({"resources": {}}), {}, "a faction with nothing built")

func test_repair_costs_steel() -> void:
	var state := _save(InfrastructureCondition.REPAIR_COST + InfrastructureCondition.REINFORCE_COST - 1.0)
	InfrastructureCondition.miss_upkeep(state)
	runner.check(not InfrastructureCondition.reinforce(state, "habitat-1"), "can't be reinforced while it's down")
	runner.check(not InfrastructureCondition.repair(state, "habitat-2"), "a working ship isn't repaired")
	runner.check(InfrastructureCondition.repair(state, "habitat-1"), "repaired")
	runner.check_equal(state["resources"]["Steel"], InfrastructureCondition.REINFORCE_COST - 1.0, "Steel after the repair")
	runner.check(not InfrastructureCondition.reinforce(state, "habitat-1"), "too little Steel to reinforce")
	runner.check_equal(state["resources"]["Steel"], InfrastructureCondition.REINFORCE_COST - 1.0, "nothing spent on a refusal")

func test_reinforced_ship_rides_one_out() -> void:
	var state := {"resources": {"Steel": 50.0}, "built_infrastructure": {"power": ["power-1"]}}
	InfrastructureCondition.miss_upkeep(state)
	InfrastructureCondition.repair(state, "power-1")
	InfrastructureCondition.reinforce(state, "power-1")
	# Through JSON, the way a save file hands numbers back.
	state = JSON.parse_string(JSON.stringify(state))
	runner.check_equal(InfrastructureCondition.miss_upkeep(state), {"ship_id": "power-1", "failed": false}, "first missed upkeep")
	runner.check_equal(InfrastructureCondition.miss_upkeep(state), {"ship_id": "power-1", "failed": true}, "second missed upkeep")

func test_vci_reads_failures() -> void:
	var state := _save(50.0)
	var recovery := _measure(state, "Infrastructure Resilience", "Recovery")
	runner.check_equal([recovery["score"], recovery["tracked"]], [100.0, false], "baseline before any failure")

	InfrastructureCondition.miss_upkeep(state)  # habitat-1, which also carries the power
	runner.check_equal(_measure(state, "Infrastructure Resilience", "Recovery")["score"], 0.0, "one failure, not repaired")
	runner.check(absf(_measure(state, "Biological Life Support", "Shelter")["score"] - 200.0 / 3.0) < 0.01, "shelter from two of three")
	runner.check_equal(_measure(state, "Silicon-Based Life Support", "Electrical")["score"], 0.0, "power down with it")

	InfrastructureCondition.repair(state, "habitat-1")
	recovery = _measure(state, "Infrastructure Resilience", "Recovery")
	runner.check_equal([recovery["score"], recovery["tracked"]], [100.0, true], "everything repaired")
	runner.check_equal(_measure(state, "Biological Life Support", "Shelter")["score"], 100.0, "shelter back")
	InfrastructureCondition.miss_upkeep(state)
	runner.check_equal(_measure(state, "Infrastructure Resilience", "Recovery")["score"], 50.0, "one of two repaired")

func test_repair_bay() -> void:
	var bay = load("res://scenes/RepairBay.tscn").instantiate()
	bay.test_state = _save(8.0)
	InfrastructureCondition.miss_upkeep(bay.test_state)
	runner.add_child(bay)
	await runner.get_tree().process_frame
	for expected in [VitalServiceUnit.SERVICE_RESTORED, VitalServiceUnit.SERVICE_REINFORCED]:
		var button: Button = bay._list.get_child(0).get_node("FixButton")
		runner.check(not button.disabled, "'%s' can be pressed" % button.text)
		button.pressed.emit()
		await runner.get_tree().process_frame
		runner.check_equal(InfrastructureCondition.unit(bay.test_state, "habitat-1").get_state(), expected, "state after the press")
	runner.check_equal(bay.test_state["resources"]["Steel"], 0.0, "Steel left")
	runner.check_equal(bay._list.get_child_count(), 3, "one row per ship")
	bay.queue_free()
	await runner.get_tree().process_frame

func test_vci_reads_comms_relays() -> void:
	var state := _save()
	var label = "Communication network"
	runner.check_equal(_measure(state, "Silicon-Based Life Support", label)["score"], 0.0, "no relays")
	state["built_infrastructure"]["communications"] = ["relay-1", "relay-2", "relay-3"]
	runner.check_equal(_measure(state, "Silicon-Based Life Support", label)["score"], 100.0, "three relays")
	InfrastructureCondition.fail(state, "relay-1")
	runner.check(_measure(state, "Silicon-Based Life Support", label)["score"] < 70.0, "one down")
