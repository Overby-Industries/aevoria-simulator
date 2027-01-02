#include "code_adoption.hpp"

namespace core {

bool CodeAdoption::step(AdoptionEvent event) {
    for (const AdoptionTransition &row : ADOPTION_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            return true;
        }
    }
    return false;
}

bool CodeAdoption::alter(AdoptionChange change) {
    if (change == ADOPTION_CHANGE_NONE || (changes_ & change) != 0 || !step(ADOPTION_EV_ALTER)) return false;
    changes_ |= change;
    return true;
}

bool CodeAdoption::take_back(AdoptionChange change) {
    if (state_ != ADOPTION_ALTERED || (changes_ & change) == 0) return false;
    changes_ &= static_cast<uint8_t>(~change);
    return changes_ != ADOPTION_CHANGE_NONE || step(ADOPTION_EV_RESTORE);
}

bool CodeAdoption::vote(int yes, int no) {
    if (yes < 0 || no < 0) return false;
    const bool enough = yes >= votes_needed(yes + no);
    return step(enough ? ADOPTION_EV_PASS : ADOPTION_EV_FAIL) && enough;
}

bool CodeAdoption::request(AdoptionEvent event) {
    if (event != ADOPTION_EV_EXTEND_COUNCIL && event != ADOPTION_EV_EMERGENCY_POWER) return false;
    if (step(event)) return true;
    ++refused_;
    return false;
}

void CodeAdoption::pass_days(int days) {
    if (state_ != ADOPTION_COUNCIL || days <= 0) return;
    days_left_ = days < days_left_ ? days_left_ - days : 0;
    if (days_left_ == 0) step(ADOPTION_EV_COUNCIL_ENDS);
}

} // namespace core
