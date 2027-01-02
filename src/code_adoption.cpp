#include "code_adoption.h"

using namespace godot;

void CodeAdoption::_bind_methods() {
    ClassDB::bind_method(D_METHOD("alter", "change"), &CodeAdoption::alter);
    ClassDB::bind_method(D_METHOD("take_back", "change"), &CodeAdoption::take_back);
    ClassDB::bind_method(D_METHOD("vote", "yes", "no"), &CodeAdoption::vote);
    ClassDB::bind_method(D_METHOD("request", "event"), &CodeAdoption::request);
    ClassDB::bind_method(D_METHOD("pass_days", "days"), &CodeAdoption::pass_days);
    ClassDB::bind_method(D_METHOD("get_state"), &CodeAdoption::get_state);
    ClassDB::bind_method(D_METHOD("get_changes"), &CodeAdoption::get_changes);
    ClassDB::bind_method(D_METHOD("get_council_days_left"), &CodeAdoption::get_council_days_left);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &CodeAdoption::get_refused_requests);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("votes_needed", "cast"), &CodeAdoption::votes_needed);

#define BIND_ADOPTION(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // AdoptionState
    BIND_ADOPTION(ADOPTION_OPEN);
    BIND_ADOPTION(ADOPTION_ALTERED);
    BIND_ADOPTION(ADOPTION_COUNCIL);
    BIND_ADOPTION(ADOPTION_ESTABLISHED);
    // AdoptionEvent: only the ones a script can request()
    BIND_ADOPTION(ADOPTION_EV_EXTEND_COUNCIL);
    BIND_ADOPTION(ADOPTION_EV_EMERGENCY_POWER);
    // AdoptionChange
    BIND_ADOPTION(ADOPTION_CHANGE_NONE);
    BIND_ADOPTION(ADOPTION_CHANGE_WEIGHTED_VOTES);
    BIND_ADOPTION(ADOPTION_CHANGE_EMERGENCY_RULE);
#undef BIND_ADOPTION

    ClassDB::bind_integer_constant(get_class_static(), "", "COUNCIL_DAYS", core::CodeAdoption::COUNCIL_DAYS);
}

bool CodeAdoption::alter(int change) {
    if (change != core::ADOPTION_CHANGE_WEIGHTED_VOTES && change != core::ADOPTION_CHANGE_EMERGENCY_RULE) return false;
    return adoption.alter(static_cast<core::AdoptionChange>(change));
}

bool CodeAdoption::take_back(int change) {
    if (change != core::ADOPTION_CHANGE_WEIGHTED_VOTES && change != core::ADOPTION_CHANGE_EMERGENCY_RULE) return false;
    return adoption.take_back(static_cast<core::AdoptionChange>(change));
}

bool CodeAdoption::vote(int yes, int no) { return adoption.vote(yes, no); }

bool CodeAdoption::request(int event) {
    if (event < 0 || event >= core::ADOPTION_EVENT_COUNT) return false;
    return adoption.request(static_cast<core::AdoptionEvent>(event));
}

void CodeAdoption::pass_days(int days) { adoption.pass_days(days); }

int CodeAdoption::get_state() const { return int(adoption.state()); }
int CodeAdoption::get_changes() const { return int(adoption.changes()); }
int CodeAdoption::get_council_days_left() const { return adoption.council_days_left(); }
int CodeAdoption::get_refused_requests() const { return adoption.refused_requests(); }

int CodeAdoption::votes_needed(int cast) { return core::CodeAdoption::votes_needed(cast); }
