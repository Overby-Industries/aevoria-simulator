#include "general_assembly.hpp"

#include <algorithm>

namespace core {

GeneralAssembly::GeneralAssembly(int members, ProposalKind kind, uint8_t faults)
    : ballots_(std::max(members, 0), NOT_CAST), kind_(kind), faults_(faults) {}

bool GeneralAssembly::apply(ProposalEvent event) {
    for (const ProposalTransition &row : PROPOSAL_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            days_here_ = 0;
            if (event == PROPOSAL_EV_CLEAR) debate_days_ = 0;
            return true;
        }
    }
    return false;
}

void GeneralAssembly::pass_days(int days) {
    for (int i = 0; i < days; ++i) {
        ++day_;
        ++days_here_;
        if (state_ == PROPOSAL_DEBATE) ++debate_days_;
        if (state_ == PROPOSAL_RESTING && days_here_ >= COURT_DAYS) {
            apply(faults_ == PROPOSAL_FAULT_NONE ? PROPOSAL_EV_CLEAR : PROPOSAL_EV_FLAG);
        } else if (state_ == PROPOSAL_ENACTED && days_here_ >= EFFECT_DAYS) {
            apply(PROPOSAL_EV_TAKE_EFFECT);
        }
    }
}

bool GeneralAssembly::amend(uint8_t faults) {
    if (!apply(PROPOSAL_EV_AMEND)) return false;
    faults_ = faults;
    return true;
}

bool GeneralAssembly::open_vote() {
    if (debate_days_ < DEBATE_DAYS || !apply(PROPOSAL_EV_OPEN_VOTE)) return false;
    std::fill(ballots_.begin(), ballots_.end(), NOT_CAST);
    return true;
}

bool GeneralAssembly::cast(int member, bool yes) {
    if (state_ != PROPOSAL_VOTING || member < 0 || member >= int(ballots_.size())) return false;
    if (ballots_[member] != NOT_CAST) return false;
    ballots_[member] = yes ? YES : NO;
    return true;
}

bool GeneralAssembly::close_vote() {
    if (state_ != PROPOSAL_VOTING || days_here_ < VOTING_DAYS) return false;
    const AssemblyTally count = tally();
    if (!count.quorum) return apply(PROPOSAL_EV_NO_QUORUM);
    return apply(count.passed ? PROPOSAL_EV_PASS : PROPOSAL_EV_FAIL);
}

bool GeneralAssembly::request(ProposalEvent event) {
    // The steps that do exist have their own functions, with their own checks.
    if (event >= PROPOSAL_EV_SKIP_DEBATE && apply(event)) return true;
    ++refused_requests_;
    return false;
}

int GeneralAssembly::days_left() const {
    switch (state_) {
        case PROPOSAL_RESTING: return COURT_DAYS - days_here_;
        case PROPOSAL_DEBATE: return std::max(DEBATE_DAYS - debate_days_, 0);
        case PROPOSAL_VOTING: return std::max(VOTING_DAYS - days_here_, 0);
        case PROPOSAL_ENACTED: return EFFECT_DAYS - days_here_;
        default: return 0;
    }
}

int GeneralAssembly::quorum_needed() const {
    // Rounded up: a tenth of 501 members is 51 of them.
    return std::max((int(ballots_.size()) * QUORUM_PERCENT + 99) / 100, QUORUM_FLOOR);
}

AssemblyTally GeneralAssembly::tally() const {
    AssemblyTally tally;
    tally.yes = int(std::count(ballots_.begin(), ballots_.end(), YES));
    tally.no = int(std::count(ballots_.begin(), ballots_.end(), NO));
    const int cast = tally.yes + tally.no;
    tally.quorum = cast >= quorum_needed();
    tally.passed = tally.quorum &&
                   (kind_ == PROPOSAL_NEW_SECTOR ? tally.yes * 3 >= cast * 2 : tally.yes * 2 > cast);
    return tally;
}

const char *to_string(ProposalState s) {
    switch (s) {
        case PROPOSAL_RESTING: return "With the Constitutional Court";
        case PROPOSAL_RETURNED: return "Returned by the Court";
        case PROPOSAL_DEBATE: return "In debate";
        case PROPOSAL_VOTING: return "Voting";
        case PROPOSAL_REJECTED: return "Rejected";
        case PROPOSAL_ENACTED: return "Enacted";
        case PROPOSAL_IN_FORCE: return "In force";
        default: return "Unknown";
    }
}

} // namespace core
