#pragma once

// GeneralAssembly -- GDScript's handle on one core::GeneralAssembly. All the
// rules are in core/general_assembly.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include "general_assembly.hpp"

namespace godot {

class GeneralAssembly : public RefCounted {
    GDCLASS(GeneralAssembly, RefCounted)

private:
    core::GeneralAssembly assembly;

protected:
    static void _bind_methods();

public:
    // Starts over with a new proposal. False for an unknown kind.
    bool submit(int members, int kind, int faults);
    void pass_days(int days);

    // Each returns false, changing nothing, when the Code doesn't allow it.
    bool amend(int faults);
    bool open_vote();
    bool cast(int member, bool yes);
    bool close_vote();
    bool request(int event);

    int get_state() const;
    int get_day() const;
    int get_days_left() const;
    int get_quorum_needed() const;
    int get_refused_requests() const;
    // {yes, no, quorum, passed}
    Dictionary get_tally() const;

    static String state_name(int state);
};

} // namespace godot
