#include "general_assembly.h"

using namespace godot;

void GeneralAssembly::_bind_methods() {
    ClassDB::bind_method(D_METHOD("submit", "members", "kind", "faults"), &GeneralAssembly::submit);
    ClassDB::bind_method(D_METHOD("pass_days", "days"), &GeneralAssembly::pass_days);
    ClassDB::bind_method(D_METHOD("amend", "faults"), &GeneralAssembly::amend);
    ClassDB::bind_method(D_METHOD("open_vote"), &GeneralAssembly::open_vote);
    ClassDB::bind_method(D_METHOD("cast", "member", "yes"), &GeneralAssembly::cast);
    ClassDB::bind_method(D_METHOD("close_vote"), &GeneralAssembly::close_vote);
    ClassDB::bind_method(D_METHOD("request", "event"), &GeneralAssembly::request);
    ClassDB::bind_method(D_METHOD("get_state"), &GeneralAssembly::get_state);
    ClassDB::bind_method(D_METHOD("get_day"), &GeneralAssembly::get_day);
    ClassDB::bind_method(D_METHOD("get_days_left"), &GeneralAssembly::get_days_left);
    ClassDB::bind_method(D_METHOD("get_quorum_needed"), &GeneralAssembly::get_quorum_needed);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &GeneralAssembly::get_refused_requests);
    ClassDB::bind_method(D_METHOD("get_tally"), &GeneralAssembly::get_tally);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &GeneralAssembly::state_name);

#define BIND_ASSEMBLY(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // ProposalState
    BIND_ASSEMBLY(PROPOSAL_RESTING);
    BIND_ASSEMBLY(PROPOSAL_RETURNED);
    BIND_ASSEMBLY(PROPOSAL_DEBATE);
    BIND_ASSEMBLY(PROPOSAL_VOTING);
    BIND_ASSEMBLY(PROPOSAL_REJECTED);
    BIND_ASSEMBLY(PROPOSAL_ENACTED);
    BIND_ASSEMBLY(PROPOSAL_IN_FORCE);
    // ProposalKind
    BIND_ASSEMBLY(PROPOSAL_ORDINARY);
    BIND_ASSEMBLY(PROPOSAL_NEW_SECTOR);
    // ProposalFault
    BIND_ASSEMBLY(PROPOSAL_FAULT_NONE);
    BIND_ASSEMBLY(PROPOSAL_FAULT_EMERGENCY_POWER);
    BIND_ASSEMBLY(PROPOSAL_FAULT_SUSPENDS_RIGHT);
    BIND_ASSEMBLY(PROPOSAL_FAULT_FORBIDDEN_STATE);
    // ProposalEvent: only the ones a script can request()
    BIND_ASSEMBLY(PROPOSAL_EV_SKIP_DEBATE);
    BIND_ASSEMBLY(PROPOSAL_EV_PROXY_VOTE);
    BIND_ASSEMBLY(PROPOSAL_EV_WEIGH_VOTES);
    BIND_ASSEMBLY(PROPOSAL_EV_STRIKE_VOTER);
    BIND_ASSEMBLY(PROPOSAL_EV_VETO);
#undef BIND_ASSEMBLY
}

bool GeneralAssembly::submit(int members, int kind, int faults) {
    if (kind < 0 || kind >= core::PROPOSAL_KIND_COUNT) return false;
    assembly = core::GeneralAssembly(members, static_cast<core::ProposalKind>(kind), uint8_t(faults));
    return true;
}

void GeneralAssembly::pass_days(int days) { assembly.pass_days(days); }
bool GeneralAssembly::amend(int faults) { return assembly.amend(uint8_t(faults)); }
bool GeneralAssembly::open_vote() { return assembly.open_vote(); }
bool GeneralAssembly::cast(int member, bool yes) { return assembly.cast(member, yes); }
bool GeneralAssembly::close_vote() { return assembly.close_vote(); }

bool GeneralAssembly::request(int event) {
    if (event < 0 || event >= core::PROPOSAL_EVENT_COUNT) return false;
    return assembly.request(static_cast<core::ProposalEvent>(event));
}

int GeneralAssembly::get_state() const { return int(assembly.state()); }
int GeneralAssembly::get_day() const { return assembly.day(); }
int GeneralAssembly::get_days_left() const { return assembly.days_left(); }
int GeneralAssembly::get_quorum_needed() const { return assembly.quorum_needed(); }
int GeneralAssembly::get_refused_requests() const { return assembly.refused_requests(); }

Dictionary GeneralAssembly::get_tally() const {
    const core::AssemblyTally tally = assembly.tally();
    Dictionary out;
    out["yes"] = tally.yes;
    out["no"] = tally.no;
    out["quorum"] = tally.quorum;
    out["passed"] = tally.passed;
    return out;
}

String GeneralAssembly::state_name(int state) {
    return String(core::to_string(static_cast<core::ProposalState>(state)));
}
