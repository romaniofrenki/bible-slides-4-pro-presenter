---
date: 2026-12-07
area: product
status: accepted
---

# 0002: The app builds the slides itself, as a finished .pro file

## Context

ProPresenter can't build the slides for us:

- **The local network API** can read libraries and presentations and change playlists. It cannot create, import or edit a presentation ([API](../research/2026-12-07-propresenter-api.md)).
- **Text or PowerPoint import** loses the theme, the groups and the colors.
- **A `.pro` file** can carry all of it ([format](../research/2026-12-07-pro-file-format.md)).

## Decision

- **The app writes the presentation itself:** one complete `.pro` file with slides, groups, colors and labels already final.
- **Not decided here:** how that file gets into a library or playlist. The options are in [presentation output, Delivery](../designs/presentation-output.md#delivery-to-propresenter).

## Rejected

- **Slides built by ProPresenter through its API.** The API has no call that creates or edits presentations.
- **Text or PowerPoint import.** It loses the theme, the groups and the colors.
