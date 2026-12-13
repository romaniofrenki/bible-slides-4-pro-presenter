---
status: done
pr: 77
depends_on: [E10-T09]
---

# E10-T10: The contract takes a listing given as an answer

`ProviderContract` passes a provider whose listing is an `OnlineCall.answer` (no request), as the interface allows, so the swap test (E10-T05) can add such a provider by its own files only.

Covers: — (SRC-12)

## Acceptance

- [x] The contract's two-pages check applies only to a listing sent as requests: one request (the first page only) still fails; none (an answer) passes when every translation is listed.
- [x] The existing contract tests pass, the first-page-only slip among them.

## Sub-tickets

- [x] The check; the system doc.

## Notes

- Found by E10-T05: its keyless provider with a fixed listing failed only this check (`transport.requests.count < 2`).
