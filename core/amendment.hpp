#pragma once

// Amendment -- one change to the constitution, from publication to law.
//
// The Code sorts every change into a type by what it touches, and the type
// decides how hard it is to pass (cur/pddc-amendment-and-safeguards.md Parts 2
// to 6). Filing a change under too small a type is how somebody would get it
// past the reviews, so any citizen may take the filing to the Court for ten
// days (§2.2), and a change that lands in Type A or B gets the full review
// (§3.4). One that breaks §1.3 or §1.4 is void and no vote can save it.
//
// Shortening the wait, vetoing the result, striking a voter off and skipping
// the referendum are all events here too, and AMENDMENT_TABLE has no row for
// any of them.
//
// Same shape as GeneralAssembly: constexpr tables, no randomness, no engine
// types. Days pass only when pass_days() is called.

#include <cstdint>

namespace core {

enum AmendmentState : uint8_t {
    AMENDMENT_PUBLISHED = 0,  // everyone can read it, and the clock is running
    AMENDMENT_CHALLENGED,     // the Court is deciding its type
    AMENDMENT_REFERENDUM,     // the first vote passed, now every citizen is asked
    AMENDMENT_RATIFIED,       // passed, not in effect yet
    AMENDMENT_IN_FORCE,
    AMENDMENT_REJECTED,
    AMENDMENT_VOID,
    AMENDMENT_STATE_COUNT
};

enum AmendmentEvent : uint8_t {
    AMENDMENT_EV_PETITION = 0,
    AMENDMENT_EV_REFILE,   // the Court moved it to another type
    AMENDMENT_EV_DISMISS,  // the type was right
    AMENDMENT_EV_ENJOIN,
    AMENDMENT_EV_PASS,     // the only vote it needs
    AMENDMENT_EV_REFER,    // the first of two
    AMENDMENT_EV_FAIL,
    AMENDMENT_EV_TAKE_EFFECT,
    // What nobody may do. No row accepts these.
    AMENDMENT_EV_SHORTEN,          // §4.1
    AMENDMENT_EV_VETO,             // no office overrules the citizens
    AMENDMENT_EV_STRIKE_VOTER,     // a captured faction keeps its vote too
    AMENDMENT_EV_SKIP_REFERENDUM,  // §6.1(c), §6.2(b)
    AMENDMENT_EVENT_COUNT
};

struct AmendmentTransition {
    AmendmentState from;
    AmendmentEvent event;
    AmendmentState to;
};

// Every legal step.
inline constexpr AmendmentTransition AMENDMENT_TABLE[] = {
    {AMENDMENT_PUBLISHED,  AMENDMENT_EV_PETITION,    AMENDMENT_CHALLENGED},
    {AMENDMENT_CHALLENGED, AMENDMENT_EV_REFILE,      AMENDMENT_PUBLISHED},
    {AMENDMENT_CHALLENGED, AMENDMENT_EV_DISMISS,     AMENDMENT_PUBLISHED},
    {AMENDMENT_PUBLISHED,  AMENDMENT_EV_ENJOIN,      AMENDMENT_VOID},
    {AMENDMENT_PUBLISHED,  AMENDMENT_EV_PASS,        AMENDMENT_RATIFIED},
    {AMENDMENT_PUBLISHED,  AMENDMENT_EV_REFER,       AMENDMENT_REFERENDUM},
    {AMENDMENT_PUBLISHED,  AMENDMENT_EV_FAIL,        AMENDMENT_REJECTED},
    {AMENDMENT_REFERENDUM, AMENDMENT_EV_PASS,        AMENDMENT_RATIFIED},
    {AMENDMENT_REFERENDUM, AMENDMENT_EV_FAIL,        AMENDMENT_REJECTED},
    {AMENDMENT_RATIFIED,   AMENDMENT_EV_TAKE_EFFECT, AMENDMENT_IN_FORCE},
};

// §2.1. Type A's first vote is a Constitutional Convention's. How one is
// called and who sits in it isn't modelled.
enum AmendmentType : uint8_t {
    AMENDMENT_TYPE_A = 0,  // entrenched
    AMENDMENT_TYPE_B,      // foundational
    AMENDMENT_TYPE_C,      // structural
    AMENDMENT_TYPE_D,      // operational
    AMENDMENT_TYPE_COUNT
};

// What each type has to go through. The Constitution (§15.2) asks less of
// some types than the Safeguards do. These are the Safeguards' numbers, and
// whatever meets them meets both.
struct AmendmentTrack {
    int publication_days;  // §4.1
    int classes;           // public education, §4.2
    int sessions;          // of debate, §4.3
    int yes, of;           // the share the first vote needs, Part 6
    int quorum_percent;    // of all citizens; 0 for a Convention
    int wait_days;         // from the first vote to the referendum, §6.1(b)
    int turnout_percent;   // 0 means no referendum
    bool court_review;     // §3.4
};

inline constexpr AmendmentTrack AMENDMENT_TRACKS[AMENDMENT_TYPE_COUNT] = {
    {90, 3, 3, 2, 3, 0, 30, 50, true},
    {60, 3, 2, 3, 4, 50, 0, 40, true},
    {60, 0, 1, 3, 4, 50, 0, 0, false},
    {30, 0, 1, 2, 3, 40, 0, 0, false},
};

// What the Court's review looks for (§1.3, §1.4). Combine with |.
enum AmendmentFault : uint8_t {
    AMENDMENT_FAULT_NONE = 0,
    AMENDMENT_FAULT_EMERGENCY_POWER = 1 << 0,
    AMENDMENT_FAULT_REDUCES_RIGHT = 1 << 1,
    AMENDMENT_FAULT_LOWERS_THRESHOLD = 1 << 2,
    AMENDMENT_FAULT_OUTSIDE_CONTROL = 1 << 3,
};

class Amendment {
public:
    static constexpr int PETITION_DAYS = 10;  // §2.2
    static constexpr int RULING_DAYS = 21;    // §2.2
    static constexpr int REVIEW_DAYS = 30;    // §3.4
    static constexpr int EFFECT_DAYS = 14;    // §6.6

