#pragma once

// CURComplianceMonitor — the Godot-facing home of the CUR state machine.
//
// A Node (per the brief: it has to be able to live in the scene tree) that
// owns exactly one cur::CURStateMachine and implements cur::ICURObserver so
// every transition, refusal, fault, certification, Protected Mode change,
// amendment decision, and capture-risk update the machine produces is
// re-emitted as a Godot signal GDScript can react to.
//
// This class does the Variant marshaling (String <-> std::string, Dictionary
// <-> TransitionContext/TransitionResult, etc.) so nothing upstream of it
// needs to know libcur exists. libcur itself stays engine-agnostic; this file
// is the one place that depends on both.

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include <cur/cur.h>

namespace godot {

class CURGodotBridge;

class CURComplianceMonitor : public Node, public cur::ICURObserver {
    GDCLASS(CURComplianceMonitor, Node)

private:
    cur::CURStateMachine machine;
    cur::AdvocateRegistry advocate_registry;  // CUR-A §7.7, CUR-E §1.6
    Array regulations;  // expected to hold CURGodotBridge resources

    void load_configured_regulations();

protected:
    static void _bind_methods();

public:
    CURComplianceMonitor();
    ~CURComplianceMonitor() override;

    void _ready() override;

    void set_regulations(const Array &p_regulations);
    Array get_regulations() const;

    // --- entities -----------------------------------------------------------
    int64_t register_entity(const String &id, int category, int subject_class,
                            const String &display_name = String());
    int64_t find_entity(const String &id) const;

    // CUR-S.1 §1.2, CUR-S.4 §4.2. Every entity starts at Tier 2, the
    // precautionary default. Going below 2 is refused (returns false, changes
    // nothing) unless the assessment was independent. get_assessed_tier()
    // returns -1 for an unknown entity.
    bool assess_tier(int64_t entity_handle, int tier, bool independently_assessed);
    int get_assessed_tier(int64_t entity_handle) const;
    // CUR-H.6 §6.5: a flag, deliberately not an age.
    bool set_is_minor(int64_t entity_handle, bool p_is_minor);
    bool is_minor(int64_t entity_handle) const;

    // --- stepping -------------------------------------------------------------
    Dictionary submit_operational(int64_t entity_handle, int event_type,
                                  const Dictionary &context, int64_t tick);
    Dictionary dry_run_operational(int64_t entity_handle, int event_type,
                                   const Dictionary &context, int64_t tick) const;

    // --- queries --------------------------------------------------------------
    int get_compliance_state(int64_t entity_handle) const;
    int get_constitutional_state(int64_t entity_handle) const;
    int get_governance_state(int64_t entity_handle) const;
    bool in_protected_mode(int64_t entity_handle) const;
    bool any_protected_mode() const;
    int64_t protected_mode_count() const;

    // --- Protected Mode recovery, PDDC §12.5(d) --------------------------------
    bool certify_recovery(int64_t entity_handle, bool instrument_remediated,
                          bool safe_state_verified, bool no_further_risk,
                          int64_t tick, const String &certificate_id);

    // --- capture risk -----------------------------------------------------------
    double update_capture_risk(const Dictionary &inputs, int64_t tick);
    double get_capture_risk() const;
    int get_capture_risk_band() const;

    // --- vital continuity, FOUNDATION-003 §11 / FOUNDATION-013 -------------------
    // Unlike capture risk, the library's signature takes an entity handle
    // (attribution for which entity's continuity failure this is, for audit/
    // STATE-010 purposes) even though the score itself is machine-wide, not
    // per-entity -- see cur::CURStateMachine::vital_continuity(). Callers pass
    // whatever entity they registered to represent "the civilization" being
    // measured (see docs/VCI_TRACKING.md).
    double update_vital_continuity(int64_t entity_handle, const Dictionary &inputs, int64_t tick);
    double get_vital_continuity() const;
    int get_vital_continuity_band() const;
    String vital_continuity_band_name(int band) const;

