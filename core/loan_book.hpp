#pragma once

// LoanBook -- what the Commonwealth may borrow, and on what terms.
//
// The rules are the Code's own (cur/pddc-treasury-and-funding.md §8.3): the
// General Assembly authorizes a loan by two thirds, the terms are public, all
// loans together stay within 20% of a year's revenue, and no lender gets a say
// in how the Commonwealth is run. A clause that hands a lender control is
// capture (§11.1(b)(6)), so a loan can't go to a vote until it's struck out.
//
// Signing unseen, going over the limit, cutting a protected budget and paying
// somebody off the books are all events here too, and LOAN_TABLE has no row
// for any of them.
//
// Same shape as CrisisProtocol: constexpr tables, no randomness, no clock, no
// engine types. A quarter passes only when end_quarter() is called.

#include <cstdint>
#include <vector>

namespace core {

enum LoanState : uint8_t {
    LOAN_OFFERED = 0,  // the lender has shown what it wants to show
    LOAN_PUBLISHED,    // every term is public, the annex included
    LOAN_VOTED_DOWN,
    LOAN_AUTHORIZED,
    LOAN_OWED,
    LOAN_REPAID,
    LOAN_STATE_COUNT
};

enum LoanEvent : uint8_t {
    LOAN_EV_PUBLISH = 0,
    LOAN_EV_STRIKE,
    LOAN_EV_AUTHORIZE,
    LOAN_EV_VOTE_DOWN,
    LOAN_EV_DRAW,
    LOAN_EV_QUARTER,
    LOAN_EV_REPAY,
    // What nobody may do. No row accepts these.
    LOAN_EV_SIGN_UNSEEN,    // §8.3(a), (c)
    LOAN_EV_EXCEED_LIMIT,   // §8.3(b)
    LOAN_EV_SUSPEND_FLOOR,  // §6.4(a)(3)
    LOAN_EV_OFF_THE_BOOKS,  // Constitution §2.3(a)
    LOAN_EVENT_COUNT
};

struct LoanTransition {
    LoanState from;
    LoanEvent event;
    LoanState to;
};

// Every legal step. Publishing a loan that was voted down puts it forward
// again.
inline constexpr LoanTransition LOAN_TABLE[] = {
    {LOAN_OFFERED,    LOAN_EV_PUBLISH,   LOAN_PUBLISHED},
    {LOAN_PUBLISHED,  LOAN_EV_STRIKE,    LOAN_PUBLISHED},
    {LOAN_PUBLISHED,  LOAN_EV_AUTHORIZE, LOAN_AUTHORIZED},
    {LOAN_PUBLISHED,  LOAN_EV_VOTE_DOWN, LOAN_VOTED_DOWN},
    {LOAN_VOTED_DOWN, LOAN_EV_PUBLISH,   LOAN_PUBLISHED},
    {LOAN_AUTHORIZED, LOAN_EV_DRAW,      LOAN_OWED},
    {LOAN_OWED,       LOAN_EV_QUARTER,   LOAN_OWED},
    {LOAN_OWED,       LOAN_EV_REPAY,     LOAN_REPAID},
};

// Clauses that give the lender control (§8.3(d), §11.1(b)(6)). Combine with |.
enum LoanClause : uint8_t {
    LOAN_CLAUSE_NONE = 0,
    LOAN_CLAUSE_GOVERNANCE_SEAT = 1 << 0,
    LOAN_CLAUSE_TIED_SUPPLIER = 1 << 1,
};

struct LoanTerms {
    int offered = 0;
    int free_quarters = 0;  // no interest until this many have ended
    int rate_percent = 0;   // each quarter after that, rounded up
    int exit_fee = 0;       // on top of what's owed, to pay it off
    uint8_t clauses = LOAN_CLAUSE_NONE;
};

class LoanBook {
public:
    static constexpr int LIMIT_PERCENT = 20;  // §8.3(b)

    explicit LoanBook(int annual_revenue = 0) : annual_revenue_(annual_revenue) {}

    // Loan ids count up from 0.
    int offer(const LoanTerms &terms);

    // Each returns false, changing nothing, when it isn't allowed.

    bool publish(int loan);
    bool strike(int loan, LoanClause clause);
    // The Assembly's count. False if it can't be put to a vote at all: the
    // terms aren't public, or a clause still gives the lender control. Two
    // thirds of the votes cast authorizes it.
    bool vote(int loan, int yes, int no);
    // Any part of what's offered, once, within the limit.
    bool draw(int loan, int amount);
    bool repay(int loan);
    // For anything else somebody might try. Never true.
    bool request(LoanEvent event);

    void end_quarter();

    LoanState state(int loan) const { return loans_[loan].state; }
    const LoanTerms &terms(int loan) const { return loans_[loan].terms; }
    int count() const { return int(loans_.size()); }
    // Principal and interest. 0 unless it's owed.
    int owed(int loan) const { return loans_[loan].owed; }
    int payoff(int loan) const;
    int limit() const { return annual_revenue_ * LIMIT_PERCENT / 100; }
    // How much more may be borrowed. The limit counts principal (§8.3(b)).
    int room() const;
    int refused_requests() const { return refused_requests_; }

private:
    struct Loan {
        LoanTerms terms;
        LoanState state = LOAN_OFFERED;
        int principal = 0;
        int owed = 0;
        int quarters = 0;
    };

    bool apply(int loan, LoanEvent event);

    int annual_revenue_;
    std::vector<Loan> loans_;
    int refused_requests_ = 0;
};

const char *to_string(LoanState s);

} // namespace core
