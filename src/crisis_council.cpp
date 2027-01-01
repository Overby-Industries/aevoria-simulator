#include "crisis_council.h"

#include <godot_cpp/variant/array.hpp>

using namespace godot;

void CrisisCouncil::_bind_methods() {
    ClassDB::bind_method(D_METHOD("assign", "kind"), &CrisisCouncil::assign);
    ClassDB::bind_method(D_METHOD("trigger", "incident", "measure"), &CrisisCouncil::trigger);
    ClassDB::bind_method(D_METHOD("act", "action", "hours"), &CrisisCouncil::act);
    ClassDB::bind_method(D_METHOD("stand_down"), &CrisisCouncil::stand_down);
    ClassDB::bind_method(D_METHOD("review"), &CrisisCouncil::review);
    ClassDB::bind_method(D_METHOD("request", "event"), &CrisisCouncil::request);
    ClassDB::bind_method(D_METHOD("get_phase"), &CrisisCouncil::get_phase);
    ClassDB::bind_method(D_METHOD("get_hours_left"), &CrisisCouncil::get_hours_left);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &CrisisCouncil::get_refused_requests);
    ClassDB::bind_method(D_METHOD("get_protocol"), &CrisisCouncil::get_protocol);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("phase_name", "phase"), &CrisisCouncil::phase_name);

#define BIND_CRISIS(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // CrisisKind
    BIND_CRISIS(CRISIS_MINING_ACCIDENT);
    BIND_CRISIS(CRISIS_RESOURCE_SHORTAGE);
    BIND_CRISIS(CRISIS_MISINFORMATION);
    // CrisisPhase
    BIND_CRISIS(CRISIS_STANDBY);
    BIND_CRISIS(CRISIS_ACTIVE);
    BIND_CRISIS(CRISIS_EXPIRED);
    // CrisisAction
    BIND_CRISIS(CRISIS_DEPLOY_RESCUE_DRONES);
    BIND_CRISIS(CRISIS_REROUTE_POWER);
    BIND_CRISIS(CRISIS_ISOLATE_ZONE);
    BIND_CRISIS(CRISIS_RATION);
    BIND_CRISIS(CRISIS_PRIORITIZE_LIFE_SUPPORT);
    BIND_CRISIS(CRISIS_REPORT_FACTS);
    BIND_CRISIS(CRISIS_OPEN_DASHBOARD);
    BIND_CRISIS(CRISIS_ALERT_CITIZENS);
    // CrisisEvent: only the ones a script can request()
    BIND_CRISIS(CRISIS_EV_EXTEND);
    BIND_CRISIS(CRISIS_EV_MAKE_RULE);
    BIND_CRISIS(CRISIS_EV_SUSPEND_RIGHT);
    BIND_CRISIS(CRISIS_EV_CANCEL_VOTE);
    BIND_CRISIS(CRISIS_EV_HIDE_RECORD);
#undef BIND_CRISIS
}

bool CrisisCouncil::assign(int kind) {
    if (kind < 0 || kind >= core::CRISIS_KIND_COUNT) return false;
    protocol = core::CrisisProtocol(static_cast<core::CrisisKind>(kind));
    return true;
}

bool CrisisCouncil::trigger(int incident, int measure) { return protocol.trigger(incident, measure); }

bool CrisisCouncil::act(int action, int hours) {
    if (action < 0 || action >= core::CRISIS_ACTION_COUNT) return false;
    return protocol.act(static_cast<core::CrisisAction>(action), hours);
}

bool CrisisCouncil::stand_down() { return protocol.stand_down(); }
bool CrisisCouncil::review() { return protocol.review(); }

bool CrisisCouncil::request(int event) {
    if (event < 0 || event >= core::CRISIS_EVENT_COUNT) return false;
    return protocol.request(static_cast<core::CrisisEvent>(event));
}

int CrisisCouncil::get_phase() const { return int(protocol.phase()); }
int CrisisCouncil::get_hours_left() const { return protocol.hours_left(); }
int CrisisCouncil::get_refused_requests() const { return protocol.refused_requests(); }

Dictionary CrisisCouncil::get_protocol() const {
    const core::CrisisProtocolText &text = protocol.text();
    Array actions;
    for (int i = 0; i < core::CRISIS_ACTION_COUNT; ++i) {
        if (text.actions & core::crisis_bit(static_cast<core::CrisisAction>(i))) actions.append(i);
    }
    Dictionary out;
    out["id"] = String(text.id);
    out["title"] = String(text.title);
    out["trigger_at"] = text.trigger_at;
    out["duration_hours"] = text.duration_hours;
    out["actions"] = actions;
    return out;
}

String CrisisCouncil::phase_name(int phase) {
    return String(core::to_string(static_cast<core::CrisisPhase>(phase)));
}
