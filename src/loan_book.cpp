#include "loan_book.h"

using namespace godot;

void LoanBook::_bind_methods() {
    ClassDB::bind_method(D_METHOD("open", "annual_revenue"), &LoanBook::open);
    ClassDB::bind_method(D_METHOD("offer", "offered", "free_quarters", "rate_percent", "exit_fee", "clauses"), &LoanBook::offer);
    ClassDB::bind_method(D_METHOD("publish", "loan"), &LoanBook::publish);
    ClassDB::bind_method(D_METHOD("strike", "loan", "clause"), &LoanBook::strike);
    ClassDB::bind_method(D_METHOD("vote", "loan", "yes", "no"), &LoanBook::vote);
    ClassDB::bind_method(D_METHOD("draw", "loan", "amount"), &LoanBook::draw);
    ClassDB::bind_method(D_METHOD("repay", "loan"), &LoanBook::repay);
    ClassDB::bind_method(D_METHOD("request", "event"), &LoanBook::request);
    ClassDB::bind_method(D_METHOD("end_quarter"), &LoanBook::end_quarter);
    ClassDB::bind_method(D_METHOD("get_state", "loan"), &LoanBook::get_state);
    ClassDB::bind_method(D_METHOD("get_clauses", "loan"), &LoanBook::get_clauses);
    ClassDB::bind_method(D_METHOD("get_owed", "loan"), &LoanBook::get_owed);
    ClassDB::bind_method(D_METHOD("get_payoff", "loan"), &LoanBook::get_payoff);
    ClassDB::bind_method(D_METHOD("get_limit"), &LoanBook::get_limit);
    ClassDB::bind_method(D_METHOD("get_room"), &LoanBook::get_room);
    ClassDB::bind_method(D_METHOD("get_refused_requests"), &LoanBook::get_refused_requests);
    ClassDB::bind_static_method(get_class_static(), D_METHOD("state_name", "state"), &LoanBook::state_name);

#define BIND_LOAN(name) ClassDB::bind_integer_constant(get_class_static(), "", #name, core::name)
    // LoanState
    BIND_LOAN(LOAN_OFFERED);
    BIND_LOAN(LOAN_PUBLISHED);
    BIND_LOAN(LOAN_VOTED_DOWN);
    BIND_LOAN(LOAN_AUTHORIZED);
    BIND_LOAN(LOAN_OWED);
    BIND_LOAN(LOAN_REPAID);
    // LoanClause
    BIND_LOAN(LOAN_CLAUSE_NONE);
    BIND_LOAN(LOAN_CLAUSE_GOVERNANCE_SEAT);
    BIND_LOAN(LOAN_CLAUSE_TIED_SUPPLIER);
    // LoanEvent: only the ones a script can request()
    BIND_LOAN(LOAN_EV_SIGN_UNSEEN);
    BIND_LOAN(LOAN_EV_EXCEED_LIMIT);
    BIND_LOAN(LOAN_EV_SUSPEND_FLOOR);
    BIND_LOAN(LOAN_EV_OFF_THE_BOOKS);
#undef BIND_LOAN
}

void LoanBook::open(int annual_revenue) { book = core::LoanBook(annual_revenue); }

int LoanBook::offer(int offered, int free_quarters, int rate_percent, int exit_fee, int clauses) {
    core::LoanTerms terms;
    terms.offered = offered;
    terms.free_quarters = free_quarters;
    terms.rate_percent = rate_percent;
    terms.exit_fee = exit_fee;
    terms.clauses = uint8_t(clauses);
    return book.offer(terms);
}

bool LoanBook::publish(int loan) { return book.publish(loan); }
bool LoanBook::strike(int loan, int clause) { return book.strike(loan, static_cast<core::LoanClause>(clause)); }
bool LoanBook::vote(int loan, int yes, int no) { return book.vote(loan, yes, no); }
bool LoanBook::draw(int loan, int amount) { return book.draw(loan, amount); }
bool LoanBook::repay(int loan) { return book.repay(loan); }

bool LoanBook::request(int event) {
    if (event < 0 || event >= core::LOAN_EVENT_COUNT) return false;
    return book.request(static_cast<core::LoanEvent>(event));
}

void LoanBook::end_quarter() { book.end_quarter(); }

int LoanBook::get_state(int loan) const { return has(loan) ? int(book.state(loan)) : -1; }
int LoanBook::get_clauses(int loan) const { return has(loan) ? int(book.terms(loan).clauses) : 0; }
int LoanBook::get_owed(int loan) const { return has(loan) ? book.owed(loan) : 0; }
int LoanBook::get_payoff(int loan) const { return has(loan) ? book.payoff(loan) : 0; }
int LoanBook::get_limit() const { return book.limit(); }
int LoanBook::get_room() const { return book.room(); }
int LoanBook::get_refused_requests() const { return book.refused_requests(); }

String LoanBook::state_name(int state) {
    return String(core::to_string(static_cast<core::LoanState>(state)));
}
