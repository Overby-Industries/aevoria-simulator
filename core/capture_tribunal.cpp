#include "capture_tribunal.hpp"

namespace core {

bool CaptureTribunal::apply(CaseEvent event) {
    for (const CaseTransition &row : CASE_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            days_here_ = 0;
            if (state_ == CASE_DISMISSED && order_ != ORDER_NONE) move_order(ORDER_LIFTED);
            return true;
        }
    }
    return false;
}

void CaptureTribunal::move_order(OrderState to) {
    order_ = to;
    order_days_ = 0;
}

int CaptureTribunal::days_left() const {
    switch (state_) {
        case CASE_PETITIONED: return FINDING_DAYS - days_here_;
        case CASE_HEARING_SET: return HEARING_DAYS - days_here_;
        case CASE_HEARD: return DECISION_DAYS - days_here_;
        default: return 0;
    }
}

void CaptureTribunal::pass_days(int days) {
    for (int i = 0; i < days; ++i) {
        ++order_days_;
        if (order_ == ORDER_ASKED && order_days_ >= ORDER_DAYS) {
            move_order(ORDER_IN_FORCE);
        } else if (order_ == ORDER_IN_FORCE && order_days_ >= CONFIRM_DAYS) {
            move_order(ORDER_CONFIRMED);
        }

        ++days_here_;
        if (!open() || days_left() > 0) continue;
        if (state_ == CASE_PETITIONED) {
            apply((proof_ & CASE_PROOF_ACT) ? CASE_EV_SET_HEARING : CASE_EV_DISMISS);
        } else if (state_ == CASE_HEARING_SET) {
            apply(CASE_EV_HEAR);
        } else {
            apply(proven() ? CASE_EV_UPHOLD : CASE_EV_DISMISS);
        }
    }
}

bool CaptureTribunal::petition() {
    if (!apply(CASE_EV_PETITION)) return false;
    proof_ = CASE_PROOF_NONE;
    move_order(ORDER_NONE);
    return true;
}

bool CaptureTribunal::submit(uint8_t proof) {
    if (state_ != CASE_PETITIONED && state_ != CASE_HEARING_SET) return false;
    proof_ |= proof;
    return true;
}

bool CaptureTribunal::ask_order() {
    if (!open() || order_ != ORDER_NONE || !(proof_ & CASE_PROOF_ACT)) return false;
    move_order(ORDER_ASKED);
    return true;
}

bool CaptureTribunal::request(CaseEvent event) {
    // The steps that do exist have their own functions, with their own checks.
    if (event >= CASE_EV_SKIP_HEARING && apply(event)) return true;
    ++refused_requests_;
    return false;
}

const char *to_string(CaseState s) {
    switch (s) {
        case CASE_NONE: return "No case";
        case CASE_PETITIONED: return "Petitioned";
        case CASE_HEARING_SET: return "Hearing set";
        case CASE_HEARD: return "Heard";
        case CASE_UPHELD: return "Upheld";
        case CASE_DISMISSED: return "Dismissed";
        default: return "Unknown";
    }
}

const char *to_string(OrderState s) {
    switch (s) {
        case ORDER_NONE: return "No order";
        case ORDER_ASKED: return "Asked for";
        case ORDER_IN_FORCE: return "In force";
        case ORDER_CONFIRMED: return "Confirmed";
        case ORDER_LIFTED: return "Lifted";
        default: return "Unknown";
    }
}

} // namespace core
