---
status: needs-user
depends_on: [E04-T04]
---

# E01-T05: The fit check on the Mac mini

Repeat the S2 fit check on the church's Mac mini, where the slides are rendered, to see that text wraps there as it does on the MacBook.

Covers: — (the open part of the S2 gate)

## Acceptance

- [ ] On the Mac mini, the fit check over the three reference presentations reports 19 split points and 0 mismatches, as on the MacBook.
- [ ] The Mac mini's macOS and ProPresenter versions are written into the [scope's open question](../../product/scope.md#open-questions), and Helvetica Neue and `Basic theme` are confirmed to be there.

## Sub-tickets

- [ ] Copy the folder `local/out/for-user/fit-check/` to the Mac mini. It holds the `slides-cli` tool, the oracle files, this Mac's own result (`expected.txt`) and a `README.md` with the exact commands. `Scripts/make-user-folders.sh` writes it.
- [ ] Run the fit check as the `README` says and keep the output.
- [ ] Note the macOS version (` ▸ About This Mac`) and the ProPresenter version (`ProPresenter ▸ About ProPresenter`).
- [ ] If any point mismatches: send the output. The fallback is to measure verse numbers at full size, which splits early on 4 of the 19 points and never cuts text off ([round 2](../../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)).

## Notes

- The oracle files hold KJ21 text. Delete the folder from the Mac mini afterwards, and never commit it.
- Until this is done, the app treats an exact fit as best effort: it measures with a 2 pt width margin and flags slides that fit only just.
