#pragma once

// SignalVote -- GDScript's handle on core/signal_vote.hpp. All the rules are
// there; this only converts types. It holds nothing, so everything is static.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include "signal_vote.hpp"

namespace godot {

class SignalVote : public RefCounted {
    GDCLASS(SignalVote, RefCounted)

protected:
    static void _bind_methods();

public:
    // {pattern, action, value, odd}. Empty if there aren't three voices or
    // the rule doesn't exist.
    static Dictionary resolve(int rule, const PackedInt32Array &said);
    // The path that carries more than one voice, or -1.
    static int shared_path(const PackedInt32Array &paths);
};

} // namespace godot
