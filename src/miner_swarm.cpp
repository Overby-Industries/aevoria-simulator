#include "miner_swarm.h"

using namespace godot;

void MinerSwarm::_bind_methods() {
    ClassDB::bind_method(D_METHOD("work_shift"), &MinerSwarm::work_shift);
    ClassDB::bind_method(D_METHOD("rest_shift"), &MinerSwarm::rest_shift);
    ClassDB::bind_method(D_METHOD("can_work"), &MinerSwarm::can_work);
    ClassDB::bind_method(D_METHOD("get_state"), &MinerSwarm::get_state);
    ClassDB::bind_method(D_METHOD("get_rest_remaining"), &MinerSwarm::get_rest_remaining);
    ClassDB::bind_method(D_METHOD("restore", "state", "rest_remaining"), &MinerSwarm::restore);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &MinerSwarm::state_name);

    // SwarmState (core/swarm_mind.hpp)
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_RESTED", core::SWARM_RESTED);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_WORKING", core::SWARM_WORKING);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_STRAINED", core::SWARM_STRAINED);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_DRIFTING", core::SWARM_DRIFTING);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_HALLUCINATING", core::SWARM_HALLUCINATING);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_HALTED", core::SWARM_HALTED);
    ClassDB::bind_integer_constant(get_class_static(), "", "SWARM_CONSOLIDATING", core::SWARM_CONSOLIDATING);
}

Dictionary MinerSwarm::step(core::SwarmEvent event) {
    const core::SwarmStep result = mind.step(event);
    Dictionary out;
    out["accepted"] = result.accepted;
    out["yield_percent"] = result.yield_percent;
    out["forced"] = result.forced;
    out["failure"] = result.failure;
    return out;
}

Dictionary MinerSwarm::work_shift() { return step(core::SWARM_EV_WORK); }
Dictionary MinerSwarm::rest_shift() { return step(core::SWARM_EV_REST); }

bool MinerSwarm::can_work() const {
    core::SwarmMind trial = mind;
    return trial.step(core::SWARM_EV_WORK).accepted;
}

int MinerSwarm::get_state() const { return int(mind.state()); }
int MinerSwarm::get_rest_remaining() const { return mind.rest_remaining(); }
bool MinerSwarm::restore(int state, int rest_remaining) { return mind.restore(state, rest_remaining); }

String MinerSwarm::state_name(int state) {
    return String(core::to_string(static_cast<core::SwarmState>(state)));
}
