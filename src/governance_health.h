#pragma once

// GovernanceHealth -- GDScript's handle on one core::GovernanceHealth. All
// the rules are in core/governance_health.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include "governance_health.hpp"

namespace godot {

class GovernanceHealth : public RefCounted {
    GDCLASS(GovernanceHealth, RefCounted)

private:
    core::GovernanceHealth health;

protected:
    static void _bind_methods();

public:
    // One score for each HealthDimension, in order. Returns false, and the
    // year doesn't pass, if there aren't five.
    bool publish(const PackedInt32Array &scores, int attendance, int largest_share);

    int get_year() const;
    int get_score(int dimension) const;
    int get_index() const;
    int get_status() const;
    int get_fall() const;
    bool is_court_review() const;
    int get_risks() const;
    bool is_review_due() const;

    static bool is_over_limit(int share);
    static int max_score(int dimension);
    static String dimension_name(int dimension);
    static String status_name(int status);
};

} // namespace godot
