---
date: 2026-12-07
area: tech
status: accepted
---

# 0004: Code is abstract, modular, simple, reusable and of high quality

## Context

The user set the values that every architectural and code question in this project is judged by. Several of the app's parts could be reused elsewhere or replaced later: the reference parser, verse sources, the fit check and the `.pro` writer.

## Decision

Every design and every change is checked against these values, in this order when they conflict:

1. **Abstract:** each module hides its complexity behind a small, stable interface (a deep module), so callers depend on what it does, not on how. Protocols sit at the seams that are meant to vary: verse sources, measurers, output writers.
2. **Modular:** modules have one job each and depend in one direction. They are wired together in one place, and can be replaced or tested alone.
3. **Simple:** the least code and the fewest concepts that do the job. There are no layers that only pass calls through, and no abstraction without a second use or a real seam.
4. **Reusable:** the core has no UI and no app state, so the command-line tool, the app and any later web page share it unchanged.
5. **Quality:** typed models, pure functions where possible, tests written first for logic, and every bug fixed with a test.

"Abstract" never means more layers. An abstraction earns its place by making the caller simpler.

Architectural sessions use the matching skills:
- brainstorming, before choosing an approach;
- codebase design (deep modules), for module boundaries;
- domain modeling, for terms and decisions;
- grilling, to stress-test a plan;
- TDD, when building.

## Rejected

- **Speed over structure for a side project.** The app will grow through many optional modes (SPL-1 to SPL-7, TH-3), and without clear seams every new mode would touch everything.
- **Abstraction everywhere up front.** It conflicts with simplicity. Seams are added only where variation is known or planned.
