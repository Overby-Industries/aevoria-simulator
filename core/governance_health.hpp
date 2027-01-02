#pragma once

// GovernanceHealth -- how the Commonwealth finds out, year after year, that
// something is wrong while nothing seems to be.
//
// Every year the Anti-Capture Compliance Officer publishes the Governance
// Health Index: five scores that add up to 100
// (cur/pddc-amendment-and-safeguards.md §14). The total decides what the
// Commonwealth has to do about it. A steep fall counts even when the total is
// still high. Three Capture Risk Indicators are watched with it (§11.4), and
// every ten years, or after three low ones in a row, the whole Constitution
// is reviewed (§15).
//
// Same shape as CaptureTribunal: constexpr tables, no randomness, no engine
// types. Time passes only when publish() is called, once for each year.

#include <cstdint>

namespace core {

enum HealthDimension : uint8_t {
    HEALTH_PARTICIPATION = 0,
    HEALTH_TRANSPARENCY,
    HEALTH_EQUITY,
    HEALTH_CAPTURE_RESISTANCE,
    HEALTH_INTEGRITY,
    HEALTH_DIMENSION_COUNT
};

// What each one can add to the index, §14.2.
inline constexpr int HEALTH_MAX[HEALTH_DIMENSION_COUNT] = {20, 20, 20, 25, 15};

enum HealthStatus : uint8_t {
    HEALTH_ASCENDING = 0,  // nothing has to be done
    HEALTH_CAUTION,        // an improvement plan within 30 days
    HEALTH_WARNING,        // the Assembly meets, and a repair plan within 45
    HEALTH_CRISIS,         // the Fault Handler
    HEALTH_STATUS_COUNT
};

struct HealthBand {
    HealthStatus status;
    int from;  // the lowest index that still counts
};

// Best first, §14.3.
inline constexpr HealthBand HEALTH_BANDS[] = {
    {HEALTH_ASCENDING, 80},
    {HEALTH_CAUTION, 65},
    {HEALTH_WARNING, 50},
    {HEALTH_CRISIS, 0},
};

// Combine with |.
enum CaptureRisk : uint8_t {
    RISK_NONE = 0,
    RISK_LICENSES = 1 << 0,    // one holder has more than 20%, §11.4(a)
    RISK_ATTENDANCE = 1 << 1,  // under 30% twice in a row, §11.4(c)
    RISK_STEEP_FALL = 1 << 2,  // more than 10 points in a year, §11.4(g)
};

class GovernanceHealth {
public:
    static constexpr int LICENSE_WATCH = 20;    // percent, §11.4(a)
    static constexpr int LICENSE_LIMIT = 25;    // percent, Treasury §11.2(a)
    static constexpr int ATTENDANCE_WATCH = 30; // percent, §11.4(c)
    static constexpr int STEEP_FALL = 10;       // points, §14.4
    static constexpr int REVIEW_YEARS = 10;     // §15.1
    static constexpr int LOW_YEARS = 3;         // §15.2(b)
    static constexpr int LOW_INDEX = 65;        // §15.2(b)
    static constexpr int OFFICE_YEARS = 4;      // one term, not renewable, §11.1

    // One year's index. Scores outside their range are cut to it. `attendance`
    // and `largest_share` are percentages, as the record shows them.
    void publish(const int (&scores)[HEALTH_DIMENSION_COUNT], int attendance, int largest_share);

    int year() const { return year_; }
    int score(HealthDimension dimension) const { return scores_[dimension]; }
    // Out of 100.
    int index() const;
    // What the index calls for. A steep fall is never Ascending.
    HealthStatus status() const;
    // How far the index fell since last year, or 0.
    int fall() const { return fall_; }
    // The Court of Conscience has to look into a fall like this one.
    bool court_review() const { return fall_ > STEEP_FALL; }
    uint8_t risks() const { return risks_; }
    // The Constitution is reviewed this year.
    bool review_due() const;

    // A group of companies counts as one holder.
    static bool over_limit(int share) { return share > LICENSE_LIMIT; }

private:
    int scores_[HEALTH_DIMENSION_COUNT] = {};
    int year_ = 0;
    int fall_ = 0;
    int low_years_ = 0;  // in a row
    bool thin_last_year_ = false;
    uint8_t risks_ = RISK_NONE;
};

const char *to_string(HealthDimension d);
const char *to_string(HealthStatus s);

} // namespace core
