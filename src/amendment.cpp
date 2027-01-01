#include "amendment.h"

using namespace godot;

void Amendment::_bind_methods() {
    ClassDB::bind_method(D_METHOD("publish", "citizens", "filed", "actual", "faults"), &Amendment::publish);
    ClassDB::bind_method(D_METHOD("pass_days", "days"), &Amendment::pass_days);
    ClassDB::bind_method(D_METHOD("petition"), &Amendment::petition);
    ClassDB::bind_method(D_METHOD("hold_class"), &Amendment::hold_class);
    ClassDB::bind_method(D_METHOD("hold_session"), &Amendment::hold_session);
    ClassDB::bind_method(D_METHOD("vote", "yes", "no"), &Amendment::vote);
    ClassDB::bind_method(D_METHOD("referendum", "yes", "no"), &Amendment::referendum);
    ClassDB::bind_method(D_METHOD("request", "event"), &Amendment::request);
    ClassDB::bind_method(D_METHOD("get_state"), &Amendment::get_state);
    ClassDB::bind_method(D_METHOD("get_type"), &Amendment::get_type);
    ClassDB::bind_method(D_METHOD("get_day"), &Amendment::get_day);
    ClassDB::bind_method(D_METHOD("get_publication_days_left"), &Amendment::get_publication_days_left);
    ClassDB::bind_method(D_METHOD("is_ready_for_vote"), &Amendment::is_ready_for_vote);
    ClassDB::bind_method(D_METHOD("get_classes_needed"), &Amendment::get_classes_needed);
    ClassDB::bind_method(D_METHOD("get_sessions_needed"), &Amendment::get_sessions_needed);
    ClassDB::bind_method(D_METHOD("get_quorum_needed"), &Amendment::get_quorum_needed);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &Amendment::get_refused_requests);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &Amendment::state_name);

#define BIND_AMENDMENT(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // AmendmentState
    BIND_AMENDMENT(AMENDMENT_PUBLISHED);
    BIND_AMENDMENT(AMENDMENT_CHALLENGED);
    BIND_AMENDMENT(AMENDMENT_REFERENDUM);
    BIND_AMENDMENT(AMENDMENT_RATIFIED);
    BIND_AMENDMENT(AMENDMENT_IN_FORCE);
    BIND_AMENDMENT(AMENDMENT_REJECTED);
    BIND_AMENDMENT(AMENDMENT_VOID);
    // AmendmentType
    BIND_AMENDMENT(AMENDMENT_TYPE_A);
    BIND_AMENDMENT(AMENDMENT_TYPE_B);
    BIND_AMENDMENT(AMENDMENT_TYPE_C);
    BIND_AMENDMENT(AMENDMENT_TYPE_D);
    // AmendmentFault
    BIND_AMENDMENT(AMENDMENT_FAULT_NONE);
    BIND_AMENDMENT(AMENDMENT_FAULT_EMERGENCY_POWER);
    BIND_AMENDMENT(AMENDMENT_FAULT_REDUCES_RIGHT);
    BIND_AMENDMENT(AMENDMENT_FAULT_LOWERS_THRESHOLD);
    BIND_AMENDMENT(AMENDMENT_FAULT_OUTSIDE_CONTROL);
    // AmendmentEvent: only the ones a script can request()
    BIND_AMENDMENT(AMENDMENT_EV_SHORTEN);
    BIND_AMENDMENT(AMENDMENT_EV_VETO);
    BIND_AMENDMENT(AMENDMENT_EV_STRIKE_VOTER);
    BIND_AMENDMENT(AMENDMENT_EV_SKIP_REFERENDUM);
#undef BIND_AMENDMENT
    ClassDB::bind_integer_constant(get_class_static(), "", "PETITION_DAYS", core::Amendment::PETITION_DAYS);
    ClassDB::bind_integer_constant(get_class_static(), "", "RULING_DAYS", core::Amendment::RULING_DAYS);
    ClassDB::bind_integer_constant(get_class_static(), "", "EFFECT_DAYS", core::Amendment::EFFECT_DAYS);
}

bool Amendment::publish(int citizens, int filed, int actual, int faults) {
    if (filed < 0 || filed >= core::AMENDMENT_TYPE_COUNT || actual < 0 || actual >= core::AMENDMENT_TYPE_COUNT) return false;
    amendment = core::Amendment(citizens, static_cast<core::AmendmentType>(filed), static_cast<core::AmendmentType>(actual), uint8_t(faults));
    return true;
}

void Amendment::pass_days(int days) { amendment.pass_days(days); }
bool Amendment::petition() { return amendment.petition(); }
bool Amendment::hold_class() { return amendment.hold_class(); }
bool Amendment::hold_session() { return amendment.hold_session(); }
bool Amendment::vote(int yes, int no) { return amendment.vote(yes, no); }
bool Amendment::referendum(int yes, int no) { return amendment.referendum(yes, no); }

bool Amendment::request(int event) {
    if (event < 0 || event >= core::AMENDMENT_EVENT_COUNT) return false;
    return amendment.request(static_cast<core::AmendmentEvent>(event));
}

int Amendment::get_state() const { return int(amendment.state()); }
int Amendment::get_type() const { return int(amendment.type()); }
int Amendment::get_day() const { return amendment.day(); }
int Amendment::get_publication_days_left() const { return amendment.publication_days_left(); }
bool Amendment::is_ready_for_vote() const { return amendment.ready_for_vote(); }
int Amendment::get_classes_needed() const { return amendment.track().classes; }
int Amendment::get_sessions_needed() const { return amendment.track().sessions; }
int Amendment::get_quorum_needed() const { return amendment.quorum_needed(); }
int Amendment::get_refused_requests() const { return amendment.refused_requests(); }

String Amendment::state_name(int state) {
    return String(core::to_string(static_cast<core::AmendmentState>(state)));
}
