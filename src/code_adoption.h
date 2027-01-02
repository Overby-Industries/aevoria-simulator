#pragma once

// CodeAdoption -- GDScript's handle on one core::CodeAdoption. All the rules
// are in core/code_adoption.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

#include "code_adoption.hpp"

namespace godot {

class CodeAdoption : public RefCounted {
    GDCLASS(CodeAdoption, RefCounted)

private:
    core::CodeAdoption adoption;

protected:
    static void _bind_methods();

public:
    // Each returns false, changing nothing, when it isn't allowed.
    bool alter(int change);
    bool take_back(int change);
    bool vote(int yes, int no);
    bool request(int event);

    void pass_days(int days);

    int get_state() const;
    int get_changes() const;
    int get_council_days_left() const;
    int get_refused_requests() const;

    static int votes_needed(int cast);
};

} // namespace godot
