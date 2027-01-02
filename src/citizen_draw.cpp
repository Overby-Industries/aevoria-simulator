#include "citizen_draw.h"

#include <vector>

using namespace godot;

namespace {

PackedInt32Array to_packed(const std::vector<int> &from) {
    PackedInt32Array to;
    for (int value : from) to.append(value);
    return to;
}

std::vector<int> to_vector(const PackedInt32Array &from) {
    std::vector<int> to;
    for (int i = 0; i < from.size(); ++i) to.push_back(from[i]);
    return to;
}

} // namespace

void CitizenDraw::_bind_methods() {
    ClassDB::bind_static_method(get_class_static(), D_METHOD("pick", "listed", "count", "numbers"), &CitizenDraw::pick);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("steer", "listed", "others", "wanted"), &CitizenDraw::steer);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("seal_of", "number", "salt"), &CitizenDraw::seal_of);
    ClassDB::bind_method(D_METHOD("correct_list", "listed"), &CitizenDraw::correct_list);
    ClassDB::bind_method(D_METHOD("publish_list"), &CitizenDraw::publish_list);
    ClassDB::bind_method(D_METHOD("bring_sealed", "seal"), &CitizenDraw::bring_sealed);
    ClassDB::bind_method(D_METHOD("bring_aloud", "number"), &CitizenDraw::bring_aloud);
    ClassDB::bind_method(D_METHOD("open", "witness", "number", "salt"), &CitizenDraw::open);
    ClassDB::bind_method(D_METHOD("draw"), &CitizenDraw::draw);
    ClassDB::bind_method(D_METHOD("step_aside", "member"), &CitizenDraw::step_aside);
    ClassDB::bind_method(D_METHOD("seat"), &CitizenDraw::seat);
    ClassDB::bind_method(D_METHOD("request", "event"), &CitizenDraw::request);
    ClassDB::bind_method(D_METHOD("get_state"), &CitizenDraw::get_state);
    ClassDB::bind_method(D_METHOD("get_listed"), &CitizenDraw::get_listed);
    ClassDB::bind_method(D_METHOD("get_witnesses"), &CitizenDraw::get_witnesses);
    ClassDB::bind_method(D_METHOD("is_open", "witness"), &CitizenDraw::is_open);
    ClassDB::bind_method(D_METHOD("get_members"), &CitizenDraw::get_members);
    ClassDB::bind_method(D_METHOD("get_numbers"), &CitizenDraw::get_numbers);
    ClassDB::bind_method(D_METHOD("get_faults"), &CitizenDraw::get_faults);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &CitizenDraw::get_refused_requests);

#define BIND_DRAW(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // DrawState
    BIND_DRAW(DRAW_LISTING);
    BIND_DRAW(DRAW_COLLECTING);
    BIND_DRAW(DRAW_OPENING);
    BIND_DRAW(DRAW_DRAWN);
    BIND_DRAW(DRAW_SEATED);
    // DrawEvent: only the ones a script can request()
    BIND_DRAW(DRAW_EV_CORRECT_LIST);
    BIND_DRAW(DRAW_EV_NUMBER);
    BIND_DRAW(DRAW_EV_LEAVE_OUT);
    BIND_DRAW(DRAW_EV_REDRAW);
    BIND_DRAW(DRAW_EV_CHOOSE);
    // DrawFault
    BIND_DRAW(DRAW_FAULT_NONE);
    BIND_DRAW(DRAW_FAULT_SAID_ALOUD);
    BIND_DRAW(DRAW_FAULT_LEFT_SHUT);
    // Seats
    BIND_DRAW(COUNCIL_CITIZENS);
    BIND_DRAW(COUNCIL_EXPERTS);
    BIND_DRAW(COUNCIL_AUDITORS);
#undef BIND_DRAW

    ClassDB::bind_integer_constant(get_class_static(), "", "RESERVES", core::Sortition::RESERVES);
    ClassDB::bind_integer_constant(get_class_static(), "", "NUMBERS", core::Sortition::NUMBERS);
}

PackedInt32Array CitizenDraw::pick(int listed, int count, const PackedInt32Array &numbers) {
    return to_packed(core::Sortition::pick(listed, count, to_vector(numbers)));
}

int CitizenDraw::steer(int listed, const PackedInt32Array &others, const PackedInt32Array &wanted) {
    return core::Sortition::steer(listed, to_vector(others), to_vector(wanted));
}

int64_t CitizenDraw::seal_of(int number, int64_t salt) {
    return int64_t(core::Sortition::seal_of(number, uint64_t(salt)));
}

bool CitizenDraw::correct_list(int listed) { return draw_.correct_list(listed); }
bool CitizenDraw::publish_list() { return draw_.publish_list(); }
bool CitizenDraw::bring_sealed(int64_t seal) { return draw_.bring_sealed(uint64_t(seal)); }
bool CitizenDraw::bring_aloud(int number) { return draw_.bring_aloud(number); }
bool CitizenDraw::open(int witness, int number, int64_t salt) { return draw_.open(witness, number, uint64_t(salt)); }
bool CitizenDraw::draw() { return draw_.draw(); }
bool CitizenDraw::step_aside(int member) { return draw_.step_aside(member); }
bool CitizenDraw::seat() { return draw_.seat(); }

bool CitizenDraw::request(int event) {
    if (event < 0 || event >= core::DRAW_EVENT_COUNT) return false;
    return draw_.request(static_cast<core::DrawEvent>(event));
}

int CitizenDraw::get_state() const { return int(draw_.state()); }
int CitizenDraw::get_listed() const { return draw_.listed(); }
int CitizenDraw::get_witnesses() const { return draw_.witnesses(); }
bool CitizenDraw::is_open(int witness) const { return draw_.is_open(witness); }
PackedInt32Array CitizenDraw::get_members() const { return to_packed(draw_.members()); }
PackedInt32Array CitizenDraw::get_numbers() const { return to_packed(draw_.numbers()); }
int CitizenDraw::get_faults() const { return int(draw_.faults()); }
int CitizenDraw::get_refused_requests() const { return draw_.refused_requests(); }
