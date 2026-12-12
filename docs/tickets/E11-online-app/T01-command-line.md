---
status: in-progress
depends_on: [E10-T04, E10-T07]
---

# E11-T01: Online translations in the command-line tool

`slides-cli make` takes an online translation's ID wherever it takes a bundled one, fetches the text, and ends the presentation with the copyright slide; `slides-cli online` lists the key's translations.

Covers: SRC-11

## Acceptance

- [ ] `<service>:<id>` resolves through `OnlineProviders.all` before `isPath`, as the [design](../../designs/online-sources.md#the-command-line) says, for `--translation`, `--translation2` and `--typed-in`; the key from `EnvironmentKeyStore` over the command's environment; the transport from `CommandEnvironment` (a fake in tests).
- [ ] `make` is async, calls `Job.withText` before building and appends `attributionGroup()`; the report lists the copyright group.
- [ ] `slides-cli online` prints ID, abbreviation, language and name, one per line, for each provider.
- [ ] No key, a bad key, offline, not available and rate limited each end the run with their sentence (the CLI's `set YOUVERSION_API_KEY`) and the unknown translation's exit code. Tests over `FakeTransport` and the made-up Bible, in-process; none reaches the network.
- [ ] `docs/system/cli.md` describes the IDs, `online`, the key's variables and the copyright slide.

## Sub-tickets

- [ ] Resolving online IDs, async `make`, `withText`, the copyright slide.
- [ ] `slides-cli online`; the failures; the docs.

## Notes
