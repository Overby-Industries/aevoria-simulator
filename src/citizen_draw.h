#pragma once

// CitizenDraw -- GDScript's handle on one core::Sortition. All the rules are
// in core/sortition.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include "sortition.hpp"

namespace godot {

class CitizenDraw : public RefCounted {
    GDCLASS(CitizenDraw, RefCounted)

private:
    core::Sortition draw_;

protected:
    static void _bind_methods();

public:
    static PackedInt32Array pick(int listed, int count, const PackedInt32Array &numbers);
    static int steer(int listed, const PackedInt32Array &others, const PackedInt32Array &wanted);
    static int64_t seal_of(int number, int64_t salt);

    // Each returns false, changing nothing, when it isn't allowed.
    bool correct_list(int listed);
    bool publish_list();
    bool bring_sealed(int64_t seal);
    bool bring_aloud(int number);
    bool open(int witness, int number, int64_t salt);
    bool draw();
    bool step_aside(int member);
    bool seat();
    bool request(int event);

    int get_state() const;
    int get_listed() const;
    int get_witnesses() const;
    bool is_open(int witness) const;
    PackedInt32Array get_members() const;
    PackedInt32Array get_numbers() const;
    int get_faults() const;
    int get_refused_requests() const;
};

} // namespace godot
