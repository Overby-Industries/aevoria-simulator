#include "sortition.hpp"

#include <algorithm>

namespace core {

namespace {

// splitmix64 (Sebastiano Vigna, public domain).
uint64_t mix(uint64_t x) {
    x += 0x9e3779b97f4a7c15ull;
    x = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9ull;
    x = (x ^ (x >> 27)) * 0x94d049bb133111ebull;
    return x ^ (x >> 31);
}

// Below `limit`, every value as likely as the next. Plain `% limit` would
// favor the front of the list a little.
int below(uint64_t &state, int limit) {
    const uint64_t range = uint64_t(limit);
    const uint64_t uneven = (UINT64_MAX % range + 1) % range;
    uint64_t value;
    do {
        state = mix(state);
        value = state;
    } while (value > UINT64_MAX - uneven);
    return int(value % range);
}

} // namespace

std::vector<int> Sortition::pick(int listed, int count, const std::vector<int> &numbers) {
    std::vector<int> picked;
    if (count <= 0 || listed < count) return picked;
    uint64_t state = numbers.size();
    for (int number : numbers) state = mix(state ^ uint64_t(number));
    picked.reserve(size_t(count));
    while (int(picked.size()) < count) {
        const int place = below(state, listed);
        if (std::find(picked.begin(), picked.end(), place) == picked.end()) picked.push_back(place);
    }
    return picked;
}

int Sortition::steer(int listed, std::vector<int> others, const std::vector<int> &wanted) {
    std::vector<bool> is_wanted(size_t(std::max(listed, 0)), false);
    for (int place : wanted) {
        if (place >= 0 && place < listed) is_wanted[size_t(place)] = true;
    }
    others.push_back(0);
    int best = 0;
    int most = -1;
    for (int number = 0; number < NUMBERS; ++number) {
        others.back() = number;
        int seats = 0;
        for (int place : pick(listed, COUNCIL_CITIZENS, others)) seats += is_wanted[size_t(place)] ? 1 : 0;
        if (seats > most) {
            most = seats;
            best = number;
        }
    }
    return best;
}

uint64_t Sortition::seal_of(int number, uint64_t salt) { return mix(mix(salt) ^ uint64_t(number)); }

bool Sortition::allowed(DrawEvent event) const {
    for (const DrawTransition &row : DRAW_TABLE) {
        if (row.from == state_ && row.event == event) return true;
    }
    return false;
}

bool Sortition::step(DrawEvent event) {
    for (const DrawTransition &row : DRAW_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            return true;
        }
    }
    return false;
}

bool Sortition::correct_list(int listed) {
    if (listed < 0 || !step(DRAW_EV_CORRECT_LIST)) return false;
    listed_ = listed;
    return true;
}

bool Sortition::publish_list() {
    return listed_ >= COUNCIL_CITIZENS + RESERVES && step(DRAW_EV_PUBLISH_LIST);
}

bool Sortition::bring_sealed(uint64_t seal) {
    if (!step(DRAW_EV_NUMBER)) return false;
    brought_.push_back({seal, -1, false});
    return true;
}

bool Sortition::bring_aloud(int number) {
    if (number < 0 || number >= NUMBERS || !step(DRAW_EV_NUMBER)) return false;
    brought_.push_back({0, number, true});
    return true;
}

bool Sortition::is_open(int witness) const {
    return witness >= 0 && witness < witnesses() && brought_[size_t(witness)].number >= 0;
}

bool Sortition::open(int witness, int number, uint64_t salt) {
    if (witness < 0 || witness >= witnesses() || is_open(witness)) return false;
    if (number < 0 || number >= NUMBERS || seal_of(number, salt) != brought_[size_t(witness)].seal) return false;
    if (!step(DRAW_EV_OPEN)) return false;
    brought_[size_t(witness)].number = number;
    return true;
}

std::vector<int> Sortition::numbers() const {
    std::vector<int> open;
    for (const Brought &one : brought_) {
        if (one.number >= 0) open.push_back(one.number);
    }
    return open;
}

bool Sortition::draw() {
    const std::vector<int> open = numbers();
    if (open.empty() || !allowed(DRAW_EV_DRAW)) return false;
    // Whoever speaks first has nothing to go by, so one number said out loud
    // is only a fault if it isn't the only one.
    for (const Brought &one : brought_) {
        if (one.number < 0) faults_ |= DRAW_FAULT_LEFT_SHUT;
        else if (one.aloud && witnesses() > 1) faults_ |= DRAW_FAULT_SAID_ALOUD;
    }
    members_ = pick(listed_, COUNCIL_CITIZENS + RESERVES, open);
    reserves_.assign(members_.begin() + COUNCIL_CITIZENS, members_.end());
    members_.resize(COUNCIL_CITIZENS);
    return step(DRAW_EV_DRAW);
}

bool Sortition::step_aside(int member) {
    const auto seat = std::find(members_.begin(), members_.end(), member);
    if (seat == members_.end() || reserves_.empty() || !step(DRAW_EV_STEP_ASIDE)) return false;
    *seat = reserves_.front();
    reserves_.erase(reserves_.begin());
    return true;
}

bool Sortition::seat() { return step(DRAW_EV_SEAT); }

bool Sortition::request(DrawEvent event) {
    // The list and the numbers have their own calls. Here they're what
    // somebody asks for when it's too late for them.
    const bool late = (event == DRAW_EV_CORRECT_LIST || event == DRAW_EV_NUMBER) && !allowed(event);
    if (!late && event != DRAW_EV_LEAVE_OUT && event != DRAW_EV_REDRAW && event != DRAW_EV_CHOOSE) return false;
    ++refused_;
    return false;
}

} // namespace core
