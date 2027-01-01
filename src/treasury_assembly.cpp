#include "treasury_assembly.h"

#include <utility>
#include <vector>

using namespace godot;

void TreasuryAssembly::_bind_methods() {
    ClassDB::bind_method(D_METHOD("start_year", "integrity", "buyer_funds"), &TreasuryAssembly::start_year);
    ClassDB::bind_method(D_METHOD("open_meeting", "threshold", "buyer_wants_yes", "own_view"), &TreasuryAssembly::open_meeting);
    ClassDB::bind_method(D_METHOD("investigate", "seat"), &TreasuryAssembly::investigate);
    ClassDB::bind_method(D_METHOD("hold_vote"), &TreasuryAssembly::hold_vote);
    ClassDB::bind_method(D_METHOD("get_position", "seat"), &TreasuryAssembly::get_position);
    ClassDB::bind_method(D_METHOD("has_undisclosed_contact", "seat"), &TreasuryAssembly::has_undisclosed_contact);
    ClassDB::bind_method(D_METHOD("is_suspended", "seat"), &TreasuryAssembly::is_suspended);
    ClassDB::bind_method(D_METHOD("get_tally", "decision"), &TreasuryAssembly::get_tally);
    ClassDB::bind_method(D_METHOD("is_captured", "decision"), &TreasuryAssembly::is_captured);
    ClassDB::bind_method(D_METHOD("get_decision_count"), &TreasuryAssembly::get_decision_count);
    ClassDB::bind_method(D_METHOD("is_vote_pending"), &TreasuryAssembly::is_vote_pending);
    ClassDB::bind_method(D_METHOD("get_reviews_left"), &TreasuryAssembly::get_reviews_left);
    ClassDB::bind_method(D_METHOD("get_commons_recovered"), &TreasuryAssembly::get_commons_recovered);
    ClassDB::bind_method(D_METHOD("get_findings"), &TreasuryAssembly::get_findings);

    // Ballot, Threshold and ReviewResult (core/treasury_assembly.hpp)
    ClassDB::bind_integer_constant(get_class_static(), "", "BALLOT_NONE", core::BALLOT_NONE);
    ClassDB::bind_integer_constant(get_class_static(), "", "BALLOT_YES", core::BALLOT_YES);
    ClassDB::bind_integer_constant(get_class_static(), "", "BALLOT_NO", core::BALLOT_NO);
    ClassDB::bind_integer_constant(get_class_static(), "", "THRESHOLD_MAJORITY", core::THRESHOLD_MAJORITY);
    ClassDB::bind_integer_constant(get_class_static(), "", "THRESHOLD_TWO_THIRDS", core::THRESHOLD_TWO_THIRDS);
    ClassDB::bind_integer_constant(get_class_static(), "", "REVIEW_REFUSED", core::REVIEW_REFUSED);
    ClassDB::bind_integer_constant(get_class_static(), "", "REVIEW_NO_CONCERN", core::REVIEW_NO_CONCERN);
    ClassDB::bind_integer_constant(get_class_static(), "", "REVIEW_BENEFIT_FOUND", core::REVIEW_BENEFIT_FOUND);
}

bool TreasuryAssembly::has_seat(int seat) const {
    return seat >= 0 && seat < int(assembly.seats().size());
}

bool TreasuryAssembly::has_decision(int decision) const {
    return decision >= 0 && decision < int(assembly.decisions().size());
}

void TreasuryAssembly::start_year(const PackedInt32Array &integrity, int buyer_funds) {
    std::vector<int> scores;
    for (int i = 0; i < integrity.size(); ++i) scores.push_back(integrity[i]);
    assembly = core::TreasuryAssembly(std::move(scores), buyer_funds);
}

bool TreasuryAssembly::open_meeting(int threshold, bool buyer_wants_yes, const PackedInt32Array &own_view) {
    core::Motion motion;
    motion.threshold = threshold == core::THRESHOLD_TWO_THIRDS ? core::THRESHOLD_TWO_THIRDS : core::THRESHOLD_MAJORITY;
    motion.buyer_wants_yes = buyer_wants_yes;
    for (int i = 0; i < own_view.size(); ++i) {
        if (own_view[i] < core::BALLOT_NONE || own_view[i] > core::BALLOT_NO) return false;
        motion.own_view.push_back(static_cast<core::Ballot>(own_view[i]));
    }
    return assembly.open_meeting(motion);
}

Dictionary TreasuryAssembly::investigate(int seat) {
    const int before = assembly.commons_recovered();
    Dictionary out;
    out["result"] = int(assembly.investigate(seat));
    out["benefit"] = assembly.commons_recovered() - before;
    return out;
}

bool TreasuryAssembly::hold_vote() { return assembly.hold_vote(); }

int TreasuryAssembly::get_position(int seat) const {
    return has_seat(seat) ? int(assembly.position(seat)) : int(core::BALLOT_NONE);
}

bool TreasuryAssembly::has_undisclosed_contact(int seat) const { return assembly.bought_this_meeting(seat); }

bool TreasuryAssembly::is_suspended(int seat) const {
    return has_seat(seat) && assembly.seats()[seat].state == core::SEAT_SUSPENDED;
}

Dictionary TreasuryAssembly::get_tally(int decision) const {
    const core::Tally tally = has_decision(decision) ? assembly.tally(decision) : core::Tally();
    Dictionary out;
    out["yes"] = tally.yes;
    out["no"] = tally.no;
    out["quorum"] = tally.quorum;
    out["passed"] = tally.passed;
    return out;
}

bool TreasuryAssembly::is_captured(int decision) const {
    return has_decision(decision) && assembly.is_captured(decision);
}

int TreasuryAssembly::get_decision_count() const { return int(assembly.decisions().size()); }
bool TreasuryAssembly::is_vote_pending() const { return assembly.vote_pending(); }
int TreasuryAssembly::get_reviews_left() const { return assembly.reviews_left(); }
int TreasuryAssembly::get_commons_recovered() const { return assembly.commons_recovered(); }
int TreasuryAssembly::get_findings() const { return assembly.findings(); }
