#include "governance_health.hpp"

namespace core {

void GovernanceHealth::publish(const int (&scores)[HEALTH_DIMENSION_COUNT], int attendance, int largest_share) {
    const int before = index();
    for (int i = 0; i < HEALTH_DIMENSION_COUNT; ++i) {
        scores_[i] = scores[i] < 0 ? 0 : (scores[i] > HEALTH_MAX[i] ? HEALTH_MAX[i] : scores[i]);
    }
    const int now = index();
    // The first index has nothing to fall from.
    fall_ = year_ > 0 && now < before ? before - now : 0;
    ++year_;
    low_years_ = now < LOW_INDEX ? low_years_ + 1 : 0;

    const bool thin = attendance < ATTENDANCE_WATCH;
    risks_ = RISK_NONE;
    if (largest_share > LICENSE_WATCH) risks_ |= RISK_LICENSES;
    if (thin && thin_last_year_) risks_ |= RISK_ATTENDANCE;
    if (court_review()) risks_ |= RISK_STEEP_FALL;
    thin_last_year_ = thin;
}

int GovernanceHealth::index() const {
    int total = 0;
    for (int score : scores_) total += score;
    return total;
}

HealthStatus GovernanceHealth::status() const {
    const int now = index();
    for (const HealthBand &band : HEALTH_BANDS) {
        if (now < band.from) continue;
        return band.status == HEALTH_ASCENDING && court_review() ? HEALTH_CAUTION : band.status;
    }
    return HEALTH_CRISIS;
}

bool GovernanceHealth::review_due() const {
    return year_ > 0 && (year_ % REVIEW_YEARS == 0 || low_years_ == LOW_YEARS);
}

const char *to_string(HealthDimension d) {
    switch (d) {
        case HEALTH_PARTICIPATION: return "Participation";
        case HEALTH_TRANSPARENCY: return "Transparency";
        case HEALTH_EQUITY: return "Equity";
        case HEALTH_CAPTURE_RESISTANCE: return "Capture resistance";
        case HEALTH_INTEGRITY: return "Integrity";
        default: return "Unknown";
    }
}

const char *to_string(HealthStatus s) {
    switch (s) {
        case HEALTH_ASCENDING: return "Ascending";
        case HEALTH_CAUTION: return "Caution";
        case HEALTH_WARNING: return "Warning";
        case HEALTH_CRISIS: return "Crisis";
        default: return "Unknown";
    }
}

} // namespace core
