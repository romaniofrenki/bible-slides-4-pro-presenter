---
status: in-progress
depends_on: [E10-T04, E10-T07]
---

# E11-T01: Online translations in the command-line tool

`slides-cli make` takes an online translation's ID wherever it takes a bundled one, fetches the text, and ends the presentation with the copyright slide; `slides-cli online` lists the key's translations.

Covers: SRC-11

## Acceptance

- [x] `<service>:<id>` resolves through `OnlineProviders.all` before `isPath`, as the [design](../../designs/online-sources.md#the-command-line) says, for `--translation`, `--translation2` and `--typed-in`; the key from `EnvironmentKeyStore` over the command's environment; the transport from `CommandEnvironment` (a fake in tests).
- [x] `make` is async, calls `Job.withText` before building and appends `attributionGroup()`; the report lists the copyright group.
- [x] `slides-cli online` prints ID, abbreviation, language and name, one per line, for each provider.
- [x] No key, a bad key, offline, not available and rate limited each end the run with their sentence (the CLI's `set YOUVERSION_API_KEY`) and the unknown translation's exit code. Tests over `FakeTransport` and the made-up Bible, in-process; none reaches the network.
- [x] `docs/system/cli.md` describes the IDs, `online`, the key's variables and the copyright slide.

## Sub-tickets

- [x] Resolving online IDs, async `make`, `withText`, the copyright slide.
- [x] `slides-cli online`; the failures; the docs.

## Notes

- Child processes (`BinaryTests`) never reach the network: no test gives the binary an online ID, and its environment has no `*_API_KEY` or `*_API` variable. No env switch was added.
- `YouVersionFixture` moved from `OnlineSourcesTests` to `TestSupport` so the CLI's in-process tests serve the made-up Bible in YouVersion's shapes. The failure tests fail the index call (which `load` makes whichever way it finds the listing) and answer `/v1/bibles/99` with 403, so they hold once E10-T09's details call lands.
