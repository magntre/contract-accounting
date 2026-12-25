# Magntre accounting contracts

The contracts that a Magntre accounting system offers to other plugins: what a plugin that calls it can rely on,
and what another accounting system has to do to take its place. It is in early development and has no release.

Each contract is a proto package of its own, so that someone can implement only one of them:

| Contract | Package | What it is for |
|---|---|---|
| [Bank lines](docs/plugins/bank.md) | `magntre.bank.v1` | a plugin that reads a bank account elsewhere hands its lines over |
| [Invoices](docs/plugins/invoices.md) | `magntre.invoices.v1` | a billing system hands over its contacts, issued invoices and their payments |
| [Payroll journal](docs/plugins/payroll.md) | `magntre.payroll.v1` | a payroll system hands over the totals of each pay run |

A contract is two things, which together are all that an implementation or a caller in any language gets: the
`.proto` files in [`proto/`](proto) and the [written behaviour](docs/plugins/README.md). There is no server,
client or generated code here. Calls are authorised by tokens of the
[platform core](https://github.com/magntre/core).
[`magntre/accounting`](https://github.com/magntre/accounting) is one implementation.

## Depending on it

Copy the folders `proto/` and `docs/plugins/` at one commit into your repository, record the commit beside the
copy, and generate code from your copy with the tools of your language. Do not edit the copy. To move to a
later commit, copy both folders again, and first read what changed in the written behaviour.

## Versions

From release 0.1, changes within a major version only add: messages, methods and fields with new numbers, and a
number is never reused. Before 1.0 the second number is the major version, so 0.2 may break what 0.1 did and
0.1.1 may not. Before release 0.1 the contracts can change in any way.

What a caller can observe is part of a contract, not only the shape of the messages: which calls are refused and
with what reason, how a repeat is answered, defaults and ordering. A change that makes a request that worked
fail, or that gives a caller a new reason to handle, is not an addition.

Each release has notes that say what a caller has to do, written from
[the template](docs/releases/TEMPLATE.md). The notes of the next release are collected in
`docs/releases/next.md`.

`./dev breaking` compares the `.proto` files with `main` and with the last release. A break against `main`
passes only when the change adds a line starting with `- ` under `## Breaking changes` in those notes, where it
is reviewed with the change, and the added lines name each broken package in backticks, such as
`magntre.bank.v1`. A break against the last release needs the same of the lines that release did not have. The release
that carries it gets the version number [Versions](#versions) asks for, which the check does not judge. No tool
sees a break of the written behaviour, so the same line is added by hand.

## Development

You need Git and Docker with the Compose plugin. Every tool runs in a container through `./dev`:

    ./dev check            what the CI build runs: lint, format and checks of the text
    ./dev breaking         finds breaking changes; needs origin/main and the release tags to be fetched
    ./dev buf format -w    formats the .proto files

## License

[Apache License 2.0](LICENSE).
