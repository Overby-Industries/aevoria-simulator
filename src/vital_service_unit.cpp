#include "vital_service_unit.h"

using namespace godot;

void VitalServiceUnit::_bind_methods() {
    ClassDB::bind_method(D_METHOD("miss_upkeep"), &VitalServiceUnit::miss_upkeep);
    ClassDB::bind_method(D_METHOD("repair"), &VitalServiceUnit::repair);
    ClassDB::bind_method(D_METHOD("reinforce"), &VitalServiceUnit::reinforce);
    ClassDB::bind_method(D_METHOD("provides_service"), &VitalServiceUnit::provides_service);
    ClassDB::bind_method(D_METHOD("get_state"), &VitalServiceUnit::get_state);
    ClassDB::bind_method(D_METHOD("get_failures"), &VitalServiceUnit::get_failures);
    ClassDB::bind_method(D_METHOD("restore", "state", "failures"), &VitalServiceUnit::restore);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &VitalServiceUnit::state_name);

    // ServiceState (core/vital_service.hpp)
    ClassDB::bind_integer_constant(get_class_static(), "", "SERVICE_RUNNING", core::SERVICE_RUNNING);
    ClassDB::bind_integer_constant(get_class_static(), "", "SERVICE_FAILED", core::SERVICE_FAILED);
    ClassDB::bind_integer_constant(get_class_static(), "", "SERVICE_RESTORED", core::SERVICE_RESTORED);
    ClassDB::bind_integer_constant(get_class_static(), "", "SERVICE_REINFORCED", core::SERVICE_REINFORCED);
}

bool VitalServiceUnit::miss_upkeep() { return service.step(core::SERVICE_EV_MISS_UPKEEP); }
bool VitalServiceUnit::repair() { return service.step(core::SERVICE_EV_REPAIR); }
bool VitalServiceUnit::reinforce() { return service.step(core::SERVICE_EV_REINFORCE); }

bool VitalServiceUnit::provides_service() const { return service.provides_service(); }
int VitalServiceUnit::get_state() const { return int(service.state()); }
int VitalServiceUnit::get_failures() const { return service.failures(); }
bool VitalServiceUnit::restore(int state, int failures) { return service.restore(state, failures); }

String VitalServiceUnit::state_name(int state) {
    return String(core::to_string(static_cast<core::ServiceState>(state)));
}
