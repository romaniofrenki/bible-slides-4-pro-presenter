# Docs

This page has the map of the docs and the rules for writing them. Start with [product/overview.md](product/overview.md).

## Map

Every doc has one home, chosen by its lifecycle.

| Where | Holds | Lifecycle |
|---|---|---|
| `product/` | **The app and its scope:**<br>- [overview](product/overview.md): the problem, the users, the environment, constraints, platform<br>- [scope](product/scope.md): every requirement, its ID and its scope | Edited in place; always the current intent |
| `system/` | How the built app works | Edited in the same change as the code; empty until code exists |
| `designs/` | How unbuilt parts will work. [designs/README.md](designs/README.md) has the build order | Deleted once built (after asking the user) |
| `decisions/` | Choices that bind more than one design: platform, stack, file formats, process | Written once; afterwards only the status changes |
| `research/` | Dated findings: observations, file analysis, external sources | Never rewritten; only corrected |
| `tickets/` | The work, broken down like a Jira board: epics and their tickets. [tickets/README.md](tickets/README.md) is the board | Status changes as work moves; done tickets stay as history |
| [backlog.md](backlog.md) | Loose ideas that aren't requirements yet | Cleaned up from time to time |
| `archive/` | Frozen material | Read-only; skipped unless asked |

The app's design system (UI tokens, components, the rules for words and layout) is [DESIGN.md](../DESIGN.md) at the repo root, updated in the same change as the screens.

Code that isn't the app lives outside `docs/`. `spikes/` holds throwaway research code; it is not the product and has no tests.

## Where a piece of knowledge goes

- **What the app must do:** one row in [scope](product/scope.md), with an ID, and nowhere else. Designs and system docs refer to it by ID (`SPL-2`).
- **What the app is for, who uses it, where it runs** (Mac mini, ProPresenter version, theme, translations): [overview](product/overview.md).
- **How it will work:** a design. **How it works:** a `system/` doc, written as one description of the present, not a history.
- **Why:**
  - If the choice binds only one design or system doc, it goes in that doc's `## Decisions` table.
  - If it binds more, it becomes a record in `decisions/`.
- **Open question:**
  - If it blocks one design, it goes in that design's `## Open questions`.
  - If it is about the scope, it goes in the scope's `## Open questions`.
  - Each question is listed once.
- **A loose idea:** a sticky in [backlog.md](backlog.md). Once the user accepts it, it becomes a row in the scope.
- **A piece of work to do:** a ticket in `tickets/`, under its epic. It points to scope IDs and its design; it never repeats them.
- **Never in the repo:**
  - handoffs, agent briefs, implementation plans, review outputs. These working files go in the gitignored `local/` folder at the repo root
  - Bible text under copyright
  - copies of ProPresenter's preference files (they hold passwords in plain text)
  - screen recordings

## Scope

[product/scope.md](product/scope.md) is the single list of requirements.

- **One requirement per row:** `ID | requirement | from | scope | where`.
- **ID:** an area prefix plus a number, never reused. The prefixes are in the table below.
- **from:**
  - `user`: the user asked for it
  - `observed`: seen in the user's current workflow
  - `research`: comes out of research
  - `assumption`: an assumption the user hasn't confirmed
- **scope:** `now`, `later`, `never`, or `open` while the user hasn't decided. A suggestion is written as `open → now`.
- **where:**
  - the design that covers the row;
  - once it is built, the `system/` doc instead.
- **Only the user changes a scope value.**
- A dropped requirement keeps its row with `never`, so that its ID isn't reused.

| Prefix | Area | Tag |
|---|---|---|
| `IN` | Pasting and parsing references | `#input` |
| `SRC` | Verse text, translations, numbering | `#verses` |
| `SPL` | Splitting verses into slides | `#slides` |
| `OUT` | The generated presentation | `#output` |
| `TH` | Themes and text-box mapping | `#themes` |
| `PRV` | Review and preview in the app | `#app` |
| `PL` | Platform and operation | `#app` |

## Designs

- **File:** `designs/<topic>.md`, no date. Each design has:
  - a one-line goal under the H1;
  - the rows of the scope it covers, by ID;
  - `## Design`, then `## Decisions` (a table: what, why) and `## Open questions`.
- **First version:** a design ships a simple version first. It lists the known edge cases, and says which later row fixes each one.
- **Order:** [designs/README.md](designs/README.md) holds the build order, as phases with requirement IDs.
- **When it's built:**
  - Fully built: write or update the `system/` doc in the same change, then delete the design after asking the user.
  - Partly built: `system/` describes the built part, and the design keeps only the open part.
