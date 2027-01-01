# Borrowing and Tier 1

How the Commonwealth borrows money in the game, as built, and the Tier 1 level
about it. The rules come from `cur/pddc-treasury-and-funding.md`.

## The rules

`core/loan_book.hpp` holds the whole mechanic. There is no randomness. A loan
moves through one table, `LOAN_TABLE`:

| State | What it means | Leaves it when |
|---|---|---|
| Offered | The lender has shown what it wants to show | the full terms are published |
| Published | Everyone can read it, and clauses can be struck out | the General Assembly votes |
| Voted down | No money | it's published again |
| Authorized | The money can be drawn, once | it's drawn |
| Owed | Interest is added as each quarter ends | it's paid off in full |
| Repaid | Nothing is owed | never |

- **Vote:** two thirds of the votes cast (§8.3(a)).
- **Limit:** what's borrowed on all loans together stays within 20% of a
  year's revenue. Interest doesn't count toward it (§8.3(b)).
- **Terms:** no vote until they're public (§8.3(c)).
- **Control:** a loan that gives the lender a seat, or ties the Commonwealth to
  the lender's suppliers, can't go to a vote until that clause is struck out
  (§8.3(d), §11.1(b)(6)).

Four things have no row in the table, so asking for them only adds to the
count of refused requests: signing unseen, borrowing over the limit, pausing a
protected budget (§6.4(a)(3)) and paying someone off the books (Constitution
§2.3(a)).

The Code doesn't mention a tied supplier by name. Counting it as control is
this game's reading of §11.1(b)(6).

## Where it shows up

**The Fine Print** (`godot/scripts/fine_print_level.gd`, on the
Commonwealth's Level Select) is Tier 1's goal. It follows that tier in
`docs/difficulty-architecture.md`: the platform loses money, the Combine
offers a loan, then it buys the only parts supplier and sends an investigator.
To win, the player closes the year with no debts, an income above the costs, a
second supplier and the probe answered.

The Combine's loan is legal once the two clauses are out, and it can even win.
It's free for half a year and then costs 30% a quarter, so it has to be paid
off before quarter 3 closes. The members' loan is half the size and forgives a
slow payer.

The document gives no numbers. Every price, rate and vote count is this
level's own puzzle, in the constants at the top of the script and in
`votes_for()`. A test plays every year there is: 12 of them win, 3 with the
Combine's loan, and none without a loan in the first quarter.

## Not built yet

Loans in the rest of the game. Credits exist only inside this level and The
Price of a Vote, and the station's own stores have no money in them. Tier 1's
other threat, new restrictions from Earth's regulators, isn't built either.