    // --- obligations, CUR-H.6 §6.8(a) / CUR-H.7 §7.12(c)(3) / FOUNDATION-010 §5 / CUR-N.5 §5.2B --
    // Scheduled obligations, checked on the clock rather than on a submitted
    // event -- see cur::ObligationRegister (cur/include/cur/cur_obligation.h)
    // for why a guard structurally cannot express "an obligation came due and
    // went unmet." run_builtin_test() is the one entry point in the library
    // not driven by an event; call it once per tick you advance the sim
    // clock (or however often "the clock advances" means for this game),
    // not once per player action.
    int64_t open_obligation(int kind, int64_t owed_by, int64_t concerning, int64_t opened_tick,
                            int64_t due_tick, int64_t recurrence_ticks,
                            const String &detail = String());
    bool discharge_obligation(int64_t id, int64_t tick);
    // THE BUILT-IN TEST. Returns how many obligations lapsed this call.
    int64_t run_builtin_test(int64_t tick);
    // CUR-H.7 §7.12(d): false the moment a review obligation concerning this
    // entity matures unmet -- the direction of failure runs against whoever
    // owed the review, never against the entity a restriction is imposed on.
    bool restriction_supported(int64_t concerning, int64_t tick) const;
    Array get_outstanding_obligations(int64_t tick) const;
    String obligation_kind_name(int kind) const;

    // --- amendments, the AI contributor path -------------------------------------
    Dictionary propose_regulation_amendment(const Ref<CURGodotBridge> &regulation,
                                            const String &proposal_id,
                                            const String &author_id,
                                            const String &rationale, int64_t tick);

    // --- audit trail --------------------------------------------------------------
    Array get_audit_tail(int64_t n) const;
    Array get_audit_for_entity(const String &entity_id) const;
    String export_audit_json(int64_t max_records = 0) const;

    // --- violations -----------------------------------------------------------------
    Array get_violations_for(const String &entity_id) const;

    // --- advocate registry, CUR-A §7.7 / CUR-E §1.6 / CUR-H.5 §5.7(g) / CUR-D.5 §5.5 -----------------------------------
    // Representation of interests that cannot speak for themselves. Confers no
    // authority over any being -- cur::AdvocateRegistry::confers_authority() is
    // false unconditionally; nothing here produces a measure, sanction, or
    // state change. determination_permitted() is what a caller reports through
    // TransitionContext::advocate_cleared before submitting
    // EV_REPRESENTED_DETERMINATION.
    void declare_party(const String &proceeding_id, int64_t party_handle);
    void record_party_representation(const String &proceeding_id, int64_t advocate_handle,
                                     int64_t party_handle);
    // declaration keys: advocate, represented, domain, proceeding_id,
    // expertise_demonstrated, dependent_on_party, interest_in_outcome,
    // stewardship_relationship, stewards_consulted -- see cur_advocate.h's
    // AdvocateDeclaration. Returns an AdvocateResult (ADV_APPOINTED on success).
    int appoint_advocate(const Dictionary &declaration, int64_t tick);
    int64_t advocate_for(const String &proceeding_id, int64_t represented_handle) const;
    bool determination_permitted(const String &proceeding_id, int64_t represented_handle) const;
    bool void_advocate_appointment(const String &proceeding_id, int64_t represented_handle,
                                   int reason, int64_t tick);
    String advocate_result_name(int result) const;
    String advocate_domain_name(int domain) const;

    // --- state names, for UI ---------------------------------------------------------
    // Wraps libcur's own cur::to_string() so a display never hardcodes a name
    // table that could drift from the C++ enum definitions.
    String compliance_state_name(int state) const;
    String constitutional_state_name(int state) const;
    String governance_state_name(int state) const;
    String fault_class_name(int fault) const;
    String forbidden_state_name(int forbidden) const;
    String capture_risk_band_name(int band) const;

    // --- cur::ICURObserver — re-emitted as Godot signals -------------------------------
    void on_transition(const cur::TransitionResult &r, const cur::EntityRecord &e) override;
    void on_refusal(const cur::TransitionResult &r, const cur::EntityRecord &e) override;
    void on_fault(const cur::FaultRecord &f) override;
    void on_certification(const cur::EntityRecord &e, bool granted) override;
    void on_protected_mode(const cur::EntityRecord &e, bool entered,
                           const cur::FaultRecord &cause) override;
    void on_amendment(const cur::AmendmentProposal &p, const cur::AmendmentResult &r) override;
    void on_capture_risk(double cri, cur::CaptureRiskBand band) override;
    void on_obligation_lapsed(const cur::Obligation &o, cur::FaultClass severity) override;
};

}  // namespace godot
