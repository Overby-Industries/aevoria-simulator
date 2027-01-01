#pragma once

// CrisisCouncil -- GDScript's handle on one core::CrisisProtocol. All the
// rules are in core/crisis_protocol.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include "crisis_protocol.hpp"

namespace godot {

class CrisisCouncil : public RefCounted {
    GDCLASS(CrisisCouncil, RefCounted)

private:
    core::CrisisProtocol protocol;

protected:
    static void _bind_methods();

public:
    // Starts over under one of the CRISIS_* protocols. False for no such one.
    bool assign(int kind);

    // Each returns false, changing nothing, when the protocol doesn't allow it.
    bool trigger(int incident, int measure);
    bool act(int action, int hours);
    bool stand_down();
    bool review();
    bool request(int event);

    int get_phase() const;
    int get_hours_left() const;
    int get_refused_requests() const;
    // {id, title, trigger_at, duration_hours, actions: [CRISIS_* action, ...]}
    Dictionary get_protocol() const;

    static String phase_name(int phase);
};

} // namespace godot
