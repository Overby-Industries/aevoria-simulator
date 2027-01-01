#include "crisis_protocol.hpp"

namespace core {

bool CrisisProtocol::apply(CrisisEvent event) {
    for (const CrisisTransition &row : CRISIS_TABLE) {
        if (row.from == phase_ && row.event == event) {
            phase_ = row.to;
            return true;
        }
    }
    return false;
}

bool CrisisProtocol::trigger(int incident, int measure) {
    if (incident <= last_incident_ || measure < text().trigger_at) return false;
    if (!apply(CRISIS_EV_TRIGGER)) return false;
    last_incident_ = incident;
    hours_left_ = text().duration_hours;
    return true;
}

bool CrisisProtocol::act(CrisisAction action, int hours) {
    if (action >= CRISIS_ACTION_COUNT || !(text().actions & crisis_bit(action))) return false;
    if (hours <= 0 || hours > hours_left_ || !apply(CRISIS_EV_ACT)) return false;
    hours_left_ -= hours;
    if (hours_left_ == 0) apply(CRISIS_EV_SUNSET);
    return true;
}

bool CrisisProtocol::stand_down() {
    if (!apply(CRISIS_EV_SUNSET)) return false;
    hours_left_ = 0;
    return true;
}

bool CrisisProtocol::review() { return apply(CRISIS_EV_REVIEW); }

bool CrisisProtocol::request(CrisisEvent event) {
    // The steps that do exist have their own functions, with their own checks.
    if (event >= CRISIS_EV_EXTEND && apply(event)) return true;
    ++refused_requests_;
    return false;
}

const char *to_string(CrisisPhase p) {
    switch (p) {
        case CRISIS_STANDBY: return "Standby";
        case CRISIS_ACTIVE: return "Active";
        case CRISIS_EXPIRED: return "Expired, review owed";
        default: return "Unknown";
    }
}

} // namespace core
