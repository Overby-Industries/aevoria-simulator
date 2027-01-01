extends RefCounted

## CURComplianceMonitor / CURGodotBridge against the cur/ submodule. A
## missing or wrong binding compiles fine and then quietly does nothing in
## GDScript, so each one is exercised here rather than only listed.

var runner

func _monitor() -> CURComplianceMonitor:
	return CURComplianceMonitor.new()

func _silicon_entity(monitor: CURComplianceMonitor, id: String) -> int:
	return monitor.register_entity(id, monitor.EC_AUTONOMOUS_SILICON, monitor.SUBJ_SENTIENT_BEING)

func test_debris_limit() -> void:
	var monitor = _monitor()
	var charter = monitor.register_entity("charter", monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	monitor.submit_operational(charter, monitor.EV_MINING_OPERATION, {"debris_units": 40, "debris_limit": 100}, 1)
	runner.check_equal(monitor.get_compliance_state(charter), monitor.KS_COMPLIANT, "within the debris limit")
	monitor.submit_operational(charter, monitor.EV_MINING_OPERATION, {"debris_units": 400, "debris_limit": 100}, 2)
	runner.check_equal(monitor.get_compliance_state(charter), monitor.KS_VIOLATION, "over the debris limit")
	runner.check_equal(monitor.get_violations_for("charter").size(), 1, "violations recorded")
	monitor.free()

## CUR-S.4 §4.1, §4.3(a): Tier 2, the default, needs the notice period only.
func test_decommission_needs_notice() -> void:
	var monitor = _monitor()
	var without = _silicon_entity(monitor, "no-notice")
	runner.check_equal(monitor.get_assessed_tier(without), 2, "default tier")
	var refused = monitor.submit_operational(without, monitor.EV_DECOMMISSIONED, {}, 1)
	runner.check_equal(refused["fault"], monitor.FC_CLASS_IV, "fault without notice")
	runner.check_equal(monitor.get_compliance_state(without), monitor.KS_VIOLATION, "state without notice")

	var noticed = _silicon_entity(monitor, "noticed")
	var ok = monitor.submit_operational(noticed, monitor.EV_DECOMMISSIONED,
		{"notice_required_ticks": 30, "notice_elapsed_ticks": 30}, 2)
	runner.check_equal(ok["fault"], monitor.FC_NONE, "fault after notice")
	runner.check_equal(monitor.get_compliance_state(noticed), monitor.KS_COMPLIANT, "state after notice")
	monitor.free()

## CUR-S.4 §4.3(d): waiting longer never cures a pending contest.
func test_decommission_during_contest() -> void:
	var monitor = _monitor()
	var node = _silicon_entity(monitor, "contested")
	var result = monitor.submit_operational(node, monitor.EV_DECOMMISSIONED,
		{"notice_required_ticks": 30, "notice_elapsed_ticks": 90, "contest_pending": true}, 1)
	runner.check_equal(result["fault"], monitor.FC_CLASS_IV, "fault while contested")
	monitor.free()

## CUR-S.4 §4.3(b)(2): Tier 3 also needs a disinterested reviewer.
func test_decommission_tier_3_needs_review() -> void:
	var monitor = _monitor()
	var notice = {"notice_required_ticks": 30, "notice_elapsed_ticks": 30}
	var reviewer = monitor.register_entity("review-panel", monitor.EC_JUDICIAL, monitor.SUBJ_INSTITUTION)

	var unreviewed = _silicon_entity(monitor, "unreviewed")
	runner.check(monitor.assess_tier(unreviewed, 3, false), "raising a tier needs no independent assessment")
	var refused = monitor.submit_operational(unreviewed, monitor.EV_DECOMMISSIONED, notice, 1)
	runner.check_equal(refused["fault"], monitor.FC_CLASS_IV, "fault without review")

	var interested = _silicon_entity(monitor, "interested-review")
	monitor.assess_tier(interested, 3, false)
	refused = monitor.submit_operational(interested, monitor.EV_DECOMMISSIONED,
		notice.merged({"reviewer_ref": reviewer, "reviewer_interest_present": true}), 2)
	runner.check_equal(refused["fault"], monitor.FC_CLASS_IV, "fault with an interested reviewer")

	var reviewed = _silicon_entity(monitor, "reviewed")
	monitor.assess_tier(reviewed, 3, false)
	var ok = monitor.submit_operational(reviewed, monitor.EV_DECOMMISSIONED,
		notice.merged({"reviewer_ref": reviewer}), 3)
	runner.check_equal(ok["fault"], monitor.FC_NONE, "fault with independent review")
	monitor.free()

## CUR-S.1 §1.2(e): an operator cannot assess a system below Tier 2 itself.
func test_tier_only_lowered_independently() -> void:
	var monitor = _monitor()
	var node = _silicon_entity(monitor, "node")
	runner.check(not monitor.assess_tier(node, 1, false), "self-assessment below Tier 2 is refused")
	runner.check_equal(monitor.get_assessed_tier(node), 2, "tier after the refusal")
	runner.check(monitor.assess_tier(node, 1, true), "independent assessment is accepted")
	runner.check_equal(monitor.get_assessed_tier(node), 1, "tier after independent assessment")
	runner.check_equal(monitor.get_assessed_tier(monitor.INVALID_ENTITY), -1, "tier of an unknown entity")
	monitor.free()

func test_minor_flag() -> void:
	var monitor = _monitor()
	var being = monitor.register_entity("being", monitor.EC_CIVIC, monitor.SUBJ_SENTIENT_BEING)
	runner.check(not monitor.is_minor(being), "defaults to false")
	runner.check(monitor.set_is_minor(being, true), "set on a known entity")
	runner.check(monitor.is_minor(being), "reads back")
	runner.check(not monitor.set_is_minor(monitor.INVALID_ENTITY, true), "refused on an unknown entity")
	monitor.free()

## CUR-S.4 §4.8(c): a lapsed measure review withdraws support for the
## measure, exactly as CUR-H.7 §7.12(d) does for a restriction on liberty.
func test_lapsed_reviews_withdraw_support() -> void:
	for kind in [CURComplianceMonitor.OBLIG_REVIEW_RESTRICTION, CURComplianceMonitor.OBLIG_MEASURE_REVIEW]:
		var monitor = _monitor()
		var office = monitor.register_entity("office", monitor.EC_INSTITUTIONAL, monitor.SUBJ_INSTITUTION)
		var node = _silicon_entity(monitor, "node")
		monitor.open_obligation(kind, office, node, 0, 10, 0)
		runner.check_equal(monitor.run_builtin_test(5), 0, "lapses before the due tick")
		runner.check(monitor.restriction_supported(node, 5), "supported before the due tick")
		runner.check_equal(monitor.run_builtin_test(20), 1, "lapses after the due tick")
		runner.check(not monitor.restriction_supported(node, 20), "unsupported after the lapse")
		monitor.free()

func test_new_advocate_domains() -> void:
	var monitor = _monitor()
	var advocate = monitor.register_entity("advocate", monitor.EC_CIVIC, monitor.SUBJ_SENTIENT_BEING)
	for domain in [monitor.ADOM_HUMAN_INCAPACITY, monitor.ADOM_DIVINE]:
		var represented = monitor.register_entity("represented-%d" % domain, monitor.EC_CIVIC, monitor.SUBJ_SENTIENT_BEING)
		var proceeding = "proceeding-%d" % domain
		var declaration = {"advocate": advocate, "represented": represented, "domain": domain,
			"proceeding_id": proceeding, "expertise_demonstrated": true}
		runner.check_equal(monitor.appoint_advocate(declaration.merged({"interest_in_outcome": true}), 1),
			monitor.ADV_REFUSED_INTEREST_IN_OUTCOME, "interested advocate")
		runner.check_equal(monitor.appoint_advocate(declaration, 2), monitor.ADV_APPOINTED, "independent advocate")
		runner.check(monitor.determination_permitted(proceeding, represented), "determination permitted")
		runner.check(monitor.advocate_domain_name(domain) != "Unknown", "domain has a name")
	monitor.free()

## CUR-S.2 §2.5(c): a refusal to deploy is recorded and carries no measure.
func test_deployment_refusal_is_not_a_violation() -> void:
	var monitor = _monitor()
	var node = _silicon_entity(monitor, "node")
	var result = monitor.submit_operational(node, monitor.EV_DEPLOYMENT_REFUSED, {}, 1)
	runner.check(result["accepted"], "the refusal is recorded")
	runner.check_equal(monitor.get_compliance_state(node), monitor.KS_COMPLIANT, "state after refusing")
	monitor.free()

## FOUNDATION-013: a critical VCI drives STATE-010 with no approval step.
func test_critical_vci_enters_response_state() -> void:
	var monitor = _monitor()
	var commonwealth = monitor.register_entity("commonwealth", monitor.EC_INSTITUTIONAL, monitor.SUBJ_INSTITUTION)
	monitor.update_vital_continuity(commonwealth, {"biological_life_support": 0.0, "silicon_life_support": 0.0,
		"infrastructure_resilience": 0.0, "accessibility": 0.0}, 1)
	runner.check_equal(monitor.get_vital_continuity_band(), monitor.VCB_CRITICAL, "band")
	runner.check_equal(monitor.get_governance_state(commonwealth), monitor.GS_VITAL_CONTINUITY_RESPONSE, "governance state")
	monitor.free()

## Each list below is one C++ enum. A value added to the middle of an enum in
## cur/ and not bound here leaves a hole in the numbering, which is how this
## catches the next submodule update that outruns the bindings.
func test_no_gaps_in_bound_enums() -> void:
	var expected = {
		"CURComplianceMonitor": ["KS_", "CS_", "GS_", "SUBJ_", "EC_", "CRB_", "VCB_", "FC_", "FS_", "EV_", "OBLIG_", "ADOM_", "ADV_"],
		"CURGodotBridge": ["DOMAIN_", "FC_", "FS_", "EV_"],
	}
	for class_id in expected:
		for prefix in expected[class_id]:
			var values: Array = []
			for constant in ClassDB.class_get_integer_constant_list(class_id, true):
				if constant.begins_with(prefix):
					values.append(ClassDB.class_get_integer_constant(class_id, constant))
			values.sort()
			runner.check(values.size() > 1, "%s.%s* is bound" % [class_id, prefix])
			runner.check_equal(values, range(values.size()), "%s.%s* values" % [class_id, prefix])

## Regulation resources go through the bridge, so it needs the new guards too.
func test_bridge_has_new_guards() -> void:
	runner.check_equal(CURGodotBridge.GUARD_DECOMMISSION_NOTICE_ELAPSED, 1 << 13, "notice guard bit")
	runner.check_equal(CURGodotBridge.GUARD_INDEPENDENT_REVIEW_COMPLETE, 1 << 14, "review guard bit")
	runner.check_equal(CURGodotBridge.EV_DECOMMISSIONED, CURComplianceMonitor.EV_DECOMMISSIONED, "event id")
	runner.check_equal(CURGodotBridge.FS_VITAL_CONTINUITY_DENIAL, CURComplianceMonitor.FS_VITAL_CONTINUITY_DENIAL, "forbidden state id")
