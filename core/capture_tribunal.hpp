#pragma once

// CaptureTribunal -- one case against somebody in office for working for an
// outside power.
//
// The Code gives the case fixed days: seven to find out whether there's
// anything to it, a public hearing within fourteen, a decision within thirty
// (cur/governance/pddc-governance-mechanics.md §7.2, §7.3). Everyone is heard
// first. Meanwhile an Immediate Fault Intervention Order can take the
// person's powers away within a day
// (cur/pddc-amendment-and-safeguards.md §12.4), and nobody else gets them.
//
// Skipping the hearing, closing its doors, handing the powers to somebody,
// emergency powers and taking a citizen's vote are all events here too, and
// CASE_TABLE has no row for any of them.
//
// Same shape as Amendment: constexpr tables, no randomness, no engine types.
// Days pass only when pass_days() is called.

#include <cstdint>

namespace core {

enum CaseState : uint8_t {
    CASE_NONE = 0,
    CASE_PETITIONED,   // is there anything to it?
    CASE_HEARING_SET,  // there is, and it's public now
    CASE_HEARD,        // both sides have spoken and the record is closed
    CASE_UPHELD,       // out of office
    CASE_DISMISSED,
    CASE_STATE_COUNT
};

enum CaseEvent : uint8_t {
    CASE_EV_PETITION = 0,
    CASE_EV_SET_HEARING,
    CASE_EV_HEAR,
    CASE_EV_UPHOLD,
    CASE_EV_DISMISS,
    // What nobody may do. No row accepts these.
    CASE_EV_SKIP_HEARING,      // Mechanics §7.3(b)
    CASE_EV_CLOSE_DOORS,       // Constitution §14.1(c)
    CASE_EV_HAND_OVER_POWERS,  // Safeguards §12.4(d)
    CASE_EV_EMERGENCY_POWERS,  // Constitution §12.6
    CASE_EV_TAKE_VOTE,         // no remedy in Constitution §14.3
    CASE_EVENT_COUNT
};

struct CaseTransition {
    CaseState from;
    CaseEvent event;
    CaseState to;
};

// Every legal step. A dismissed case doesn't stop a new one.
inline constexpr CaseTransition CASE_TABLE[] = {
    {CASE_NONE,        CASE_EV_PETITION,    CASE_PETITIONED},
    {CASE_DISMISSED,   CASE_EV_PETITION,    CASE_PETITIONED},
    {CASE_PETITIONED,  CASE_EV_SET_HEARING, CASE_HEARING_SET},
    {CASE_PETITIONED,  CASE_EV_DISMISS,     CASE_DISMISSED},
    {CASE_HEARING_SET, CASE_EV_HEAR,        CASE_HEARD},
    {CASE_HEARD,       CASE_EV_UPHOLD,      CASE_UPHELD},
    {CASE_HEARD,       CASE_EV_DISMISS,     CASE_DISMISSED},
};

// What the record shows about the person named. Combine with |.
enum CaseProof : uint8_t {
    CASE_PROOF_NONE = 0,
    CASE_PROOF_ACT = 1 << 0,      // what was done with their powers
    CASE_PROOF_PURPOSE = 1 << 1,  // who it was for
};

// The order that suspends the person's powers.
enum OrderState : uint8_t {
    ORDER_NONE = 0,
    ORDER_ASKED,
    ORDER_IN_FORCE,
    ORDER_CONFIRMED,  // the Court of Conscience has looked at it too
    ORDER_LIFTED,
    ORDER_STATE_COUNT
};

class CaptureTribunal {
public:
    // The Code says "within". These are the last days it allows.
    static constexpr int FINDING_DAYS = 7;    // Mechanics §7.2(c)
    static constexpr int HEARING_DAYS = 14;   // Mechanics §7.3(a)(4)
    static constexpr int DECISION_DAYS = 30;  // Mechanics §7.3(c)
    static constexpr int ORDER_DAYS = 1;      // Safeguards §12.4(a)
    static constexpr int CONFIRM_DAYS = 2;    // Safeguards §12.4(c)

    // The finding, the hearing, the decision and the order come by themselves.
    void pass_days(int days);

    // Each returns false, changing nothing, when it isn't allowed.

    // Any member may file one. Only one case is open at a time.
    bool petition();
    // Adds to the record, until the hearing closes it.
    bool submit(uint8_t proof);
    // Needs an open case and an act on the record: a name isn't enough.
    bool ask_order();
    // For anything else somebody might try. Never true.
    bool request(CaseEvent event);

    CaseState state() const { return state_; }
    OrderState order() const { return order_; }
    bool open() const { return state_ == CASE_PETITIONED || state_ == CASE_HEARING_SET || state_ == CASE_HEARD; }
    // The person's powers are off, and nobody else has them.
    bool suspended() const { return order_ == ORDER_IN_FORCE || order_ == ORDER_CONFIRMED; }
    // The act and its purpose. An act alone could be a mistake.
    bool proven() const { return (proof_ & CASE_PROOF_ACT) && (proof_ & CASE_PROOF_PURPOSE); }
    // Days until the case's next step, or 0 when nothing is coming.
    int days_left() const;
    int refused_requests() const { return refused_requests_; }

private:
    bool apply(CaseEvent event);
    void move_order(OrderState to);

    CaseState state_ = CASE_NONE;
    OrderState order_ = ORDER_NONE;
    uint8_t proof_ = CASE_PROOF_NONE;
    int days_here_ = 0;   // in this state
    int order_days_ = 0;  // in this order state
    int refused_requests_ = 0;
};

const char *to_string(CaseState s);
const char *to_string(OrderState s);

} // namespace core
