#pragma once

// CodeAdoption -- how a place with no government left takes up a Code that
// was written before it needed one.
//
// Until the vote, the Code binds nobody, so this is the one rule table in the
// game with a row for changing the Code to please somebody. What there is no
// row for is adopting a changed text: what passes then is another law.
//
// After the vote the Code's own rules hold: the Transitional Coordinating
// Council governs for thirty days and can't add to them (§18.2 of
// cur/progressive-direct-democracy-constitution.md). Asking to is an event
// here, and ADOPTION_TABLE has no row for it.
//
// Same shape as GeneralAssembly: constexpr tables, no randomness, no engine
// types. Days pass only when pass_days() is called.

#include <cstdint>

namespace core {

enum AdoptionState : uint8_t {
    ADOPTION_OPEN = 0,     // the text as written, and nobody bound by it yet
    ADOPTION_ALTERED,      // something in it was promised away
    ADOPTION_COUNCIL,      // adopted, and the Transitional Council governs
    ADOPTION_ESTABLISHED,  // the Council is over, its power with the Assembly
    ADOPTION_STATE_COUNT
};

enum AdoptionEvent : uint8_t {
    ADOPTION_EV_ALTER = 0,
    ADOPTION_EV_RESTORE,  // the last promise is taken back
    ADOPTION_EV_PASS,
    ADOPTION_EV_FAIL,  // it can be asked again
    ADOPTION_EV_COUNCIL_ENDS,
    // What the Council may not do. No row accepts these.
    ADOPTION_EV_EXTEND_COUNCIL,   // §18.2(d)
    ADOPTION_EV_EMERGENCY_POWER,  // §12.6
    ADOPTION_EVENT_COUNT
};

struct AdoptionTransition {
    AdoptionState from;
    AdoptionEvent event;
    AdoptionState to;
};

inline constexpr AdoptionTransition ADOPTION_TABLE[] = {
    {ADOPTION_OPEN,    ADOPTION_EV_ALTER,        ADOPTION_ALTERED},
    {ADOPTION_ALTERED, ADOPTION_EV_ALTER,        ADOPTION_ALTERED},
    {ADOPTION_ALTERED, ADOPTION_EV_RESTORE,      ADOPTION_OPEN},
    {ADOPTION_OPEN,    ADOPTION_EV_PASS,         ADOPTION_COUNCIL},
    {ADOPTION_OPEN,    ADOPTION_EV_FAIL,         ADOPTION_OPEN},
    {ADOPTION_COUNCIL, ADOPTION_EV_COUNCIL_ENDS, ADOPTION_ESTABLISHED},
};

// What somebody may want changed before they say yes. Combine with |.
enum AdoptionChange : uint8_t {
    ADOPTION_CHANGE_NONE = 0,
    ADOPTION_CHANGE_WEIGHTED_VOTES = 1 << 0,   // votes by what you own
    ADOPTION_CHANGE_EMERGENCY_RULE = 1 << 1,   // §12.6
};

class CodeAdoption {
public:
    static constexpr int COUNCIL_DAYS = 30;  // §18.2(a)

    // Everybody has one vote. The Code doesn't say how many of them it takes
    // to adopt it. Two thirds of the votes cast is what it asks for a new
    // Sector and for its lightest amendments, so the game asks for that.
    static constexpr int votes_needed(int cast) { return cast > 0 ? (cast * 2 + 2) / 3 : 1; }

    // Each returns false, changing nothing, when there is no row for it.
    bool alter(AdoptionChange change);
    bool take_back(AdoptionChange change);
    // True if it passed. An altered text can't be adopted, however many say yes.
    bool vote(int yes, int no);
    // For what nobody may do: always refused, and counted.
    bool request(AdoptionEvent event);

    // Only the Council's days are counted, and its last one ends it.
    void pass_days(int days);

    AdoptionState state() const { return state_; }
    uint8_t changes() const { return changes_; }
    int council_days_left() const { return state_ == ADOPTION_COUNCIL ? days_left_ : 0; }
    int refused_requests() const { return refused_; }

private:
    bool step(AdoptionEvent event);

    AdoptionState state_ = ADOPTION_OPEN;
    uint8_t changes_ = ADOPTION_CHANGE_NONE;
    int days_left_ = COUNCIL_DAYS;
    int refused_ = 0;
};

} // namespace core
