# Tickets

The board: epics in build order, with the status of each. The rules for epics and tickets are in the [docs rules](../README.md#tickets). The phases they come from are in the [roadmap](../designs/README.md#roadmap).

| Epic | Phase | Status | Tickets done |
|---|---|---|---|
| [E01: Spikes](E01-spikes/README.md) | 0 | done | 4 / 6, and 2 `needs-user` |
| [E02: Format: theme in, presentation out](E02-format/README.md) | 1 | done | 3 / 3 |
| [E03: Bible: references and verse text](E03-bible/README.md) | 1 | done | 4 / 4 |
| [E04: Slides and the command line](E04-slides-cli/README.md) | 1 | done | 4 / 5, and 1 `needs-user` |
| [E05: Two languages](E05-two-languages/README.md) | 2 | done | 5 / 6, and 1 `needs-user` |
| [E06: The app](E06-app/README.md) | 2 | done | 6 / 7, and 1 `needs-user` |
| [E07: Control](E07-control/README.md) | 3 | done | 8 / 8 |
| [E08: Extras](E08-extras/README.md) | 4 | done | 4 / 5, and 1 `needs-user` |
| [E09: Hand-test notes](E09-hand-test-notes/README.md) | 5 | done | 5 / 5 |
| [E10: Online sources: the seam and YouVersion](E10-online-seam/README.md) | 6 | done | 11 / 11 |
| [E11: Online sources in the tool and the app](E11-online-app/README.md) | 6 | needs-user | 6 / 7 |
| [E12: After the first version](E12-after-v1/README.md) | — | in-progress | 2 / 2 |
| [E13: The new look](E13-new-look/README.md) | — | in-progress | 0 / 7 |

E02 and E03 don't depend on each other and may run side by side. A ticket's file is written when its epic is reached; until then the epic's table holds its goal and the scope IDs it covers. Every `now` row of the [scope](../product/scope.md) is covered by exactly one ticket. A scope row that is built in steps (for example SPL-2, first for one language, then for two) is covered by the ticket that builds its first complete version; later tickets that extend it say so in their goal.
