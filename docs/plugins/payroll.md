# Payroll journal

`magntre.payroll.v1`: a payroll system hands the accounting system the totals of each pay run it has approved, to be
booked. The contract is [`payroll.proto`](../../proto/magntre/payroll/v1/payroll.proto) and this page. An implementation
can offer it without offering anything else of this repository.

How to call, and what holds for every contract here, is in [the index](README.md).

The payroll system calculates the pay, pays it and files the returns. This contract only tells the books about a run: it
moves no money and files nothing.

## Scopes

| Scope | Gives | Methods |
|---|---|---|
| `accounting.payroll` | booking the totals of the tenant's pay runs, and correcting and reversing them | `PayrollService/PostPayRun` |

## What is sent

A posting carries totals by role for the whole run. It has no field for a person: no name, employee number, head count,
rate, hours, leave or reason, and no free text. A caller puts nothing about a person into an `id` either.

A run that pays one person is sent the same way. Its totals are then that person's pay, and anyone who can read the
books can see them. An implementation writes no amount of a posting to a log.

## Methods

### `magntre.payroll.v1.PayrollService/PostPayRun`

Books one pay run, or replaces one sent before. A run with nothing to book is not sent, unless it replaces one.

| Field | Rules |
|---|---|
| `id` | required: the caller's own permanent name of this posting, 1 to 64 of `A` to `Z`, `a` to `z`, `0` to `9`, `.`, `_` and `-` |
| `pay_date` | required: a day written `YYYY-MM-DD`, `1900-01-01` or later; a day of the calendar; it may be after today |
| `currency` | required: the ISO 4217 code, three capital letters, of the currency the books are kept in |
| `lines` | at most one for each [role](#roles), and no other role; may be empty only with `replaces` |
| `replaces` | absent, or the `id` of the posting this one takes the place of, written as `id` is |
| `period_from`, `period_to` | both absent, or both present: the first and last day of the pay period, written as `pay_date` is, `period_from` not after `period_to`; no rule ties them to `pay_date` |

The period changes no entry. An implementation may show it to tell one run from another.

A line has a `role`, an `amount` and, optionally, a `due_date`. `amount` is in the currency's smallest unit, as text,
`[1-9][0-9]*` of at most 15 digits: a role with nothing to book has no line. Never read or write it through a
floating-point number.

`due_date` is a day written as `pay_date` is: when the caller has to pay what the line says is owed. It changes no
entry, and an implementation keeps it with the posting but need not show it or use it. It is absent on `WAGES`, `EMPLOYER_RETIREMENT` and `OTHER_DEDUCTIONS_PAYABLE`; on `NET_PAY_PAYABLE` it is absent
or equal to `pay_date`; on the other roles it is absent or any day written that way.

#### Roles

The values of `Role` and of `PostingState` are written here without their prefixes, `ROLE_` and `POSTING_STATE_`. The
side of a line follows from its role. The caller names no account: the operator sets in the accounting system which
account each role is booked to.

| `role` | Side | What it totals |
|---|---|---|
| `WAGES` | debit | gross pay, allowances included |
| `EMPLOYER_RETIREMENT` | debit | the employer's retirement savings contributions |
| `TAX_PAYABLE` | credit | tax withheld from pay |
| `EMPLOYER_CONTRIBUTION_TAX_PAYABLE` | credit | tax on the employer's contributions |
| `RETIREMENT_PAYABLE` | credit | the retirement savings contributions of both, less the tax on the employer's |
| `STUDENT_LOAN_PAYABLE` | credit | student loan repayments withheld |
| `CHILD_SUPPORT_PAYABLE` | credit | child support withheld |
| `OTHER_DEDUCTIONS_PAYABLE` | credit | every other deduction, those the employer keeps included |
| `NET_PAY_PAYABLE` | credit | what is to be paid to the people of the run |

The debits of a posting add up to its credits.

#### Repeats

An `id` names one posting within the tenant, whoever sends it, for ever, compared byte by byte: any caller with the
scope can repeat or replace it. Its content is `pay_date`, `currency`, `replaces` and the lines, whose order does not
count. The period is not part of it: a repeat with another period, or none, is not refused for that, and changes
nothing held. The period of a posting is the one it was saved with, and none when it was saved with none. A request with the `id` and content of a saved posting books nothing again and answers that posting's state now,
whatever has changed since. A booked posting stays `BOOKED` when a later one reverses it. With other content the request
is refused `ID_IN_USE`. Of requests that arrive together with one `id`, one content is saved, and a request with another
is refused `ID_IN_USE` like any later one.

#### The answer

The accounting system saves a posting before it answers, and may book it later, without being asked again. `state` says
how far it is:

| `state` | Meaning | What the caller does |
|---|---|---|
| `SAVED` | saved, and not every entry of it is booked yet | sends the same request again later |
| `HELD` | saved, with nothing of it booked until the operator puts something right: `reason` says what | tells the person, and sends the same request again later |
| `BOOKED` | every entry of the posting is in the books | nothing more |
| `REFUSED` | it never will be booked: `reason` says why. This is final for the `id` | tells the person; to try again, sends a new `id` |

| `state` | `reason` | When |
|---|---|---|
| `HELD` | `UNMAPPED_ROLE` | no account is set for a role of the posting |
| `REFUSED` | `PERIOD_LOCKED` | `pay_date` is in a locked period, [no exception](#locked-periods) applies and the implementation will not book it later |
| `REFUSED` | `REPLACED` | another posting replaced it before it was booked |

An implementation always sets `state`, and `reason` is empty with `SAVED` and `BOOKED`. A caller takes a `reason` it
does not know as its `state` says, and a `state` it does not know as `SAVED`. A caller keeps the request and sends it
again, waiting longer before each new try up to a longest wait of its choosing, until the answer is `BOOKED` or
`REFUSED`. Until then it does not send the same run under another `id` without `replaces`, which could book it twice. A
`SAVED` answer does not say that the posting will be booked: a period can be locked between saving and booking. One
[kept for a locked day](#locked-periods) can stay `SAVED` until a person acts, however long that takes: the caller goes
on asking, and sends a change of the run with `replaces`.

`booked_date` is the date of the entry made from the `lines`, and `reversal_date` the date of the entry that reverses
the replaced posting. Both are written as `pay_date` is, and each is absent until `state` is `BOOKED`, and when there is
no such entry. `replaces` repeats the request's. A caller shows the person a `booked_date` that is not the `pay_date`,
and a `reversal_date` that is not the day the replaced posting was booked on.

#### Corrections and reversals

A posting with `replaces` takes the place of an earlier one. It carries the run's full new totals, never a difference.
With no lines it only reverses: its `pay_date` is still required and dates nothing, so a locked day or one before the
opening date does not refuse it. A later or extra run that corrects nothing is a new `id` without `replaces`.

The accounting system reverses the entry of the replaced posting and books the new one. The two are saved together but
reach the books one after the other, so a reader of the books can see the reversal alone for a while, and `state` is
`SAVED` until both are booked.

Nothing of a `HELD` correction is booked, the reversal included. The accounts for both entries are taken together,
before either is booked: an account unset after that holds neither.

A replaced posting that is not booked yet is not booked while its replacement, or one that took over from that, is
`SAVED` or `HELD`. Once one of them is `BOOKED` the replaced one never is, nothing is reversed, and it answers
`REFUSED`, `REPLACED`. One whose booking was already under way may still be booked: the replacement stays `SAVED` until
that is known, and then reverses it.

`replaces` names a posting of the tenant that is not refused and that no other posting replaces, unless that other one
is refused `PERIOD_LOCKED`. A posting with no lines cannot be named in `replaces`: after a reversal alone, the run is
sent again without it. A request that names any other posting is refused. Of requests that arrive together to replace
one posting, one is saved, and the others are refused `NOT_STANDING` like any later one. A posting refused
`PERIOD_LOCKED` replaces nothing: the one it named still stands, and the next change of the run names that one.

A replacement that is not booked yet can be replaced too. The new posting takes over its place: what that one would have
reversed, the new one reverses.

#### Locked periods

The books are locked up to and including a day. A day after it is open, and the first open day is the day after it. This
is judged when an entry is booked, not when the posting is saved.

A posting with lines whose `pay_date` is locked, and that no exception below covers, is not booked on that day while it
is locked. An implementation either refuses it, `PERIOD_LOCKED`, or keeps it `SAVED` while a person can still have it
booked: on `pay_date` if that is open again, and otherwise on the first open day. The `BOOKED` answer gives the day in
`booked_date`. A kept one can be named in `replaces` like any other that is not booked, and a replacement with no lines
withdraws it: the kept one answers `REFUSED`, `REPLACED` once that replacement is `BOOKED`, which is at once when there
is nothing to reverse.

A correction or reversal is not refused, and waits for no person, when the entry it reverses is booked and that entry's
date has been locked since. The reversal is booked on the first open day instead of that date, and the new entry on the first
open day when `pay_date` is locked too. The answer says the dates used and names the replaced posting.

Any other correction with lines and a locked `pay_date` is refused or kept like a posting without `replaces`: one with nothing
booked to reverse, and one whose entry to reverse has an open date. While it is not booked, nothing is reversed.
Once its reversal is booked, though, a lock set since neither refuses nor keeps it: its new entry goes to the first open
day.

#### The opening date

The accounting system starts its books from balances as at the end of an opening date, which the operator sets and this
contract does not tell. A run paid on or before it is in those balances already.

#### Errors

A request refused with an error saves nothing. The trailer `magntre-refusal` holds the reason. No error carries a value
of the request. Of several reasons one is given; which is not specified.

| Status | Reason | When | What the caller does |
|---|---|---|---|
| `INVALID_ARGUMENT` | `BAD_REQUEST` | a field or line breaks a rule above | fixes the request |
| `INVALID_ARGUMENT` | `UNBALANCED` | the debits are not the credits | fixes the request |
| `FAILED_PRECONDITION` | `NO_BOOKS` | the tenant's books are not set up | sends the same request after the operator has set them up |
| `FAILED_PRECONDITION` | `CURRENCY_MISMATCH` | `currency` is not the one the books are kept in | fixes its settings, or the currency it sends |
| `FAILED_PRECONDITION` | `BEFORE_OPENING` | the posting has lines and `pay_date` is on or before the opening date: the opening balances hold the run | does not send it |
| `ALREADY_EXISTS` | `ID_IN_USE` | the `id` is saved with other content | finds out why the content differs; a changed run is sent under a new `id`, with `replaces` if a posting of the run still stands |
| `NOT_FOUND` | `UNKNOWN_REPLACED` | the tenant has no posting with the `id` in `replaces` | fixes the request |
| `FAILED_PRECONDITION` | `NOT_STANDING` | the posting in `replaces` is refused, already replaced, or has no lines | finds the posting that stands |

After `ABORTED`, `UNAVAILABLE`, `INTERNAL`, a deadline or no answer at all, sending the request again is safe.

## What an implementation needs

- An account for each role, set by the operator. Several roles may share an account. A role is never booked to a bank
  account, or to an account the accounting system already uses for something else of its own.
- The tenant's books set up, with the currency they are kept in, their opening date and the day up to which they are locked.
- To answer only once the posting is saved.
- A way for a person to match the payments of wages and of tax against the accounts of the payable roles. Net pay may
  reach the bank as one line or as many.
