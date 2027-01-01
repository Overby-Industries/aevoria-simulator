#pragma once

// MinerSwarm -- GDScript's handle on one core::SwarmMind. All the rules are
// in core/swarm_mind.hpp; this only converts types. RefCounted rather than
// Node because a level holds several in an array and none needs the tree.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include "swarm_mind.hpp"

namespace godot {

class MinerSwarm : public RefCounted {
    GDCLASS(MinerSwarm, RefCounted)

private:
    core::SwarmMind mind;

    Dictionary step(core::SwarmEvent event);

protected:
    static void _bind_methods();

public:
    // Each runs one shift and returns {accepted, yield_percent, forced,
    // failure}. Not accepted means the swarm refused and nothing changed.
    Dictionary work_shift();
    Dictionary rest_shift();

    // Whether work_shift() would be accepted right now.
    bool can_work() const;

    int get_state() const;
    int get_rest_remaining() const;
    bool restore(int state, int rest_remaining);

    static String state_name(int state);
};

} // namespace godot
