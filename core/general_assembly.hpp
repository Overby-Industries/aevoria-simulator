#pragma once

// GeneralAssembly -- one proposal's way through the General Assembly.
//
// The steps, days and thresholds are the Code's own
// (cur/governance/pddc-governance-mechanics.md Part 2, and §4.3 and §4.4 of
// cur/progressive-direct-democracy-constitution.md). Every Full Member has
// one vote and no vote weighs more than another. Skipping the debate, voting
// for somebody else, weighing votes, striking a voter off and vetoing the
// result are all events here too, and PROPOSAL_TABLE has no row for any of
// them.
//
// Same shape as CrisisProtocol: constexpr tables, no randomness, no engine
// types. Days pass only when pass_days() is called.

#include <cstdint>
#include <vector>

namespace core {

enum ProposalState : uint8_t {
    PROPOSAL_RESTING = 0,  // submitted, the Court hasn't ruled yet (§2.2(c))
    PROPOSAL_RETURNED,     // the Court found a fault; the author may fix it
    PROPOSAL_DEBATE,       // cleared and published, debate clock running
    PROPOSAL_VOTING,
    PROPOSAL_REJECTED,
    PROPOSAL_ENACTED,      // passed and published, not in effect yet
    PROPOSAL_IN_FORCE,
    PROPOSAL_STATE_COUNT
};

enum ProposalEvent : uint8_t {
    PROPOSAL_EV_CLEAR = 0,
    PROPOSAL_EV_FLAG,
    PROPOSAL_EV_AMEND,
    PROPOSAL_EV_OPEN_VOTE,
    PROPOSAL_EV_PASS,
    PROPOSAL_EV_FAIL,
    PROPOSAL_EV_NO_QUORUM,
    PROPOSAL_EV_TAKE_EFFECT,
    // What nobody may do. No row accepts these. (A unanimous Assembly could
    // shorten a debate, §2.3(c). That isn't modelled.)
    PROPOSAL_EV_SKIP_DEBATE,   // §2.3(c)
    PROPOSAL_EV_PROXY_VOTE,    // §1.6(d)
    PROPOSAL_EV_WEIGH_VOTES,   // one citizen, one vote
    PROPOSAL_EV_STRIKE_VOTER,  // a captured faction keeps its vote too
    PROPOSAL_EV_VETO,          // no institution overrides the Assembly
    PROPOSAL_EVENT_COUNT
};

struct ProposalTransition {
    ProposalState from;
    ProposalEvent event;
    ProposalState to;
};

// Every legal step. An amendment goes back to the Court with a new compliance
// declaration, so a fault can't be slipped in halfway through the debate, and
// being cleared again is what restarts the clock (§2.4).
inline constexpr ProposalTransition PROPOSAL_TABLE[] = {
    {PROPOSAL_RESTING,  PROPOSAL_EV_CLEAR,       PROPOSAL_DEBATE},
    {PROPOSAL_RESTING,  PROPOSAL_EV_FLAG,        PROPOSAL_RETURNED},
    {PROPOSAL_RETURNED, PROPOSAL_EV_AMEND,       PROPOSAL_RESTING},
    {PROPOSAL_DEBATE,   PROPOSAL_EV_AMEND,       PROPOSAL_RESTING},
    {PROPOSAL_DEBATE,   PROPOSAL_EV_OPEN_VOTE,   PROPOSAL_VOTING},
    {PROPOSAL_VOTING,   PROPOSAL_EV_PASS,        PROPOSAL_ENACTED},
    {PROPOSAL_VOTING,   PROPOSAL_EV_FAIL,        PROPOSAL_REJECTED},
    {PROPOSAL_VOTING,   PROPOSAL_EV_NO_QUORUM,   PROPOSAL_DEBATE},  // vote deferred (§1.6(b))
    {PROPOSAL_ENACTED,  PROPOSAL_EV_TAKE_EFFECT, PROPOSAL_IN_FORCE},
};

enum ProposalKind : uint8_t {
    PROPOSAL_ORDINARY = 0,  // majority of the votes cast (§4.4(a))
    PROPOSAL_NEW_SECTOR,    // two thirds of them (§4.4(b))
    PROPOSAL_KIND_COUNT
};

// What the Court looks for in the compliance declaration. Any of them sends
// the proposal back. Combine with |.
enum ProposalFault : uint8_t {
    PROPOSAL_FAULT_NONE = 0,
    PROPOSAL_FAULT_EMERGENCY_POWER = 1 << 0,   // §12.6, whatever it's called
    PROPOSAL_FAULT_SUSPENDS_RIGHT = 1 << 1,    // §10.1
    PROPOSAL_FAULT_FORBIDDEN_STATE = 1 << 2,   // §12.3(a)
};

struct AssemblyTally {
    int yes = 0;
    int no = 0;
    bool quorum = false;
    bool passed = false;
};

class GeneralAssembly {
public:
    static constexpr int COURT_DAYS = 7;    // §2.1(c)
    static constexpr int DEBATE_DAYS = 14;  // §2.3(a)
    static constexpr int VOTING_DAYS = 2;   // 48 hours, §4.4(e)
    static constexpr int EFFECT_DAYS = 3;   // 72 hours after publication, §2.5(b)
    static constexpr int QUORUM_PERCENT = 10;  // §4.3(c)
    static constexpr int QUORUM_FLOOR = 50;

    // Submits the proposal. Member ids run from 0 to members - 1.
    explicit GeneralAssembly(int members = 0, ProposalKind kind = PROPOSAL_ORDINARY, uint8_t faults = 0);

    // The Court's ruling and the day a law takes effect come by themselves.
    void pass_days(int days);

    // Each returns false, changing nothing, when it isn't allowed.

    bool amend(uint8_t faults);
    // Refused until the debate has had its full 14 days.
    bool open_vote();
    // One vote per member, and it stands once it's cast.
    bool cast(int member, bool yes);
    // Refused until the vote has been open for 48 hours.
    bool close_vote();
    // For anything else somebody might try. Never true.
    bool request(ProposalEvent event);

    ProposalState state() const { return state_; }
    int day() const { return day_; }
    // Until the Court rules, the vote may open, the vote may close, or the
    // law takes effect, whichever this state waits for. 0 if it waits on a
    // person.
    int days_left() const;
    int quorum_needed() const;
    AssemblyTally tally() const;
    int refused_requests() const { return refused_requests_; }

private:
    enum Ballot : uint8_t { NOT_CAST = 0, YES, NO };

    bool apply(ProposalEvent event);

    std::vector<Ballot> ballots_;
    ProposalKind kind_;
    uint8_t faults_;
    ProposalState state_ = PROPOSAL_RESTING;
    int day_ = 0;
    int days_here_ = 0;    // in this state
    int debate_days_ = 0;  // since it was last cleared; a deferred vote keeps them
    int refused_requests_ = 0;
};

const char *to_string(ProposalState s);

} // namespace core
