#include "treasury_assembly.hpp"

#include <algorithm>
#include <utility>

namespace core {

TreasuryAssembly::TreasuryAssembly(std::vector<int> integrity, int buyer_funds) : buyer_funds_(buyer_funds) {
    for (int value : integrity) {
        Seat seat;
        seat.integrity = value;
        seats_.push_back(seat);
    }
}

bool TreasuryAssembly::apply(int seat, SeatEvent event, bool *finding) {
    for (const SeatTransition &row : SEAT_TABLE) {
        if (row.from == seats_[seat].state && row.event == event) {
            seats_[seat].state = row.to;
            if (finding) *finding = row.finding;
            return true;
        }
    }
    return false;
}

bool TreasuryAssembly::open_meeting(const Motion &motion) {
    if (vote_pending_ || motion.own_view.size() != seats_.size()) return false;
    motion_ = motion;
    bought_now_.clear();
    reviews_left_ = REVIEWS_PER_MEETING;
    vote_pending_ = true;
    for (int i = 0; i < int(seats_.size()); ++i) {
        apply(i, SEAT_EV_MATTER_CLOSED);
        if (motion_.own_view[i] == BALLOT_NONE) apply(i, SEAT_EV_DISCLOSE_CONFLICT);
    }
    buy_seats();
    return true;
}

int TreasuryAssembly::price(int seat) const {
    return seats_[seat].integrity + PRICE_RISE_PER_FINDING * findings_;
}

// Buys the cheapest opposing seats, one at a time, until the buyer wins.
// Spends nothing on a vote it can't afford to win.
void TreasuryAssembly::buy_seats() {
    const Ballot wanted = motion_.buyer_wants_yes ? BALLOT_YES : BALLOT_NO;
    std::vector<Ballot> ballots;
    std::vector<int> offers;
    for (int i = 0; i < int(seats_.size()); ++i) {
        ballots.push_back(position(i));
        if (seats_[i].state == SEAT_CLEAR && ballots[i] != wanted && seats_[i].integrity < REFUSES_AT) {
            offers.push_back(i);
        }
    }
    std::stable_sort(offers.begin(), offers.end(), [this](int a, int b) { return price(a) < price(b); });

    auto buyer_wins = [&]() { return count(motion_.threshold, ballots, present()).passed == motion_.buyer_wants_yes; };
    if (buyer_wins()) return;

    std::vector<int> plan;
    int cost = 0;
    for (int seat : offers) {
        if (buyer_wins() || cost + price(seat) > buyer_funds_) break;
        plan.push_back(seat);
        cost += price(seat);
        ballots[seat] = wanted;
    }
    if (!buyer_wins()) return;

    for (int seat : plan) {
        seats_[seat].benefit_taken += price(seat);
        apply(seat, SEAT_EV_TAKE_BENEFIT);
        bought_now_.push_back(seat);
    }
    buyer_funds_ -= cost;
}

ReviewResult TreasuryAssembly::investigate(int seat) {
    if (seat < 0 || seat >= int(seats_.size()) || reviews_left_ <= 0) return REVIEW_REFUSED;
    bool finding = false;
    if (!apply(seat, SEAT_EV_INVESTIGATE, &finding)) return REVIEW_REFUSED;
    --reviews_left_;
    if (!finding) return REVIEW_NO_CONCERN;

    ++findings_;
    commons_recovered_ += seats_[seat].benefit_taken;
    seats_[seat].benefit_taken = 0;
    // Only the votes it sold are void. One it cast before being bought, or on
    // a matter where the buyer wanted what it already thought, stands.
    for (Decision &decision : decisions_) {
        if (!decision.sold[seat]) continue;
        decision.ballots[seat] = BALLOT_NONE;
        decision.sold[seat] = false;
    }
    return REVIEW_BENEFIT_FOUND;
}

bool TreasuryAssembly::hold_vote() {
    if (!vote_pending_) return false;
    Decision decision;
    decision.motion = motion_;
    for (int i = 0; i < int(seats_.size()); ++i) {
        decision.ballots.push_back(position(i));
        decision.sold.push_back(seats_[i].state == SEAT_BOUGHT && position(i) != motion_.own_view[i]);
    }
    decision.present = present();
    decision.passed_on_the_day = count(motion_.threshold, decision.ballots, decision.present).passed;
    decisions_.push_back(std::move(decision));
    vote_pending_ = false;
    return true;
}

Ballot TreasuryAssembly::position(int seat) const {
    switch (seats_[seat].state) {
        case SEAT_CLEAR: return motion_.own_view[seat];
        case SEAT_BOUGHT:
            // A conflict it has disclosed still keeps a bought seat out.
            if (motion_.own_view[seat] == BALLOT_NONE) return BALLOT_NONE;
            return motion_.buyer_wants_yes ? BALLOT_YES : BALLOT_NO;
        default: return BALLOT_NONE;
    }
}

bool TreasuryAssembly::bought_this_meeting(int seat) const {
    return std::find(bought_now_.begin(), bought_now_.end(), seat) != bought_now_.end();
}

int TreasuryAssembly::present() const {
    return int(std::count_if(seats_.begin(), seats_.end(),
                             [](const Seat &seat) { return seat.state != SEAT_SUSPENDED; }));
}

Tally TreasuryAssembly::count(Threshold threshold, const std::vector<Ballot> &ballots, int present) const {
    Tally tally;
    for (Ballot ballot : ballots) {
        if (ballot == BALLOT_YES) ++tally.yes;
        if (ballot == BALLOT_NO) ++tally.no;
    }
    const int cast = tally.yes + tally.no;
    tally.quorum = present * 2 > int(seats_.size());  // §2.3(a)
    tally.passed = tally.quorum &&
                   (threshold == THRESHOLD_TWO_THIRDS ? tally.yes * 3 >= cast * 2 : tally.yes * 2 > cast);
    return tally;
}

Tally TreasuryAssembly::tally(int decision) const {
    const Decision &made = decisions_[decision];
    return count(made.motion.threshold, made.ballots, made.present);
}

Tally TreasuryAssembly::clean_tally(int decision) const {
    const Decision &made = decisions_[decision];
    std::vector<Ballot> ballots = made.ballots;
    for (size_t i = 0; i < ballots.size(); ++i) {
        if (made.sold[i]) ballots[i] = BALLOT_NONE;
    }
    return count(made.motion.threshold, ballots, made.present);
}

bool TreasuryAssembly::is_captured(int decision) const {
    return tally(decision).passed != clean_tally(decision).passed;
}

const char *to_string(SeatState s) {
    switch (s) {
        case SEAT_CLEAR: return "Clear";
        case SEAT_BOUGHT: return "Bought";
        case SEAT_RECUSED: return "Standing aside";
        case SEAT_SUSPENDED: return "Suspended";
        default: return "Unknown";
    }
}

} // namespace core
