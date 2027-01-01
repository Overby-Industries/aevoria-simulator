#pragma once

// Amendment -- GDScript's handle on one core::Amendment. All the rules are in
// core/amendment.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>

#include "amendment.hpp"

namespace godot {

class Amendment : public RefCounted {
    GDCLASS(Amendment, RefCounted)

private:
    core::Amendment amendment;

protected:
    static void _bind_methods();

public:
    // Starts over with a new change, published today. `filed` is the type it
    // claims, `actual` the one it is. False for an unknown type.
    bool publish(int citizens, int filed, int actual, int faults);
    void pass_days(int days);

    // Each returns false, changing nothing, when the Code doesn't allow it.
    bool petition();
    bool hold_class();
    bool hold_session();
    bool vote(int yes, int no);
    bool referendum(int yes, int no);
    bool request(int event);

    int get_state() const;
    int get_type() const;
    int get_day() const;
    int get_publication_days_left() const;
    bool is_ready_for_vote() const;
    int get_classes_needed() const;
    int get_sessions_needed() const;
    int get_quorum_needed() const;
    int get_refused_requests() const;

    static String state_name(int state);
};

} // namespace godot
