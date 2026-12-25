# Contributing

Thank you for your interest in the Magntre accounting contracts. It is in early development, so much is still moving.

## Before you start

- Questions and reports of anything unclear or wrong are welcome as
  [issues](https://github.com/magntre/contract-accounting/issues).
- Open an issue before changing what the contract says: implementations and callers depend on it.
- Report a vulnerability privately, as [SECURITY.md](SECURITY.md) describes.
- Check that the change belongs here. A change to how one server works belongs in that server's repository.

## Development

You need Git and Docker with the Compose plugin. Every tool runs in a container through `./dev`, and
CI runs `./dev check` and `./dev breaking`.

## Pull requests

- Keep them small, one change at a time, and follow the rules in [AGENTS.md](AGENTS.md).
- Say what a caller has to do because of the change, and if it breaks anything.
- Sign off each commit with `git commit -s`, which certifies the
  [Developer Certificate of Origin](https://developercertificate.org/).
- Never include secrets, real personal data or private details.
- CI must pass.

Contributions are licensed under the [Apache License 2.0](LICENSE), as section 5 of the license describes.
