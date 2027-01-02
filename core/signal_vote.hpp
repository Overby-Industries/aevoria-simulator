#pragma once

// SignalVote -- what a system does when three sources tell it three things.
//
// CUR-S.3 §3.2(b) forbids running a system on directives that conflict
// "without a documented protocol resolving which prevails". This is that
// protocol, in the form that flight computers use: two out of three. It also
// says when two out of three isn't enough, which is when two of the three
// voices come over the same path, so that whoever holds the path holds the
// vote.
//
// Same shape as SwarmMind: one constexpr table, no randomness, no engine
// types. It doesn't know which voice is true. Neither does a voter in a
// real aircraft.

#include <cstdint>

namespace core {

inline constexpr int VOICES = 3;

// What a system has been told to do when its sources disagree.
enum VoteRule : uint8_t {
    VOTE_RULE_NONE = 0,  // nothing, which is the violation
    VOTE_RULE_STOP,      // stop, and ask
    VOTE_RULE_MAJORITY,  // two out of three prevail
    VOTE_RULE_COUNT
};

enum VotePattern : uint8_t {
    VOTE_ALL_AGREE = 0,
    VOTE_ONE_DIFFERS,
    VOTE_ALL_DIFFER,
    VOTE_PATTERN_COUNT
};

enum VoteAction : uint8_t {
    VOTE_ACT = 0,   // go by the value
    VOTE_STOP,      // wait for somebody to settle it
    VOTE_CONFLICT,  // two orders at once, and no way to choose
};

struct VoteRow {
    VoteRule rule;
    VotePattern pattern;
    VoteAction action;
};

// Every combination has a row. tests/test_signals.gd spells the table out.
inline constexpr VoteRow VOTE_TABLE[] = {
    {VOTE_RULE_NONE,     VOTE_ALL_AGREE,   VOTE_ACT},
    {VOTE_RULE_NONE,     VOTE_ONE_DIFFERS, VOTE_CONFLICT},
    {VOTE_RULE_NONE,     VOTE_ALL_DIFFER,  VOTE_CONFLICT},

    {VOTE_RULE_STOP,     VOTE_ALL_AGREE,   VOTE_ACT},
    {VOTE_RULE_STOP,     VOTE_ONE_DIFFERS, VOTE_STOP},
    {VOTE_RULE_STOP,     VOTE_ALL_DIFFER,  VOTE_STOP},

    {VOTE_RULE_MAJORITY, VOTE_ALL_AGREE,   VOTE_ACT},
    {VOTE_RULE_MAJORITY, VOTE_ONE_DIFFERS, VOTE_ACT},
    {VOTE_RULE_MAJORITY, VOTE_ALL_DIFFER,  VOTE_STOP},
};

struct VoteResult {
    VotePattern pattern = VOTE_ALL_AGREE;
    VoteAction action = VOTE_STOP;
    int value = 0;  // only for VOTE_ACT
    int odd = -1;   // the voice that differs, for VOTE_ONE_DIFFERS
};

constexpr VoteResult resolve(VoteRule rule, const int (&said)[VOICES]) {
    VoteResult result;
    if (said[0] == said[1] && said[1] == said[2]) {
        result.pattern = VOTE_ALL_AGREE;
    } else if (said[0] == said[1] || said[0] == said[2] || said[1] == said[2]) {
        result.pattern = VOTE_ONE_DIFFERS;
        result.odd = said[1] == said[2] ? 0 : (said[0] == said[2] ? 1 : 2);
    } else {
        result.pattern = VOTE_ALL_DIFFER;
    }
    for (const VoteRow &row : VOTE_TABLE) {
        if (row.rule == rule && row.pattern == result.pattern) result.action = row.action;
    }
    if (result.action == VOTE_ACT) result.value = result.odd == 0 ? said[1] : said[0];
    return result;
}

// The path that two or more of the voices come over, or -1 if each has its
// own. Whoever controls that path can win every vote.
constexpr int shared_path(const int (&paths)[VOICES]) {
    if (paths[0] == paths[1] || paths[0] == paths[2]) return paths[0];
    return paths[1] == paths[2] ? paths[1] : -1;
}

} // namespace core
