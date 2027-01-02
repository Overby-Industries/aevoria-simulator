#pragma once

// Sortition -- a crisis council's citizens, drawn by lot
// (docs/CRISIS-PROTOCOLS-SPEC.md §4.1), so that anybody can check the draw.
//
// Several witnesses who don't trust each other each bring a number, and the
// numbers together decide who is drawn. No witness controls the result, as
// long as nobody can choose their own number after seeing the others. There
// are two ways to cheat at that, and draw_faults() finds both afterwards:
// numbers said out loud, where the last one to speak picks the council, and a
// sealed number that stays shut, where its owner picks between two councils.
//
// Changing the list late, sending a number late, drawing again and choosing a
// member are all events here, and DRAW_TABLE has no row for them.
//
// Same shape as CrisisProtocol: a constexpr table, no clock, no engine types
// and no randomness of its own. The numbers come from outside, and the same
// numbers always draw the same people.

#include <cstdint>
#include <vector>

namespace core {

enum DrawState : uint8_t {
    DRAW_LISTING = 0,  // the list of citizens can still be corrected
    DRAW_COLLECTING,   // the list is public and final, numbers come in
    DRAW_OPENING,      // no more numbers; the envelopes are opened
    DRAW_DRAWN,
    DRAW_SEATED,
    DRAW_STATE_COUNT
};

enum DrawEvent : uint8_t {
    DRAW_EV_CORRECT_LIST = 0,
    DRAW_EV_PUBLISH_LIST,
    DRAW_EV_NUMBER,  // sealed or said out loud
    DRAW_EV_OPEN,
    DRAW_EV_DRAW,
    DRAW_EV_STEP_ASIDE,  // the next one drawn takes the seat
    DRAW_EV_SEAT,
    // What nobody may do. No row accepts these.
    DRAW_EV_LEAVE_OUT,  // a citizen, for who they are or what they think
    DRAW_EV_REDRAW,
    DRAW_EV_CHOOSE,
    DRAW_EVENT_COUNT
};

struct DrawTransition {
    DrawState from;
    DrawEvent event;
    DrawState to;
};

inline constexpr DrawTransition DRAW_TABLE[] = {
    {DRAW_LISTING,    DRAW_EV_CORRECT_LIST, DRAW_LISTING},
    {DRAW_LISTING,    DRAW_EV_PUBLISH_LIST, DRAW_COLLECTING},
    {DRAW_COLLECTING, DRAW_EV_NUMBER,       DRAW_COLLECTING},
    {DRAW_COLLECTING, DRAW_EV_OPEN,         DRAW_OPENING},
    {DRAW_OPENING,    DRAW_EV_OPEN,         DRAW_OPENING},
    {DRAW_COLLECTING, DRAW_EV_DRAW,         DRAW_DRAWN},  // all said out loud
    {DRAW_OPENING,    DRAW_EV_DRAW,         DRAW_DRAWN},
    {DRAW_DRAWN,      DRAW_EV_STEP_ASIDE,   DRAW_DRAWN},
    {DRAW_DRAWN,      DRAW_EV_SEAT,         DRAW_SEATED},
};

// What the review finds wrong with a draw. Combine with |.
enum DrawFault : uint8_t {
    DRAW_FAULT_NONE = 0,
    DRAW_FAULT_SAID_ALOUD = 1 << 0,
    DRAW_FAULT_LEFT_SHUT = 1 << 1,
};

// The spec names the three groups and gives no numbers. With these, the
// citizens drawn by lot are the majority, and every member has one vote.
inline constexpr int COUNCIL_CITIZENS = 5;
inline constexpr int COUNCIL_EXPERTS = 2;
inline constexpr int COUNCIL_AUDITORS = 2;

class Sortition {
public:
    static constexpr int RESERVES = 3;
    static constexpr int NUMBERS = 10000;  // a witness brings 0 to 9999

    // Who is drawn, in order, as places on the list from 0. Anybody with the
    // list and the numbers can run this again. The order of the numbers is
    // the order of the witnesses. Empty if the list is shorter than count.
    static std::vector<int> pick(int listed, int count, const std::vector<int> &numbers);

    // What the last one to say a number out loud can do: try them all, and
    // return the one that seats the most people from `wanted` (places on the
    // list). For levels, and for showing why envelopes are sealed.
    static int steer(int listed, std::vector<int> others, const std::vector<int> &wanted);

    // What's written on the envelope. There are only 10,000 numbers, so
    // without the salt anybody could try them all and read a sealed one.
    // It's a plain bit mixer. A real office would use SHA-256.
    static uint64_t seal_of(int number, uint64_t salt);

    // Each returns false, changing nothing, when it isn't allowed.
    bool correct_list(int listed);
    bool publish_list();
    bool bring_sealed(uint64_t seal);
    bool bring_aloud(int number);
    // The number and the salt have to match that witness's envelope.
    bool open(int witness, int number, uint64_t salt);
    bool draw();
    bool step_aside(int member);
    bool seat();
    // For what nobody may do: always refused, and counted.
    bool request(DrawEvent event);

    DrawState state() const { return state_; }
    int listed() const { return listed_; }
    int witnesses() const { return int(brought_.size()); }
    bool is_open(int witness) const;
    // The five who sit. Empty before the draw.
    const std::vector<int> &members() const { return members_; }
    // The numbers that counted, in the witnesses' order.
    std::vector<int> numbers() const;
    uint8_t faults() const { return faults_; }
    int refused_requests() const { return refused_; }

private:
    struct Brought {
        uint64_t seal;
        int number;  // -1 while it's shut
        bool aloud;
    };

    bool allowed(DrawEvent event) const;
    bool step(DrawEvent event);

    DrawState state_ = DRAW_LISTING;
    int listed_ = 0;
    std::vector<Brought> brought_;
    std::vector<int> members_;
    std::vector<int> reserves_;
    uint8_t faults_ = DRAW_FAULT_NONE;
    int refused_ = 0;
};

} // namespace core