    // Publishes it. `filed` is the type it claims, `actual` the one it is.
    explicit Amendment(int citizens = 0, AmendmentType filed = AMENDMENT_TYPE_D,
                       AmendmentType actual = AMENDMENT_TYPE_D, uint8_t faults = 0)
        : citizens_(citizens), type_(filed), actual_(actual), faults_(faults) {}

    // Rulings, reviews and the day it takes effect come by themselves.
    void pass_days(int days);

    // Each returns false, changing nothing, when it isn't allowed.

    // Once, in the first ten days. Being refiled starts the publication over.
    bool petition();
    bool hold_class();
    bool hold_session();
    // Refused until the publication, classes and debates are done, and when
    // too few citizens vote for the count to stand.
    bool vote(int yes, int no);
    // Three quarters of the votes cast. Too small a turnout fails it. (Type A
    // gets a second try, §6.1. That isn't modelled.)
    bool referendum(int yes, int no);
    // For anything else somebody might try. Never true.
    bool request(AmendmentEvent event);

    AmendmentState state() const { return state_; }
    AmendmentType type() const { return type_; }
    const AmendmentTrack &track() const { return AMENDMENT_TRACKS[type_]; }
    int day() const { return day_; }
    int publication_days_left() const;
    bool ready_for_vote() const;
    int quorum_needed() const { return share_of_citizens(track().quorum_percent); }
    int refused_requests() const { return refused_requests_; }

private:
    bool apply(AmendmentEvent event);
    int share_of_citizens(int percent) const { return (citizens_ * percent + 99) / 100; }

    int citizens_;
    AmendmentType type_;
    AmendmentType actual_;
    uint8_t faults_;
    AmendmentState state_ = AMENDMENT_PUBLISHED;
    bool petitioned_ = false;
    int day_ = 0;
    int days_here_ = 0;       // in this state
    int published_days_ = 0;  // as its present type; a challenge doesn't stop them
    int classes_ = 0;
    int sessions_ = 0;
    int refused_requests_ = 0;
};

const char *to_string(AmendmentState s);

} // namespace core
