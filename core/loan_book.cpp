#include "loan_book.hpp"

namespace core {

bool LoanBook::apply(int loan, LoanEvent event) {
    if (loan < 0 || loan >= count()) return false;
    for (const LoanTransition &row : LOAN_TABLE) {
        if (row.from == loans_[loan].state && row.event == event) {
            loans_[loan].state = row.to;
            return true;
        }
    }
    return false;
}

int LoanBook::offer(const LoanTerms &terms) {
    Loan loan;
    loan.terms = terms;
    loans_.push_back(loan);
    return count() - 1;
}

bool LoanBook::publish(int loan) { return apply(loan, LOAN_EV_PUBLISH); }

bool LoanBook::strike(int loan, LoanClause clause) {
    if (loan < 0 || loan >= count() || !(loans_[loan].terms.clauses & clause)) return false;
    if (!apply(loan, LOAN_EV_STRIKE)) return false;
    loans_[loan].terms.clauses &= uint8_t(~clause);
    return true;
}

bool LoanBook::vote(int loan, int yes, int no) {
    if (loan < 0 || loan >= count() || loans_[loan].terms.clauses != LOAN_CLAUSE_NONE) return false;
    if (yes < 0 || no < 0 || yes + no == 0) return false;
    const bool passed = yes * 3 >= (yes + no) * 2;
    return apply(loan, passed ? LOAN_EV_AUTHORIZE : LOAN_EV_VOTE_DOWN);
}

bool LoanBook::draw(int loan, int amount) {
    if (loan < 0 || loan >= count()) return false;
    if (amount <= 0 || amount > loans_[loan].terms.offered || amount > room()) return false;
    if (!apply(loan, LOAN_EV_DRAW)) return false;
    loans_[loan].principal = amount;
    loans_[loan].owed = amount;
    return true;
}

bool LoanBook::repay(int loan) {
    if (!apply(loan, LOAN_EV_REPAY)) return false;
    loans_[loan].principal = 0;
    loans_[loan].owed = 0;
    return true;
}

bool LoanBook::request(LoanEvent event) {
    // The steps that do exist have their own functions, with their own checks.
    if (event >= LOAN_EV_SIGN_UNSEEN) {
        for (int loan = 0; loan < count(); ++loan) {
            if (apply(loan, event)) return true;
        }
    }
    ++refused_requests_;
    return false;
}

void LoanBook::end_quarter() {
    for (int i = 0; i < count(); ++i) {
        if (!apply(i, LOAN_EV_QUARTER)) continue;
        Loan &loan = loans_[i];
        if (++loan.quarters > loan.terms.free_quarters) {
            loan.owed += (loan.owed * loan.terms.rate_percent + 99) / 100;
        }
    }
}

int LoanBook::payoff(int loan) const {
    return loans_[loan].state == LOAN_OWED ? loans_[loan].owed + loans_[loan].terms.exit_fee : 0;
}

int LoanBook::room() const {
    int left = limit();
    for (const Loan &loan : loans_) left -= loan.principal;
    return left;
}

const char *to_string(LoanState s) {
    switch (s) {
        case LOAN_OFFERED: return "Offered";
        case LOAN_PUBLISHED: return "Published";
        case LOAN_VOTED_DOWN: return "Voted down";
        case LOAN_AUTHORIZED: return "Authorized";
        case LOAN_OWED: return "Owed";
        case LOAN_REPAID: return "Repaid";
        default: return "Unknown";
    }
}

} // namespace core
