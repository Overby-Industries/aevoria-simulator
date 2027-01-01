#ifndef DIRECT_DEMOCRACY_OS_H
#define DIRECT_DEMOCRACY_OS_H

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/templates/vector.hpp>

#include <vector>
#include <string>

using namespace godot;

class DirectDemocracyOS : public Node {
    GDCLASS(DirectDemocracyOS, Node)

private:
    struct Proposal {
        String title;
        String description;
        String authorUID;
        int upvotes;
        int downvotes;
        bool isPassed;
        PackedStringArray voters; // who has voted, so nobody votes twice
    };

    Vector<Proposal> activeProposals;
    Vector<Proposal> archivedProposals;

protected:
    static void _bind_methods();

public:
    DirectDemocracyOS();
    ~DirectDemocracyOS();

    void submit_proposal(const String& title, const String& description, const String& authorUID);
    // One equal vote each. False if this voter has already voted on it, gives
    // no ID, or there's no such proposal.
    bool vote_on_proposal(const String& proposalTitle, const String& voterUID, bool isUpvote);
    void check_and_pass_proposals();
    Array get_active_proposals();
    Array get_archived_proposals();
};

#endif // DIRECT_DEMOCRACY_OS_H
