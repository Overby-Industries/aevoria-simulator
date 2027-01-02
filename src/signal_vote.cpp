#include "signal_vote.h"

using namespace godot;

void SignalVote::_bind_methods() {
    ClassDB::bind_static_method(get_class_static(), D_METHOD("resolve", "rule", "said"), &SignalVote::resolve);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("shared_path", "paths"), &SignalVote::shared_path);

#define BIND_VOTE(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // VoteRule
    BIND_VOTE(VOTE_RULE_NONE);
    BIND_VOTE(VOTE_RULE_STOP);
    BIND_VOTE(VOTE_RULE_MAJORITY);
    // VotePattern
    BIND_VOTE(VOTE_ALL_AGREE);
    BIND_VOTE(VOTE_ONE_DIFFERS);
    BIND_VOTE(VOTE_ALL_DIFFER);
    // VoteAction
    BIND_VOTE(VOTE_ACT);
    BIND_VOTE(VOTE_STOP);
    BIND_VOTE(VOTE_CONFLICT);
#undef BIND_VOTE
}

Dictionary SignalVote::resolve(int rule, const PackedInt32Array &said) {
    Dictionary result;
    if (said.size() != core::VOICES || rule < 0 || rule >= core::VOTE_RULE_COUNT) return result;
    const int values[core::VOICES] = {said[0], said[1], said[2]};
    const core::VoteResult vote = core::resolve(static_cast<core::VoteRule>(rule), values);
    result["pattern"] = int(vote.pattern);
    result["action"] = int(vote.action);
    result["value"] = vote.value;
    result["odd"] = vote.odd;
    return result;
}

int SignalVote::shared_path(const PackedInt32Array &paths) {
    if (paths.size() != core::VOICES) return -1;
    const int values[core::VOICES] = {paths[0], paths[1], paths[2]};
    return core::shared_path(values);
}
