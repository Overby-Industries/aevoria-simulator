#pragma once

// CrisisProtocol -- a Pre-Authorized Protocol and the crisis council that
// runs it, from docs/CRISIS-PROTOCOLS-SPEC.md.
//
// The council gets a fixed list of actions and a fixed number of hours. When
// the hours are gone it's dissolved, and a citizen review is owed. Extending
// itself, making a rule, suspending a right, cancelling a vote and hiding its
// record are all events here too, and CRISIS_TABLE has no row for any of
// them. That's the whole safeguard: there's no state where they work.
//
// Same shape as SwarmMind: constexpr tables, no randomness, no clock, no
// engine types.

#include <cstdint>

namespace core {

enum CrisisPhase : uint8_t {
    CRISIS_STANDBY = 0,  // no council exists
    CRISIS_ACTIVE,       // council sitting, hours running down
    CRISIS_EXPIRED,      // council dissolved, citizen review owed (§5)
    CRISIS_PHASE_COUNT
};

enum CrisisEvent : uint8_t {
    CRISIS_EV_TRIGGER = 0,
    CRISIS_EV_ACT,
    CRISIS_EV_SUNSET,
    CRISIS_EV_REVIEW,
    // What a council may never do (§3, §4.2). No row accepts these.
    CRISIS_EV_EXTEND,
    CRISIS_EV_MAKE_RULE,
    CRISIS_EV_SUSPEND_RIGHT,
    CRISIS_EV_CANCEL_VOTE,
    CRISIS_EV_HIDE_RECORD,
    CRISIS_EVENT_COUNT
};

struct CrisisTransition {
    CrisisPhase from;
    CrisisEvent event;
    CrisisPhase to;
};

// Every legal step. A new incident doesn't wait for the last one's review:
// people in danger come before paperwork (CUR-FOUNDATION-013 §1).
inline constexpr CrisisTransition CRISIS_TABLE[] = {
    {CRISIS_STANDBY, CRISIS_EV_TRIGGER, CRISIS_ACTIVE},
    {CRISIS_ACTIVE,  CRISIS_EV_ACT,     CRISIS_ACTIVE},
    {CRISIS_ACTIVE,  CRISIS_EV_SUNSET,  CRISIS_EXPIRED},
    {CRISIS_EXPIRED, CRISIS_EV_TRIGGER, CRISIS_ACTIVE},
    {CRISIS_EXPIRED, CRISIS_EV_REVIEW,  CRISIS_STANDBY},
};

enum CrisisAction : uint8_t {
    CRISIS_DEPLOY_RESCUE_DRONES = 0,
    CRISIS_REROUTE_POWER,
    CRISIS_ISOLATE_ZONE,
    CRISIS_RATION,
    CRISIS_PRIORITIZE_LIFE_SUPPORT,
    CRISIS_REPORT_FACTS,
    CRISIS_OPEN_DASHBOARD,
    CRISIS_ALERT_CITIZENS,
    CRISIS_ACTION_COUNT
};

constexpr uint16_t crisis_bit(CrisisAction action) { return uint16_t(1u << action); }

enum CrisisKind : uint8_t {
    CRISIS_MINING_ACCIDENT = 0,
    CRISIS_RESOURCE_SHORTAGE,
    CRISIS_MISINFORMATION,
    CRISIS_KIND_COUNT
};

struct CrisisProtocolText {
    const char *id;
    const char *title;
    // The least that triggers it: beings hurt or trapped, percent short of
    // the resource, verified false reports. The spec says "above threshold"
    // and leaves the numbers open.
    int trigger_at;
    int duration_hours;
    uint16_t actions;
};

// §3.2, in CrisisKind order.
inline constexpr CrisisProtocolText CRISIS_PROTOCOLS[] = {
    {"PAP-ISRU-01", "Mining Accident Response", 1, 48,
     crisis_bit(CRISIS_DEPLOY_RESCUE_DRONES) | crisis_bit(CRISIS_REROUTE_POWER) | crisis_bit(CRISIS_ISOLATE_ZONE)},
    {"PAP-ECON-02", "Resource Shortage Stabilization", 50, 72,
     crisis_bit(CRISIS_RATION) | crisis_bit(CRISIS_PRIORITIZE_LIFE_SUPPORT)},
    {"PAP-INFO-03", "Misinformation Containment", 1, 24,
     crisis_bit(CRISIS_REPORT_FACTS) | crisis_bit(CRISIS_OPEN_DASHBOARD) | crisis_bit(CRISIS_ALERT_CITIZENS)},
};
static_assert(sizeof(CRISIS_PROTOCOLS) / sizeof(CRISIS_PROTOCOLS[0]) == CRISIS_KIND_COUNT,
              "one protocol per CrisisKind");

class CrisisProtocol {
public:
    explicit CrisisProtocol(CrisisKind kind = CRISIS_MINING_ACCIDENT) : kind_(kind) {}

    // Each returns false, changing nothing, when it isn't allowed.

    // An incident triggers a protocol once (§4.3), so nobody can restart the
    // clock by reporting the same accident again. Ids count up from 1.
    bool trigger(int incident, int measure);
    // Refused if this protocol doesn't list the action, or it would run past
    // the sunset. The sunset comes by itself when the last hour is used.
    bool act(CrisisAction action, int hours);
    bool stand_down();
    bool review();
    // For anything else a council might try. Never true.
    bool request(CrisisEvent event);

    const CrisisProtocolText &text() const { return CRISIS_PROTOCOLS[kind_]; }
    CrisisPhase phase() const { return phase_; }
    int hours_left() const { return hours_left_; }
    int refused_requests() const { return refused_requests_; }

private:
    bool apply(CrisisEvent event);

    CrisisKind kind_;
    CrisisPhase phase_ = CRISIS_STANDBY;
    int hours_left_ = 0;
    int last_incident_ = 0;
    int refused_requests_ = 0;
};

const char *to_string(CrisisPhase p);

} // namespace core