- **A design never repeats a requirement.** It points to the requirement's ID instead.

## Decision records

- **File:** `decisions/NNNN-<slug>.md`, a four-digit number that is never reused.
- **Body:** `# NNNN: <the decision in one line>`, then `## Context`, `## Decision`, `## Rejected`.
- **Status:** a new record is `proposed`. It becomes `accepted` only when the user says so.
- **Changes:** an accepted record is never rewritten. A change of mind is a new record; the old one gets `status: superseded` and `superseded_by`.

## Tickets

The work is broken down like a Jira board: the roadmap's phases ([designs/README.md](designs/README.md)) become **epics**, and each epic becomes **tickets**.

```
tickets/
  README.md             the board: epics in build order, with the status of each
  E01-<slug>/
    README.md           the epic
    T01-<slug>.md       a ticket
```

- **Epic** (`E01-<slug>/README.md`): `# E01: <name>`, a one-line goal, the phase it comes from, the designs it builds, its tickets with their status, and its exit gate: what must pass before the next epic starts.
- **Ticket** (`T01-<slug>.md`): `# E01-T01: <title>`, then:
  - a one-line goal, and `Covers:` with its scope IDs;
  - `## Acceptance`: a checklist that a test or a person can check;
  - `## Sub-tickets`: a checklist of pieces, each small enough for one agent;
  - `## Notes`: decisions taken while building it, and anything left untested.
- **Size:** one ticket is one branch and one pull request.
- **IDs:** `E01-T03`, never reused. A dropped ticket stays with status `parked` and a note saying why.
- **`needs-user`:** the ticket waits for something only the user can do, such as an import test in ProPresenter or a check on the Mac mini. It lists the exact steps.
- **What a ticket never holds:** step-by-step plans, review outputs or agent briefs. Those go in `local/`, the gitignored folder at the repo root. A ticket never repeats a requirement or a design either; it points to them.

## Research

- **File:** `research/YYYY-MM-DD-<topic>.md`.
- **Kinds:**
  - `evidence`: something we observed ourselves, on the user's machine, files or recording;
  - `literature`: from external sources, linked.
- **Changes:** never rewritten; only corrections later.
- **Evidence comes from copies.** We never work on ProPresenter's own files.
- **Confidence:** each finding says how sure it is (`confirmed`, `likely`, `unverified`).

## Frontmatter

Use frontmatter only where a field tells something the folder and git don't. There is no `title` (the H1 is the title), no "last updated", and none at all in `README.md` files.

| Folder | Field | Required | Values |
|---|---|---|---|
| `decisions/` | `date` | yes | `YYYY-MM-DD` |
| `decisions/` | `area` | yes | `product` · `tech` · `process` |
| `decisions/` | `status` | yes | `proposed` · `accepted` · `superseded` |
| `decisions/` | `superseded_by` | when superseded | decision number |
| `research/` | `date` | yes | `YYYY-MM-DD` |
| `research/` | `kind` | yes | `evidence` · `literature` |
| `tickets/` | `status` | yes | `todo` · `in-progress` · `in-review` · `done` · `parked` · `needs-user` |
| `tickets/` | `depends_on` | when it has any | list of ticket IDs |
| `tickets/` | `pr` | once opened | PR number |

## Backlog stickies

A sticky is a `##` heading with one tag from the prefix table, then the date it was added, then at most three lines. Anything longer becomes a scope row or a design.

```markdown
## Import songs too #output
Added 2026-12-07. One line on what and why.
```

## Archive

- **Moving something in:** move it into `archive/` and put a callout under its H1 saying when and why. A whole folder can get one `README.md` with the callout instead.
- **Links:** archived docs are never edited, never treated as current, and nothing outside `archive/` links into them.

```markdown
> [!WARNING] Archived 2026-12-07
> Why it's frozen and what replaces it.
```

## Writing

- **Links:** markdown links with relative paths, never wikilinks.
- **Diagrams:** Mermaid.
- **Files:** lowercase kebab-case, in English. Images go in `assets/` next to the doc.
- **Moving or renaming a doc:** fix every link to it, and the `@` imports in `CLAUDE.md` files.
- **Style:** short and concrete, with exact ProPresenter labels in backticks (`Break on New Verse`).
