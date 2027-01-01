#pragma once

// TreasuryAssembly -- a year of Treasury Assembly votes under bribery.
//
// The seats, quorum and thresholds are the Code's own
// (cur/pddc-treasury-and-funding.md §1.1, §2.3). Each seat casts one vote and
// no vote weighs more than another. What protects the vote is §11.3 and
// cur/pddc-amendment-and-safeguards.md §10.1 and §12: a disclosed conflict
// stands aside, and an undisclosed benefit, once found, suspends the seat,
// voids the votes it sold and sends the money to the Commons Reserve.
//
// Same shape as SwarmMind: one constexpr table, no randomness, no clock, no
// engine types, so the same year played the same way always ends the same.

#include <cstdint>
#include <vector>

namespace core {

enum SeatState : uint8_t {
    SEAT_CLEAR = 0,
    SEAT_BOUGHT,     // took an undisclosed benefit; votes the buyer's way until found
    SEAT_RECUSED,    // disclosed a conflict; may not vote on this matter (§11.3(b))
    SEAT_SUSPENDED,  // benefit found; its vote passes to nobody (§12.4(d))
    SEAT_STATE_COUNT
};

enum SeatEvent : uint8_t {
    SEAT_EV_TAKE_BENEFIT = 0,
    SEAT_EV_DISCLOSE_CONFLICT,
    SEAT_EV_INVESTIGATE,
    SEAT_EV_MATTER_CLOSED,  // the next meeting opens
};

struct SeatTransition {
    SeatState from;
    SeatEvent event;
    SeatState to;
    bool finding;  // the investigation found a benefit
};

// Every legal step. A pair with no row is refused: nobody can buy a seat that
// is already bought, standing aside, or suspended.
inline constexpr SeatTransition SEAT_TABLE[] = {
    // from           event                      to              finding
    {SEAT_CLEAR,     SEAT_EV_TAKE_BENEFIT,      SEAT_BOUGHT,    false},
    {SEAT_CLEAR,     SEAT_EV_DISCLOSE_CONFLICT, SEAT_RECUSED,   false},
    {SEAT_CLEAR,     SEAT_EV_INVESTIGATE,       SEAT_CLEAR,     false},
    {SEAT_CLEAR,     SEAT_EV_MATTER_CLOSED,     SEAT_CLEAR,     false},
    {SEAT_BOUGHT,    SEAT_EV_INVESTIGATE,       SEAT_SUSPENDED, true},
    {SEAT_BOUGHT,    SEAT_EV_MATTER_CLOSED,     SEAT_BOUGHT,    false},
    {SEAT_RECUSED,   SEAT_EV_INVESTIGATE,       SEAT_RECUSED,   false},
    {SEAT_RECUSED,   SEAT_EV_MATTER_CLOSED,     SEAT_CLEAR,     false},
    {SEAT_SUSPENDED, SEAT_EV_MATTER_CLOSED,     SEAT_SUSPENDED, false},
};

enum Ballot : uint8_t {
    BALLOT_NONE = 0,  // stood aside, suspended, or voided after a finding
    BALLOT_YES,
    BALLOT_NO,
};

enum Threshold : uint8_t {
    THRESHOLD_MAJORITY = 0,  // §2.3(b)
    THRESHOLD_TWO_THIRDS,    // §2.3(c), (d)
};

struct Motion {
    Threshold threshold = THRESHOLD_MAJORITY;
    bool buyer_wants_yes = true;
    // How each seat would vote if nobody paid it. BALLOT_NONE means it has
    // disclosed a conflict in this matter.
    std::vector<Ballot> own_view;
};

struct Tally {
    int yes = 0;
    int no = 0;
    bool quorum = false;
    bool passed = false;
};

struct Seat {
    // 0 to 100: what it takes to buy this seat. At REFUSES_AT it can't be.
    int integrity = 100;
    SeatState state = SEAT_CLEAR;
    int benefit_taken = 0;
};

struct Decision {
    Motion motion;
    std::vector<Ballot> ballots;
    std::vector<bool> sold;  // cast the buyer's way, against the seat's own view
    int present = 0;  // for quorum: a seat standing aside is still present
    bool passed_on_the_day = false;
};

enum ReviewResult : uint8_t {
    REVIEW_REFUSED = 0,  // none left this meeting, or the seat is suspended
    REVIEW_NO_CONCERN,
    REVIEW_BENEFIT_FOUND,
};

class TreasuryAssembly {
public:
    // The balance of the mechanic.
    static constexpr int REFUSES_AT = 80;
    static constexpr int REVIEWS_PER_MEETING = 2;
    // Each published finding makes every other seat dearer.
    static constexpr int PRICE_RISE_PER_FINDING = 10;

    TreasuryAssembly(std::vector<int> integrity, int buyer_funds);

    // Opens the next meeting and lets the buyer spend. Refused while another
    // matter is waiting for its vote, or when a view is missing.
    bool open_meeting(const Motion &motion);
    ReviewResult investigate(int seat);
    bool hold_vote();

    // How the seat will vote, or voted. Bought seats show the buyer's view.
    Ballot position(int seat) const;
    bool bought_this_meeting(int seat) const;

    // The count as it stands now, without any vote voided since.
    Tally tally(int decision) const;
    // The count with every sold vote struck out, found or not.
    Tally clean_tally(int decision) const;
    // Sold votes nobody has found are still deciding this one.
    bool is_captured(int decision) const;

    const std::vector<Seat> &seats() const { return seats_; }
    const std::vector<Decision> &decisions() const { return decisions_; }
    bool vote_pending() const { return vote_pending_; }
    int reviews_left() const { return reviews_left_; }
    int buyer_funds() const { return buyer_funds_; }
    int commons_recovered() const { return commons_recovered_; }
    int findings() const { return findings_; }

private:
    bool apply(int seat, SeatEvent event, bool *finding = nullptr);
    int price(int seat) const;
    void buy_seats();
    Tally count(Threshold threshold, const std::vector<Ballot> &ballots, int present) const;
    int present() const;

    std::vector<Seat> seats_;
    std::vector<Decision> decisions_;
    Motion motion_;
    std::vector<int> bought_now_;
    bool vote_pending_ = false;
    int reviews_left_ = 0;
    int buyer_funds_ = 0;
    int commons_recovered_ = 0;
    int findings_ = 0;
};

const char *to_string(SeatState s);

} // namespace core
