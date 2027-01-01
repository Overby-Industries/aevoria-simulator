#include "swarm_mind.hpp"

namespace core {

namespace {

const SwarmTransition *find_row(SwarmState from, SwarmEvent event) {
    for (const SwarmTransition &row : SWARM_TABLE) {
        if (row.from == from && row.event == event) {
            return &row;
        }
    }
    return nullptr;
}

int longest_rest() {
    int longest = 0;
    for (const SwarmTransition &row : SWARM_TABLE) {
        if (row.rest_shifts > longest) {
            longest = row.rest_shifts;
        }
    }
    return longest;
}

} // namespace

SwarmStep SwarmMind::step(SwarmEvent event) {
    SwarmStep out;
    const SwarmTransition *row = find_row(state_, event);
    if (row == nullptr) {
        return out;
    }

    out.accepted = true;
    out.yield_percent = row->yield_percent;
    out.forced = row->forced;
    out.failure = row->failure;

    if (event == SWARM_EV_REST) {
        if (state_ != SWARM_CONSOLIDATING) {
            rest_remaining_ = row->rest_shifts;
        }
        // This shift counts toward the rest, so a swarm that needs one shift
        // is ready again for the next.
        --rest_remaining_;
        state_ = rest_remaining_ > 0 ? SWARM_CONSOLIDATING : SWARM_RESTED;
        return out;
    }

    state_ = row->to;
    return out;
}

bool SwarmMind::restore(int state, int rest_remaining) {
    if (state < 0 || state >= SWARM_STATE_COUNT) {
        return false;
    }
    const bool resting = state == SWARM_CONSOLIDATING;
    if (resting ? (rest_remaining < 1 || rest_remaining >= longest_rest()) : rest_remaining != 0) {
        return false;
    }
    state_ = static_cast<SwarmState>(state);
    rest_remaining_ = rest_remaining;
    return true;
}

const char *to_string(SwarmState s) {
    switch (s) {
        case SWARM_RESTED: return "Rested";
        case SWARM_WORKING: return "Working";
        case SWARM_STRAINED: return "Strained";
        case SWARM_DRIFTING: return "Drifting";
        case SWARM_HALLUCINATING: return "Hallucinating";
        case SWARM_HALTED: return "Halted";
        case SWARM_CONSOLIDATING: return "Consolidating";
        case SWARM_STATE_COUNT: break;
    }
    return "Unknown";
}

} // namespace core
