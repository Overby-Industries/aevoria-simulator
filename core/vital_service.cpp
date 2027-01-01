#include "vital_service.hpp"

namespace core {

bool VitalService::step(ServiceEvent event) {
    for (const ServiceTransition &row : SERVICE_TABLE) {
        if (row.from == state_ && row.event == event) {
            state_ = row.to;
            if (state_ == SERVICE_FAILED) {
                ++failures_;
            }
            return true;
        }
    }
    return false;
}

bool VitalService::restore(int state, int failures) {
    if (state < 0 || state >= SERVICE_STATE_COUNT || failures < 0) {
        return false;
    }
    // Every other state is only reachable through a failure.
    if (state != SERVICE_RUNNING && failures == 0) {
        return false;
    }
    state_ = static_cast<ServiceState>(state);
    failures_ = failures;
    return true;
}

const char *to_string(ServiceState s) {
    switch (s) {
        case SERVICE_RUNNING: return "Running";
        case SERVICE_FAILED: return "Failed";
        case SERVICE_RESTORED: return "Restored";
        case SERVICE_REINFORCED: return "Reinforced";
        case SERVICE_STATE_COUNT: break;
    }
    return "Unknown";
}

} // namespace core
