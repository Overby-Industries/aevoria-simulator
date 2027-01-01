#pragma once

// VitalServiceUnit -- GDScript's handle on one core::VitalService. All the
// rules are in core/vital_service.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>

#include "vital_service.hpp"

namespace godot {

class VitalServiceUnit : public RefCounted {
    GDCLASS(VitalServiceUnit, RefCounted)

private:
    core::VitalService service;

protected:
    static void _bind_methods();

public:
    // Each returns false, changing nothing, when the step isn't legal from
    // the current state.
    bool miss_upkeep();
    bool repair();
    bool reinforce();

    bool provides_service() const;
    int get_state() const;
    int get_failures() const;
    bool restore(int state, int failures);

    static String state_name(int state);
};

} // namespace godot
