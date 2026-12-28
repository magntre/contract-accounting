# Next release

## What a caller has to do

Nothing: this is the first release. A caller written against `main` reads Breaking changes below.

## What an implementation has to do

Nothing: this is the first release.

## Breaking changes

- `magntre.payroll.v1`, written behaviour only, against `main`: a run for a locked day, a new one or a correction, can stay
  `SAVED` instead of being refused, and a correction dated in a locked period of a run with nothing booked can be refused or kept, where
  it was booked. A caller handles both as the state table says, and names the posting that still stands in `replaces`.

## Added

- `magntre.bank.v1` with `ImportLines`, the scope `accounting.bank_lines` and its refusal codes.
- `magntre.invoices.v1` with `UpsertContact` and `ReceiveInvoice`, the scope `accounting.invoices` and the reasons an
  invoice is held for, and what a delivery answers after a person dismissed a held one.
- `magntre.invoices.v1`: an invoice's optional `due_date`, which books nothing and which a later delivery
  replaces or takes back.
- `magntre.payroll.v1` with `PostPayRun`, the scope `accounting.payroll` and its roles, states and reasons.
- `magntre.payroll.v1`: a pay run's optional `period_from` and `period_to`, which book nothing and are no part of
  what makes a repeat the same.
