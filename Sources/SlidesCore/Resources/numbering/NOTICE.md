# The numbering tables: origin and licence

`rsc.json` and `eng.json` are derived from the versification mappings of
[nida-institute/versification](https://github.com/nida-institute/versification),
commit `519af776ab65d89a51e37f750779250f940459ef` (files `versification-mappings/standard-mappings/rsc.json` and `eng.json`),
by the Copenhagen Alliance Versification Working Group
(rsc: Peter Kirk, corrected by Matjaž Črnivec; eng: Reinier de Blois and Neil Rees).

They are licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/),
the licence of the original data. Credit: Copenhagen Alliance Versification Working Group,
nida-institute/versification.

**The data was changed.** It was converted to our shape (one pair per entry, each with a list of
targets), the pairs of the deuterocanonical books were dropped, `maxVerses` was left out (verse
counts come from each translation's own data), and the pairs below were corrected so that they
pair the two bundled translations (the Synodal in `rsc`, the King James Version in `eng`) right.
How the files were built: `docs/system/numbering.md`; the script is
`spikes/numbering/build_numbering_tables.py`.

## Corrections

None.
