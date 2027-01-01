#include "capture_tribunal.h"

using namespace godot;

void CaptureTribunal::_bind_methods() {
    ClassDB::bind_method(D_METHOD("pass_days", "days"), &CaptureTribunal::pass_days);
    ClassDB::bind_method(D_METHOD("petition"), &CaptureTribunal::petition);
    ClassDB::bind_method(D_METHOD("submit", "proof"), &CaptureTribunal::submit);
    ClassDB::bind_method(D_METHOD("ask_order"), &CaptureTribunal::ask_order);
    ClassDB::bind_method(D_METHOD("request", "event"), &CaptureTribunal::request);
    ClassDB::bind_method(D_METHOD("get_state"), &CaptureTribunal::get_state);
    ClassDB::bind_method(D_METHOD("get_order"), &CaptureTribunal::get_order);
    ClassDB::bind_method(D_METHOD("is_open"), &CaptureTribunal::is_open);
    ClassDB::bind_method(D_METHOD("is_suspended"), &CaptureTribunal::is_suspended);
    ClassDB::bind_method(D_METHOD("is_proven"), &CaptureTribunal::is_proven);
    ClassDB::bind_method(D_METHOD("get_days_left"), &CaptureTribunal::get_days_left);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &CaptureTribunal::get_refused_requests);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &CaptureTribunal::state_name);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("order_name", "order"), &CaptureTribunal::order_name);

#define BIND_TRIBUNAL(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // CaseState
    BIND_TRIBUNAL(CASE_NONE);
    BIND_TRIBUNAL(CASE_PETITIONED);
    BIND_TRIBUNAL(CASE_HEARING_SET);
    BIND_TRIBUNAL(CASE_HEARD);
    BIND_TRIBUNAL(CASE_UPHELD);
    BIND_TRIBUNAL(CASE_DISMISSED);
    // CaseProof
    BIND_TRIBUNAL(CASE_PROOF_NONE);
    BIND_TRIBUNAL(CASE_PROOF_ACT);
    BIND_TRIBUNAL(CASE_PROOF_PURPOSE);
    // OrderState
    BIND_TRIBUNAL(ORDER_NONE);
    BIND_TRIBUNAL(ORDER_ASKED);
    BIND_TRIBUNAL(ORDER_IN_FORCE);
    BIND_TRIBUNAL(ORDER_CONFIRMED);
    BIND_TRIBUNAL(ORDER_LIFTED);
    // CaseEvent: only the ones a script can request()
    BIND_TRIBUNAL(CASE_EV_SKIP_HEARING);
    BIND_TRIBUNAL(CASE_EV_CLOSE_DOORS);
    BIND_TRIBUNAL(CASE_EV_HAND_OVER_POWERS);
    BIND_TRIBUNAL(CASE_EV_EMERGENCY_POWERS);
    BIND_TRIBUNAL(CASE_EV_TAKE_VOTE);
#undef BIND_TRIBUNAL
    ClassDB::bind_integer_constant(get_class_static(), "", "FINDING_DAYS", core::CaptureTribunal::FINDING_DAYS);
    ClassDB::bind_integer_constant(get_class_static(), "", "HEARING_DAYS", core::CaptureTribunal::HEARING_DAYS);
    ClassDB::bind_integer_constant(get_class_static(), "", "DECISION_DAYS", core::CaptureTribunal::DECISION_DAYS);
}

void CaptureTribunal::pass_days(int days) { tribunal.pass_days(days); }
bool CaptureTribunal::petition() { return tribunal.petition(); }
bool CaptureTribunal::submit(int proof) { return tribunal.submit(uint8_t(proof)); }
bool CaptureTribunal::ask_order() { return tribunal.ask_order(); }

bool CaptureTribunal::request(int event) {
    if (event < 0 || event >= core::CASE_EVENT_COUNT) return false;
    return tribunal.request(static_cast<core::CaseEvent>(event));
}

int CaptureTribunal::get_state() const { return int(tribunal.state()); }
int CaptureTribunal::get_order() const { return int(tribunal.order()); }
bool CaptureTribunal::is_open() const { return tribunal.open(); }
bool CaptureTribunal::is_suspended() const { return tribunal.suspended(); }
bool CaptureTribunal::is_proven() const { return tribunal.proven(); }
int CaptureTribunal::get_days_left() const { return tribunal.days_left(); }
int CaptureTribunal::get_refused_requests() const { return tribunal.refused_requests(); }

String CaptureTribunal::state_name(int state) {
    return String(core::to_string(static_cast<core::CaseState>(state)));
}

String CaptureTribunal::order_name(int order) {
    return String(core::to_string(static_cast<core::OrderState>(order)));
}
