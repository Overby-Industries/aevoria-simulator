#include "amendment.hpp"

namespace core {

bool Amendment::apply(AmendmentEvent event) {
    for (const AmendmentTransition &row : AMENDMENT_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            days_here_ = 0;
            return true;
        }
    }
    return false;
}

void Amendment::pass_days(int days) {
    for (int i = 0; i < days; ++i) {
        ++day_;
        ++days_here_;
        if (state_ == AMENDMENT_PUBLISHED || state_ == AMENDMENT_CHALLENGED) ++published_days_;

        if (state_ == AMENDMENT_CHALLENGED && days_here_ >= RULING_DAYS) {
            if (type_ == actual_) {
                apply(AMENDMENT_EV_DISMISS);
            } else {
                apply(AMENDMENT_EV_REFILE);
                type_ = actual_;
                published_days_ = 0;
                classes_ = 0;
                sessions_ = 0;
            }
        } else if (state_ == AMENDMENT_PUBLISHED && track().court_review && published_days_ >= REVIEW_DAYS &&
                   faults_ != AMENDMENT_FAULT_NONE) {
            apply(AMENDMENT_EV_ENJOIN);
        } else if (state_ == AMENDMENT_RATIFIED && days_here_ >= EFFECT_DAYS) {
            apply(AMENDMENT_EV_TAKE_EFFECT);
        }
    }
}

bool Amendment::petition() {
    if (petitioned_ || published_days_ > PETITION_DAYS || !apply(AMENDMENT_EV_PETITION)) return false;
    petitioned_ = true;
    return true;
}

bool Amendment::hold_class() {
    if (state_ != AMENDMENT_PUBLISHED) return false;
    ++classes_;
    return true;
}

bool Amendment::hold_session() {
    if (state_ != AMENDMENT_PUBLISHED) return false;
    ++sessions_;
    return true;
}

int Amendment::publication_days_left() const {
    const int left = track().publication_days - published_days_;
    return left > 0 ? left : 0;
}

bool Amendment::ready_for_vote() const {
    return state_ == AMENDMENT_PUBLISHED && publication_days_left() == 0 && classes_ >= track().classes &&
           sessions_ >= track().sessions;
}

bool Amendment::vote(int yes, int no) {
    if (!ready_for_vote() || yes < 0 || no < 0 || yes + no == 0 || yes + no < quorum_needed()) return false;
    if (yes * track().of < (yes + no) * track().yes) return apply(AMENDMENT_EV_FAIL);
    return apply(track().turnout_percent > 0 ? AMENDMENT_EV_REFER : AMENDMENT_EV_PASS);
}

bool Amendment::referendum(int yes, int no) {
    if (state_ != AMENDMENT_REFERENDUM || days_here_ < track().wait_days || yes < 0 || no < 0) return false;
    const bool enough = yes + no > 0 && yes + no >= share_of_citizens(track().turnout_percent);
    return apply(enough && yes * 4 >= (yes + no) * 3 ? AMENDMENT_EV_PASS : AMENDMENT_EV_FAIL);
}

bool Amendment::request(AmendmentEvent event) {
    // The steps that do exist have their own functions, with their own checks.
    if (event >= AMENDMENT_EV_SHORTEN && apply(event)) return true;
    ++refused_requests_;
    return false;
}

const char *to_string(AmendmentState s) {
    switch (s) {
        case AMENDMENT_PUBLISHED: return "Published";
        case AMENDMENT_CHALLENGED: return "In Court";
        case AMENDMENT_REFERENDUM: return "Referendum";
        case AMENDMENT_RATIFIED: return "Ratified";
        case AMENDMENT_IN_FORCE: return "In force";
        case AMENDMENT_REJECTED: return "Rejected";
        case AMENDMENT_VOID: return "Void";
        default: return "Unknown";
    }
}

} // namespace core
