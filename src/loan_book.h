#pragma once

// LoanBook -- GDScript's handle on one core::LoanBook. All the rules are in
// core/loan_book.hpp; this only converts types.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>

#include "loan_book.hpp"

namespace godot {

class LoanBook : public RefCounted {
    GDCLASS(LoanBook, RefCounted)

private:
    core::LoanBook book;

    bool has(int loan) const { return loan >= 0 && loan < book.count(); }

protected:
    static void _bind_methods();

public:
    // Starts over with no loans.
    void open(int annual_revenue);
    // The new loan's id.
    int offer(int offered, int free_quarters, int rate_percent, int exit_fee, int clauses);

    // Each returns false, changing nothing, when the Code doesn't allow it.
    bool publish(int loan);
    bool strike(int loan, int clause);
    bool vote(int loan, int yes, int no);
    bool draw(int loan, int amount);
    bool repay(int loan);
    bool request(int event);

    void end_quarter();

    // For a loan that doesn't exist: -1 for the state, 0 for the rest.
    int get_state(int loan) const;
    int get_clauses(int loan) const;
    int get_owed(int loan) const;
    int get_payoff(int loan) const;
    int get_limit() const;
    int get_room() const;
    int get_refused_requests() const;

    static String state_name(int state);
};

} // namespace godot
