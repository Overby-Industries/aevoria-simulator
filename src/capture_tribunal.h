#pragma once

// CaptureTribunal -- GDScript's handle on one core::CaptureTribunal. All the
// rules are in core/capture_tribunal.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>

#include "capture_tribunal.hpp"

namespace godot {

class CaptureTribunal : public RefCounted {
    GDCLASS(CaptureTribunal, RefCounted)

private:
    core::CaptureTribunal tribunal;

protected:
    static void _bind_methods();

public:
    void pass_days(int days);

    // Each returns false, changing nothing, when the Code doesn't allow it.
    bool petition();
    bool submit(int proof);
    bool ask_order();
    bool request(int event);

    int get_state() const;
    int get_order() const;
    bool is_open() const;
    bool is_suspended() const;
    bool is_proven() const;
    int get_days_left() const;
    int get_refused_requests() const;

    static String state_name(int state);
    static String order_name(int order);
};

} // namespace godot
