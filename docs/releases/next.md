# Next release

## What a caller has to do

Nothing: this is the first release.

## What an implementation has to do

Nothing: this is the first release.

## Breaking changes

None.

## Added

- `magntre.bank.v1` with `ImportLines`, the scope `accounting.bank_lines` and its refusal codes.
- `magntre.invoices.v1` with `UpsertContact` and `ReceiveInvoice`, the scope `accounting.invoices` and the reasons an
  invoice is held for, and what a delivery answers after a person dismissed a held one.
- `magntre.invoices.v1`: an invoice's optional `due_date`, which books nothing and which a later delivery
  replaces or takes back.
- `magntre.payroll.v1` with `PostPayRun`, the scope `accounting.payroll` and its roles, states and reasons.
