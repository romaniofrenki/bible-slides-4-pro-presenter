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

| Table | Before | After | Why |
|---|---|---|---|
| `rsc` | `LEV 14:55` → `LEV 14:56` | `LEV 14:55` → `LEV 14:55-56` | The Synodal's 14:55 holds the KJV's 14:55 and 14:56; the table paired it with 14:56 only, which left the KJV's 14:55 unpaired. |
| `rsc` | `NEH 7:67` → `NEH 7:67` | removed | The Synodal and the KJV number Nehemiah 7 alike, verse 68 included, but the two tables place verse 68 differently in the common numbering (`rsc` joins it to 67, `eng` keeps its number), which paired verses 67–69 wrongly. Both tables now leave the chapter as it is. |
| `rsc` | `NEH 7:68` → `NEH 7:67` | removed | As for NEH 7:67. |
| `rsc` | `NEH 7:69-73` → `NEH 7:68-72` | removed | As for NEH 7:67. |
| `rsc` | `PSA 84:0-14` → `PSA 85:0-14` | `PSA 84:0` → `PSA 85:1`; `PSA 84:1-14` → `PSA 85:1-14` | The bundled Synodal splits the title of its Psalm 84 over 84:0 and 84:1, and both are the KJV's title 85:0; the table paired 84:0 with nothing. |
| `rsc` | `PSA 86:0-1` → `PSA 87:0-1` | `PSA 86:1` → `PSA 87:0` | The Synodal's 86:1 is the title, the KJV's 87:0, which the table paired with nothing; the Synodal's 86:2 holds the KJV's 87:1 and 87:2, so 86:1 no longer shares 87:1. |
| `rsc` | `PSA 115:0` → `PSA 116:10` | `PSA 115:0` → nothing | Title only in the Synodal; the table paired it with the KJV's 116:10, which is the Synodal's 115:1. |
| `rsc` | `PSA 147:0` → `PSA 147:12` | `PSA 147:0` → nothing | Title only in the Synodal; the table paired it with the KJV's 147:12, which is the Synodal's 147:1. |
| `rsc` | `ISA 3:19` → `ISA 3:20` | `ISA 3:19` → `ISA 3:19-20` | The Synodal's 3:19 holds the KJV's 3:19 and 3:20; the table paired it with 3:20 only, which left the KJV's 3:19 unpaired. |
| `rsc` | `ISA 63:19` → `ISA 63:19` | removed | The Synodal and the KJV number Isaiah 63:19 to 64:12 alike, but the two tables split the common 63:19 differently (`eng` keeps the KJV's 64:1 at 64:1), which paired the KJV's 64:1 and 64:2 with the Synodal's 64:2. Both tables now leave these chapters as they are. |
| `rsc` | `ISA 64:1` → `ISA 63:19` | removed | As for ISA 63:19. |
| `rsc` | `ISA 64:2-12` → `ISA 64:1-11` | removed | As for ISA 63:19. |
| `rsc` | none | `ACT 19:40` → `ACT 19:40-41` | The Synodal's 19:40 holds the KJV's 19:40 and 19:41; the table didn't pair the KJV's 19:41. |
| `rsc` | `2CO 11:32` → `2CO 11:33` | `2CO 11:32` → `2CO 11:32-33` | The Synodal's 11:32 holds the KJV's 11:32 and 11:33; the table paired it with 11:33 only, which left the KJV's 11:32 unpaired. |
| `rsc` | none | `2CO 13:12` → `2CO 13:12-13`; `2CO 13:13` → `2CO 13:14` | The Synodal's 13:12 holds the KJV's 13:12 and 13:13, and its 13:13 is the KJV's 13:14; the table paired the verses by number. |
| `eng` | `NEH 7:69-73` → `NEH 7:68-72` | removed | As for `rsc` NEH 7:67. |
| `eng` | `ISA 64:2-12` → `ISA 64:1-11` | removed | As for `rsc` ISA 63:19. |
| `eng` | `1SA 20:42` → `1SA 21:1` | `1SA 20:42` → `1SA 20:42`, `1SA 21:1` | The KJV's 20:42 holds the common 20:42 and 21:1 (the Synodal's 20:42 and 20:43); the table paired it with 21:1 only, which left the Synodal's 20:42 unpaired. |
| `eng` | `PSA 51:0` → `PSA 51:2` | `PSA 51:0` → `PSA 51:1-2` | The KJV's title holds both verses of the common title, the Synodal's 50:1 and 50:2; the table paired it with the second only. |
| `eng` | `PSA 52:0` → `PSA 52:2` | `PSA 52:0` → `PSA 52:1-2` | The KJV's title holds both verses of the common title, the Synodal's 51:1 and 51:2; the table paired it with the second only. |
| `eng` | `PSA 54:0` → `PSA 54:2` | `PSA 54:0` → `PSA 54:1-2` | The KJV's title holds both verses of the common title, the Synodal's 53:1 and 53:2; the table paired it with the second only. |
| `eng` | `PSA 60:0` → `PSA 60:2` | `PSA 60:0` → `PSA 60:1-2` | The KJV's title holds both verses of the common title, the Synodal's 59:1 and 59:2; the table paired it with the second only. |
| `eng` | none | `PSA 66:0` → `PSA 66:1` | The KJV's title 66:0 is the start of the common 66:1 (the Synodal's 65:1 holds the title and the KJV's 66:1); the table paired it with nothing. |
