#include "governance_health.h"

using namespace godot;

void GovernanceHealth::_bind_methods() {
    ClassDB::bind_method(D_METHOD("publish", "scores", "attendance", "largest_share"), &GovernanceHealth::publish);
    ClassDB::bind_method(D_METHOD("get_year"), &GovernanceHealth::get_year);
    ClassDB::bind_method(D_METHOD("get_score", "dimension"), &GovernanceHealth::get_score);
    ClassDB::bind_method(D_METHOD("get_index"), &GovernanceHealth::get_index);
    ClassDB::bind_method(D_METHOD("get_status"), &GovernanceHealth::get_status);
    ClassDB::bind_method(D_METHOD("get_fall"), &GovernanceHealth::get_fall);
    ClassDB::bind_method(D_METHOD("is_court_review"), &GovernanceHealth::is_court_review);
    ClassDB::bind_method(D_METHOD("get_risks"), &GovernanceHealth::get_risks);
    ClassDB::bind_method(D_METHOD("is_review_due"), &GovernanceHealth::is_review_due);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("is_over_limit", "share"), &GovernanceHealth::is_over_limit);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("max_score", "dimension"), &GovernanceHealth::max_score);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("dimension_name", "dimension"), &GovernanceHealth::dimension_name);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("status_name", "status"), &GovernanceHealth::status_name);

#define BIND_HEALTH(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // HealthDimension
    BIND_HEALTH(HEALTH_PARTICIPATION);
    BIND_HEALTH(HEALTH_TRANSPARENCY);
    BIND_HEALTH(HEALTH_EQUITY);
    BIND_HEALTH(HEALTH_CAPTURE_RESISTANCE);
    BIND_HEALTH(HEALTH_INTEGRITY);
    BIND_HEALTH(HEALTH_DIMENSION_COUNT);
    // HealthStatus
    BIND_HEALTH(HEALTH_ASCENDING);
    BIND_HEALTH(HEALTH_CAUTION);
    BIND_HEALTH(HEALTH_WARNING);
    BIND_HEALTH(HEALTH_CRISIS);
    // CaptureRisk
    BIND_HEALTH(RISK_NONE);
    BIND_HEALTH(RISK_LICENSES);
    BIND_HEALTH(RISK_ATTENDANCE);
    BIND_HEALTH(RISK_STEEP_FALL);
#undef BIND_HEALTH
#define BIND_LIMIT(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::GovernanceHealth::name)
    BIND_LIMIT(LICENSE_WATCH);
    BIND_LIMIT(LICENSE_LIMIT);
    BIND_LIMIT(ATTENDANCE_WATCH);
    BIND_LIMIT(STEEP_FALL);
    BIND_LIMIT(REVIEW_YEARS);
    BIND_LIMIT(LOW_YEARS);
    BIND_LIMIT(LOW_INDEX);
    BIND_LIMIT(OFFICE_YEARS);
#undef BIND_LIMIT
}

bool GovernanceHealth::publish(const PackedInt32Array &scores, int attendance, int largest_share) {
    if (scores.size() != core::HEALTH_DIMENSION_COUNT) return false;
    int values[core::HEALTH_DIMENSION_COUNT];
    for (int i = 0; i < core::HEALTH_DIMENSION_COUNT; ++i) values[i] = scores[i];
    health.publish(values, attendance, largest_share);
    return true;
}

static bool valid_dimension(int dimension) {
    return dimension >= 0 && dimension < core::HEALTH_DIMENSION_COUNT;
}

int GovernanceHealth::get_year() const { return health.year(); }
int GovernanceHealth::get_score(int dimension) const {
    return valid_dimension(dimension) ? health.score(static_cast<core::HealthDimension>(dimension)) : 0;
}
int GovernanceHealth::get_index() const { return health.index(); }
int GovernanceHealth::get_status() const { return int(health.status()); }
int GovernanceHealth::get_fall() const { return health.fall(); }
bool GovernanceHealth::is_court_review() const { return health.court_review(); }
int GovernanceHealth::get_risks() const { return int(health.risks()); }
bool GovernanceHealth::is_review_due() const { return health.review_due(); }

bool GovernanceHealth::is_over_limit(int share) { return core::GovernanceHealth::over_limit(share); }
int GovernanceHealth::max_score(int dimension) { return valid_dimension(dimension) ? core::HEALTH_MAX[dimension] : 0; }

String GovernanceHealth::dimension_name(int dimension) {
    return String(core::to_string(static_cast<core::HealthDimension>(dimension)));
}

String GovernanceHealth::status_name(int status) {
    return String(core::to_string(static_cast<core::HealthStatus>(status)));
}
