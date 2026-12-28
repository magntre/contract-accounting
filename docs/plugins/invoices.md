# Invoices

`magntre.invoices.v1`: a billing system hands the accounting system its contacts, the invoices it has issued and
the payments it has received for them. The contract is [`invoices.proto`](../../proto/magntre/invoices/v1/invoices.proto)
and this page. An implementation can offer it without offering anything else of this repository.

The tax rules here are New Zealand's GST. The page gives none for another country.

How to call, and what holds for every contract here, is in [the index](README.md).

The billing system creates, numbers and sends the invoices. This contract only tells the books about them: it makes
no document and sends none to anyone.

## Scopes

| Scope | Gives | Methods |
|---|---|---|
| `accounting.invoices` | recording the tenant's contacts, issued invoices and their payments, which books them | `InvoiceService/UpsertContact`, `InvoiceService/ReceiveInvoice` |

## Common rules

A contact's `source_id`, an invoice's `id` and a payment's `gateway` with its `id` are the billing system's own, and
name one thing within the tenant, whoever sends it. They never change. `source_id`, `invoice.id` and a payment's `id`
are each 1 to 128 ASCII characters from 0x20 to 0x7E. An implementation treats them as opaque text.

A date is a day of the calendar written `YYYY-MM-DD`, the business's local date: `1900-01-01` or later, and no later
than the day after today in the organisation's time zone, which is set in the accounting system.
[`due_date`](#the-due-date) alone may be later than that.

A time is written as RFC 3339 writes it: `2026-04-01T09:00:00Z`, with seconds up to 59, an optional fraction of at
most nine digits, and `Z` or an offset written `+hh:mm` or `-hh:mm`, such as `+12:00`, with `T` and `Z` in capitals.
Its day, as written, is `1900-01-01` or later, and it is at most 5 minutes ahead of the accounting system's clock. Times are compared as
instants, whatever their offset.

An amount is a `Money`: `amount` in the currency's smallest unit, as text, `-?(0|[1-9][0-9]*)` of at most 15 digits,
the sign not counted, and `currency`, an ISO 4217 code of three capital letters. `-0` is zero, and amounts are compared by value. A `Money` that is required and absent breaks
this rule, except `applied_amount`, which has [a reason of its own](#held). Never read or write it through a floating-point number.

A text holds no control character (category Cc), and its length is counted in Unicode code points.

A request is at most 1 MiB, serialized. A larger one answers `RESOURCE_EXHAUSTED`, with no `magntre-refusal` trailer.

## Methods

### `magntre.invoices.v1.InvoiceService/UpsertContact`

Stores the contact under its `source_id`, or replaces what is stored.

| Field of `Contact` | Rules |
|---|---|
| `source_id` | required |
| `changed_at` | required: when the billing system last changed the contact, a time |
| `name` | 1 to 200 |
| `email` | at most 254; may be empty |
| `country` | the ISO 3166-1 code, or empty. The rule is two capital letters `A` to `Z`: they are not checked against the list |
| `address_lines` | at most 6, each at most 200; may be empty |
| `tax_number` | at most 30; may be empty |

The answer is `STALE` when the request has a `changed_at` earlier than the stored one: an older contact changes
nothing. Otherwise it is `UNCHANGED` when the request has the same values as the stored contact, and `STORED` when not.
The same values with a later `changed_at` move the stored `changed_at` forward. With an equal `changed_at` and other
values, the values of the request taken in later are stored; of two calls made at once, either may be the later. A
request that breaks a rule above is refused. A caller gives each change of a contact its own, later `changed_at`: of two
versions with one `changed_at`, a repeat of the first puts it back. A caller keeps `changed_at` from going back, also
when its clock is set back: a change sent with an earlier one is `STALE` and not stored, and a caller that gets `STALE`
for the contact as it is now sends it again with a later `changed_at`.

Contacts are personal data. An implementation writes them to no log.

### `magntre.invoices.v1.InvoiceService/ReceiveInvoice`

Takes in one invoice as the billing system has it now: its contact, the invoice and **every** payment recorded for
it. The billing system sends it each time a payment is received, not only when the invoice is paid in full.

**OK means saved.** A request that can be read and whose `invoice.id` keeps [its rule](#common-rules) is stored
and answered OK, also when the accounting system cannot book it. A caller therefore does not send a `HELD` invoice
again to make it work: a person acts on it in the accounting system.

| Field | Rules |
|---|---|
| `contact` | required: the invoice's contact, stored as `UpsertContact` stores it. One that breaks a rule is not stored, and the invoice is `HELD`, `BAD_VALUE` |
| `invoice` | see below |
| `payments` | every payment of the invoice, at most 100; empty when nothing is paid |
| `credit_notes`, `applied_credits`, `refunds` | [not taken yet](#credits-refunds-and-fees) |
| `sent_at` | required: when the billing system sent the invoice, a time |

A newer state of an invoice is sent with a later `sent_at`. A caller keeps `sent_at` from going back, also when its
clock is set back: a state sent with an earlier `sent_at` than the newest delivery kept, held or accepted,
changes nothing, its contact neither, and answers `STALE`. A caller that gets `STALE` for the billing system's current
state has a clock or a queue that went back, and sends it again with a later `sent_at`. Sending the same request again
after a failure keeps its `sent_at`.

#### The invoice

| Field of `Invoice` | Rules |
|---|---|
| `id` | required |
| `number` | 1 to 50: the number on the invoice, not used by another accepted invoice of the tenant sent through this contract. [Spaces at its ends](#the-invoice) are dropped before it is counted, and the rest compared exactly |
| `billing_date` | the date of the invoice, which is the date it is booked on |
| `total` | with tax; zero or more. Its `currency` is the invoice's |
| `tax_total` | the GST in `total`; zero or more |
| `closed` | true when the billing system counts the invoice as paid |
| `lines` | at most 200 |
| `due_date` | the day the invoice is to be paid by, or empty: see [the due date](#the-due-date) |

The spaces dropped from the ends of `number` are every character of category Zs, U+0020 and U+00A0 among them, and
U+2028, U+2029 and U+FEFF. Spaces inside it count, and a control character anywhere in it is `BAD_VALUE`.

| Field of `Line` | Rules |
|---|---|
| `description` | 1 to 500: what was sold |
| `net` | without tax; negative for a discount |
| `tax` | the GST on the line, which is kept as sent and never recalculated |
| `treatment` | for a line whose `tax` is zero; unspecified otherwise |
| `zero_rating_ground` | for `ZERO_RATED`: `EXPORTED_SERVICES`, `EXPORTED_GOODS`, `GOING_CONCERN`, `LAND` or `OTHER`; empty otherwise. `OTHER` is held for a person |

`billing_date`, `total`, `tax_total`, a line's `net` and `tax`, and a payment's `date` and `amount` are required. The `net` and `tax` of all lines add up to `total`, and their `tax` to `tax_total`. Every `Money` in `invoice` is in
the currency of its `total`; a payment's `amount` [may be in another](#payments).

**A line without GST says why.** It is never zero-rated only because it has no tax: it may be `EXEMPT`, `OUTSIDE_SCOPE`
(not a supply that GST applies to), `ZERO_RATED` on a ground, or wrong. The contact's country is not the reason. A ground not listed above, a ground without
`ZERO_RATED`, or a `treatment` on a line with tax is `BAD_VALUE`.

A line with GST has New Zealand's 15% of its `net`, within one minor unit.

An invoice whose `total` is zero and that has no payment is `ACCEPTED` and books nothing; with a payment it is
`HELD`, `OVERPAID`.

#### Payments

| Field of `Payment` | Rules |
|---|---|
| `id` | required |
| `gateway` | required: a stable code for how the money came, a bank transfer included, 1 to 32 of `a` to `z`, `0` to `9` and `-` |
| `date` | the day the money was received |
| `amount` | what was paid, in the currency it was paid in; more than zero |
| `applied_amount` | how much of the invoice it settles, in the invoice's currency; more than zero. Required when `amount` is in another currency. Otherwise it may be absent, and when present equals `amount` |
| `fee` | [not taken yet](#credits-refunds-and-fees) |

Every payment is booked on its `date` into a clearing account for its gateway and currency, which the operator sets
in the accounting system, never into a bank account. The money that later reaches the bank is matched against that
account, so it is not counted twice. A caller leaves `fee` absent: a gateway's fee is entered when the gateway's payout is
matched against that account.

#### What the accounting system does

Deliveries of one invoice are taken in one after another: a second waits for the first. A delivery with the
[same content](#same-content) as a held one of that `invoice.id` is answered [as held](#held), whatever its
`sent_at`, with the exceptions there. Otherwise the first
row that matches decides. Content and payments are compared with what was last accepted under the `invoice.id`:

| The delivery | What happens | Answer |
|---|---|---|
| a `sent_at` earlier than the newest kept one's, held or accepted | nothing | `STALE` |
| nothing accepted under the `invoice.id`, and no [reason below](#held) applies | the invoice and its payments are booked, unless [the opening date](#the-opening-date) says otherwise | `ACCEPTED` |
| the [same content](#same-content), [left-out payments](#held) apart | nothing is booked; [the due date](#the-due-date) is taken | `UNCHANGED` |
| an accepted payment is missing | nothing is booked | `HELD`, `PAYMENT_REMOVED` |
| a field of the invoice or of an accepted payment differs, except `due_date`, and `closed` going from false to true | nothing is booked | `HELD`, `CHANGED` |
| payments not [left out](#held) are added, `closed` goes from false to true, or both, and no [reason below](#held) applies | the new payments are booked | `ACCEPTED` |

##### Same content

The same content is the same fields of the invoice, `closed` included, the same lines in the same order, and the same
payments, each with its `fee`, and the same `credit_notes`, `applied_credits` and `refunds`; the order of these four
lists does not count. A payment [left out](#held) is not compared. The contact, `due_date` and `sent_at` are not part of it: a new contact with an unchanged invoice is stored and answers `UNCHANGED`.

A repeat of a request therefore answers `UNCHANGED` where the first answered `ACCEPTED`, or `STALE` once a delivery with a
later `sent_at` is kept, and books nothing twice.

A payment sent again with the same `gateway` and `id` is not booked a second time, also after the accounting system is
restored from a backup. This relies on the billing system never changing them, and says nothing about entries a person
makes by hand.

Two invoices with one `number`, or with one payment `gateway` and `id`, are never both accepted, also when they arrive
at the same time; a [left-out](#held) payment does not count here. A held invoice reserves neither: both are checked again when it is released or sent with other
content.

A delivery whose `sent_at` breaks its rule, by being absent, not a time or too far ahead of the clock, is `HELD`,
`BAD_VALUE`, and neither its `sent_at` nor its contact counts. It, and one held only because of its contact, is judged
afresh when sent again with that put right, unless a person [dismissed](#held) it.

##### The due date

`due_date` is written as a date is: any day from `billing_date` on, however far ahead. It is empty when the billing
system does not know it: neither side works one out from `billing_date`, payment terms or anything else.

It books nothing and holds nothing. One that is not such a day is no `BAD_VALUE`: it is not kept, as if it were empty,
and nothing in the answer says so.

A caller that knows it sends it with every delivery. An accepted invoice has the due date of the newest delivery of it
that was answered `ACCEPTED` or `UNCHANGED`: a later one with another replaces it, and one with none takes back what
an earlier one gave. The `sent_at` of an `UNCHANGED` delivery counts as kept, so
an older one that arrives after it is `STALE`. Of two such deliveries with an equal `sent_at`, the one taken in later counts.

A held delivery keeps its own due date, which the invoice gets only when a person releases or accepts that delivery.
Until then an accepted invoice keeps the one it has. A delivery [answered as held](#held) for its content, with a
`sent_at` later than that of the newest kept one, counts as kept too, and only the held delivery's due date changes,
to its own or none. One with an earlier or an equal `sent_at` changes no due date.

##### Held

A held delivery sent again with the [same content](#same-content), except one held for its `sent_at` or its contact as above, answers `HELD`
with the same reason, makes no second item and books nothing, also after its cause is fixed: a person releases it in the accounting system. Once it is
released or accepted, the repeat answers `UNCHANGED`. A delivery with other content is judged afresh and replaces the
held one.

A person in the accounting system may instead dismiss a held delivery, and it is then not booked. Its `sent_at` still counts as
kept. The same content sent
again, whatever its `sent_at`, makes no new item for a person and answers `HELD` with the reason it was held for, unless
the invoice was accepted and nothing in it differs from that but payments now left out, as below.
That holds also for one that was held for its `sent_at` or its contact and now comes with a good one. A dismissal never
makes a good copy of accepted content answer `HELD`: where the dismissed content is what was accepted, a good copy
answers `UNCHANGED`, and one still broken `HELD` with the reason the dismissed one was held for.

If nothing was accepted under that `invoice.id`, a later delivery with other content answers `HELD`,
`DISMISSED_BEFORE`, and is booked only if a person releases it. From then the `invoice.id` is as any other accepted one.

If the invoice was accepted before, the payments of the held delivery that are not booked are left out: a later
delivery is judged without each of them that comes, under the same `gateway` and `id`, with the same `date`, `amount`,
currency, `applied_amount` and `fee`, an absent `applied_amount` counting as equal to `amount`. So it may answer
`ACCEPTED` or `UNCHANGED` although that payment is not booked, and the dismissed content itself answers `UNCHANGED`
where nothing else in it differs from what was accepted. A left-out payment that is still carried counts as paid for `UNPAID_CLOSED`, not for
`OVERPAID`. One that comes with other values answers `HELD`, `DISMISSED_BEFORE`, and a person books it or leaves it out
again. A delivery that no longer has it does not count it as paid, and is not `PAYMENT_REMOVED` for that.

A payment of a dismissed delivery that is not booked does not hold its `gateway` and `id`: another invoice can be
accepted and booked with them, and a later delivery that still carries it as it was left out is judged without it all
the same.

An invoice answered `ACCEPTED` that the books then could not take can also be left out of them by a person. The same content sent
again then answers `UNCHANGED`. Any other delivery of it answers `HELD`, `DISMISSED_BEFORE`, and releasing it books the
invoice with what came with it. One that differs only by `closed` going to true, with no payment, is answered like that
too and makes no new item for a person.

A new delivery that cannot be booked is also answered `HELD`. `held_reason` says why, and is empty for any other
answer. Of several reasons one is given; which is not specified. A caller takes a `held_reason` it does not know as
`HELD` like any other.

What is paid is the sum of the payments' `applied_amount`, or of `amount` where that is absent.

| `held_reason` | When |
|---|---|
| `BAD_VALUE` | a field breaks a rule of this page |
| `LINES_TOTAL` | the lines do not add up to `total` or `tax_total` |
| `TAX_RATE` | a line's `tax` is neither zero nor 15% of its `net`, within one minor unit |
| `NO_TAX_REASON` | a line without tax has no `treatment`, or a zero-rated one has no ground or `OTHER` |
| `UNPAID_CLOSED` | `closed`, and less than `total` is paid |
| `OVERPAID` | more than `total` is paid |
| `NUMBER_IN_USE` | another accepted invoice of the tenant sent through this contract has the `number` |
| `PAYMENT_ID_IN_USE` | another accepted invoice of the tenant has a payment with that `gateway` and `id`, not one [left out](#held), or two of the request do |
| `UNKNOWN_GATEWAY` | no clearing account is set for the payment's gateway and currency |
| `NO_APPLIED_AMOUNT` | a payment in another currency has no `applied_amount` |
| `CURRENCY_OFF` | the implementation does not take the currency. One that is not three capital letters is `BAD_VALUE` |
| `NO_RATE` | the invoice is in another currency than the one the books are kept in, and the implementation has no exchange rate for its `billing_date` or a payment's `date` |
| `BEFORE_OPENING_UNMATCHED` | see [the opening date](#the-opening-date) |
| `DISMISSED_BEFORE` | a person [dismissed](#held) this invoice, left out a payment that now comes with other values, or left an accepted invoice out of the books |
| `CREDIT_NOT_SUPPORTED` | the delivery has `credit_notes` or `applied_credits` |
| `REFUND_NOT_SUPPORTED` | it has `refunds` |
| `FEE_NOT_SUPPORTED` | a payment has a `fee` |
| `PAYMENT_REMOVED`, `CHANGED` | see [the table above](#what-the-accounting-system-does) |

A held delivery is booked only when a person in the accounting system releases or accepts it; only a delivery with
other content replaces it. The billing system is told no more about it.

#### Credits, refunds and fees

The contract carries `credit_notes`, `applied_credits` (account credit that settles part of an invoice), `refunds` and
a payment's `fee`, so that none of them is dropped unseen. This page does not say yet how they are booked, so an
implementation stores a delivery that has one, whatever is in it, an amount of zero included, and answers `HELD` with
the reason above. It never books the invoice as
if the field were absent.

#### The opening date

The accounting system starts its books from balances as at the end of an opening date. An invoice billed on or before
it is paid by then when the payments dated on or before it add up to its `total`, whatever `closed` says: it is stored
and not booked, and answers `ACCEPTED`. Otherwise it was open then, and is already among the open invoices entered
with the opening balances. It is found there by number, total and currency, where that entry's open amount and the
payments dated on or before the opening date add up to the total, and later payments are booked against it: such a
delivery is `ACCEPTED`. Exactly one entry must fit: when none or more than one does, it is `HELD`,
`BEFORE_OPENING_UNMATCHED`. The contact's name does not choose between them.

#### Errors

| Status | Reason | When | What the caller does |
|---|---|---|---|
| `INVALID_ARGUMENT` | `BAD_REQUEST` | `ReceiveInvoice`: the request cannot be read, or its `invoice.id` breaks [its rule](#common-rules), absent included; any other broken rule of it is answered `HELD`. `UpsertContact`: a field breaks a rule; the trailer `magntre-field` has its name in the table, or one of them, unspecified which, when several do | fixes the request |
| `RESOURCE_EXHAUSTED` | | the request is over 1 MiB | sends a smaller one; an invoice that does not fit cannot be sent |

The trailer `magntre-refusal` holds the reason. No error carries a value of the request. After `ABORTED`,
`UNAVAILABLE`, `INTERNAL`, a deadline or no answer at all, sending the request again is safe. A caller waits longer
before each new try, and keeps the request until it is answered OK or refused with an error above.
