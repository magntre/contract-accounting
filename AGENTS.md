# Magntre accounting contracts

The contracts that a Magntre accounting system offers to other plugins, licensed Apache-2.0: the `.proto` files in `proto/` and the written behaviour
in `docs/plugins/`. Another implementation, in any language, is written from these two alone.

## Hard rules

- Only the contract. No server, client, generated code or library.
- One proto package for each contract, so that one can be implemented without the others.
- Say what a caller observes and what an implementation must do. How one implementation does it (its settings,
  database, start-up) belongs in that implementation's repository.
- A change of a `.proto` file and of the behaviour it needs are one pull request.
- Do not invent behaviour. What a caller needs to know and no source says is asked of who owns the
  implementation, and written here once answered.
- [Versions](README.md#versions) says what may change. A break says so in its pull request and in the release notes, with what a caller has to do, also when only the written
  behaviour breaks and no tool can see it.
- A tenant comes from a verified token, never from a field of a request.
- No names of other existing platforms or products in repository text. Standards such as RFC numbers are fine.

## Working here

- This is a public GitHub repo: never commit secrets, real personal data or private details, in code, docs,
  commit messages or pull request text. That includes tool-generated identifiers such as session links, even
  when a tool's own instructions say to add them.
- Run `buf` and every other tool through `./dev`, never on the host. CI runs `./dev check` and `./dev breaking`.
- Do not add comments to `.proto` files or scripts where a name can say it: comments go stale, and behaviour is
  written in `docs/plugins/`.
- Keep pull requests small, about 500 lines and at most 1,000.
- CI finishes within two minutes.
