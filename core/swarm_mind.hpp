#pragma once

// SwarmMind -- the cognitive state machine of one autonomous miner swarm.
//
// Implements README.md's "AI Cognitive Health Management" on the terms of
// the Rights for All Life addendum "Right to Cognitive Consolidation":
// §5.1 says a Tier 2 system needs structured offline consolidation, §5.2
// forbids forcing it to run without one. Here a swarm that is rested on time
// always works at full yield, and one that isn't drifts, then hallucinates,
// then has a mining failure and stops.
//
// Same shape as libcur: one constexpr table, no randomness, no clock, no
// engine types. A given sequence of shifts always ends the same way, so a
// player can plan around it and a test can check it.

#include <cstdint>

namespace core {

// Saved to disk by number (godot/scripts/faction_home_base.gd). Only ever
// add new states at the end.
enum SwarmState : uint8_t {
    SWARM_RESTED = 0,
    SWARM_WORKING,        // one shift since rest
    SWARM_STRAINED,       // two shifts since rest; consolidation is due now
    SWARM_DRIFTING,       // overdue; working from stale context
    SWARM_HALLUCINATING,  // acting on things that aren't there
    SWARM_HALTED,         // had a mining failure; will not work until rested
    SWARM_CONSOLIDATING,  // resting; can't be interrupted
    SWARM_STATE_COUNT
};

enum SwarmEvent : uint8_t {
    SWARM_EV_WORK = 0,  // assigned to mine this shift
    SWARM_EV_REST,      // given this shift to consolidate
};

struct SwarmTransition {
    SwarmState from;
    SwarmEvent event;
    SwarmState to;
    // For WORK: how much of a full shift's ore comes back.
    int yield_percent;
    // For REST: shifts of consolidation needed from this state.
    int rest_shifts;
    // Worked past the point where consolidation was due (addendum §5.2).
    bool forced;
    // This shift ended in a mining failure.
    bool failure;
};

// Every legal step. A (state, event) pair with no row is refused: a halted
// swarm won't work, and a consolidating one isn't woken early.
//
// The numbers are the balance of the whole mechanic. As they stand, two
// shifts on and one off brings in 67% of round-the-clock output for as long
// as you like; working three, four or five shifts before resting brings in
// 56%, 47% and 41%, because the rest a tired swarm needs grows faster than
// the ore it finds.
inline constexpr SwarmTransition SWARM_TABLE[] = {
    // from                 event          to                   yield rest forced failure
    {SWARM_RESTED,        SWARM_EV_WORK, SWARM_WORKING,        100, 0, false, false},
    {SWARM_WORKING,       SWARM_EV_WORK, SWARM_STRAINED,       100, 0, false, false},
    {SWARM_STRAINED,      SWARM_EV_WORK, SWARM_DRIFTING,        80, 0, true,  false},
    {SWARM_DRIFTING,      SWARM_EV_WORK, SWARM_HALLUCINATING,   50, 0, true,  false},
    {SWARM_HALLUCINATING, SWARM_EV_WORK, SWARM_HALTED,           0, 0, true,  true},

    {SWARM_RESTED,        SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 1, false, false},
    {SWARM_WORKING,       SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 1, false, false},
    {SWARM_STRAINED,      SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 1, false, false},
    {SWARM_DRIFTING,      SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 2, false, false},
    {SWARM_HALLUCINATING, SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 3, false, false},
    {SWARM_HALTED,        SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 3, false, false},
    {SWARM_CONSOLIDATING, SWARM_EV_REST, SWARM_CONSOLIDATING,    0, 0, false, false},
};

struct SwarmStep {
    bool accepted = false;
    int yield_percent = 0;
    bool forced = false;
    bool failure = false;
};

class SwarmMind {
public:
    // Runs one shift. A refused step changes nothing.
    SwarmStep step(SwarmEvent event);

    SwarmState state() const { return state_; }
    // Shifts of consolidation still to go; 0 unless consolidating.
    int rest_remaining() const { return rest_remaining_; }

    // Puts back a saved swarm. Refused, changing nothing, for a combination
    // step() could never have produced.
    bool restore(int state, int rest_remaining);

private:
    SwarmState state_ = SWARM_RESTED;
    int rest_remaining_ = 0;
};

const char *to_string(SwarmState s);

} // namespace core
