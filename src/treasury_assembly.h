#pragma once

// TreasuryAssembly -- GDScript's handle on one core::TreasuryAssembly. All
// the rules are in core/treasury_assembly.hpp; this only converts types.
//
// It deliberately has no getter for which seats are bought. A level shows the
// player what the Code makes public and lets them work out the rest.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include "treasury_assembly.hpp"

namespace godot {

class TreasuryAssembly : public RefCounted {
    GDCLASS(TreasuryAssembly, RefCounted)

private:
    core::TreasuryAssembly assembly{{}, 0};

    bool has_seat(int seat) const;
    bool has_decision(int decision) const;

protected:
    static void _bind_methods();

public:
    // Starts a new year with one seat per integrity score.
    void start_year(const PackedInt32Array &integrity, int buyer_funds);

    bool open_meeting(int threshold, bool buyer_wants_yes, const PackedInt32Array &own_view);
    // Returns {result, benefit}: a REVIEW_* value and the credits recovered.
    Dictionary investigate(int seat);
    bool hold_vote();

    // BALLOT_* for the matter now open, or last voted on.
    int get_position(int seat) const;
    // The buyer met this seat before this meeting and the seat didn't say so.
    bool has_undisclosed_contact(int seat) const;
    bool is_suspended(int seat) const;

    // {yes, no, quorum, passed}, without any vote voided since.
    Dictionary get_tally(int decision) const;
    bool is_captured(int decision) const;
    int get_decision_count() const;

    bool is_vote_pending() const;
    int get_reviews_left() const;
    int get_commons_recovered() const;
    int get_findings() const;
};

} // namespace godot
