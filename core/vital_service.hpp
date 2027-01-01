#pragma once

// VitalService -- the failure and recovery state machine of one built unit
// that provides a Vital Continuity Service (shelter, power, sanitation,
// healthcare).
//
// The order of the steps is the constitutional response sequence in
// cur/foundation/cur-foundation-013.md: a failure is detected, continuity is
// restored, and only then comes the root cause and the improvement that
// stops it happening again. "Restoration of continuity shall take precedence
// over fault assignment", so reinforcing a unit that is still down isn't a
// legal step.
//
// Same shape as core/swarm_mind.hpp: one constexpr table, no randomness, no
// clock, no engine types.

#include <cstdint>

namespace core {

// Saved to disk by number (godot/scripts/faction_home_base.gd). Only ever
// add new states at the end.
enum ServiceState : uint8_t {
    SERVICE_RUNNING = 0,
    SERVICE_FAILED,      // down; provides nothing until repaired
    SERVICE_RESTORED,    // working again, but the cause is still there
    SERVICE_REINFORCED,  // cause fixed; rides out the next missed upkeep
    SERVICE_STATE_COUNT
};

enum ServiceEvent : uint8_t {
    SERVICE_EV_MISS_UPKEEP = 0,  // a supply cycle ran short of spare parts
    SERVICE_EV_REPAIR,           // continuity restored
    SERVICE_EV_REINFORCE,        // root cause found and fixed
};

struct ServiceTransition {
    ServiceState from;
    ServiceEvent event;
    ServiceState to;
};

// Every legal step. A (state, event) pair with no row is refused.
inline constexpr ServiceTransition SERVICE_TABLE[] = {
    {SERVICE_RUNNING,    SERVICE_EV_MISS_UPKEEP, SERVICE_FAILED},
    {SERVICE_RESTORED,   SERVICE_EV_MISS_UPKEEP, SERVICE_FAILED},
    {SERVICE_REINFORCED, SERVICE_EV_MISS_UPKEEP, SERVICE_RUNNING},

    {SERVICE_FAILED,     SERVICE_EV_REPAIR,      SERVICE_RESTORED},
    {SERVICE_RESTORED,   SERVICE_EV_REINFORCE,   SERVICE_REINFORCED},
};

class VitalService {
public:
    // Returns false, changing nothing, for a step the table doesn't have.
    bool step(ServiceEvent event);

    ServiceState state() const { return state_; }
    bool provides_service() const { return state_ != SERVICE_FAILED; }
    // Times this unit has ever failed, whether or not it was repaired.
    int failures() const { return failures_; }

    // Puts back a saved unit. Refused, changing nothing, for a combination
    // step() could never have produced.
    bool restore(int state, int failures);

private:
    ServiceState state_ = SERVICE_RUNNING;
    int failures_ = 0;
};

const char *to_string(ServiceState s);

} // namespace core
