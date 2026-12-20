# Independent visual QA — occupying-guild portraits

**Scope:** World-map guild info member portraits  
**Sizes:** 844×390 + 1366×768 (landscape only)

## Verdict: PASS

## Defects

None.

## Notes

Judged only from the full-screen PNGs listed below. No game run, no code edits, no recapture, and no automated script treated as visual PASS.

Opened every listed capture under `docs/reviews/occupying-guilds/captures/`:

- `guild_info_eldria_844x390.png`
- `guild_info_eldria_1366x768.png`
- `guild_info_eldria_roster_844x390.png`
- `guild_info_eldria_roster_1366x768.png`
- `guild_info_icecrown_844x390.png`
- `guild_info_icecrown_1366x768.png`
- `guild_info_icecrown_roster_844x390.png`
- `guild_info_icecrown_roster_1366x768.png`
- `guild_info_abysscal_844x390.png`
- `guild_info_abysscal_1366x768.png`
- `guild_info_abysscal_roster_844x390.png`
- `guild_info_abysscal_roster_1366x768.png`

All twelve files were readable at the required sizes.

Visible member cards no longer share one identical job portrait. Within each screen, faces, hair, age, and gender differ enough to tell members apart. Eldria, Icecrown, and Abysscal each show a mixed roster of illustrated busts rather than a repeated face. Same-job armor is consistent, which is expected and does not make the faces look like the same person.

On the first-page captures, the selected member detail portrait matches that member’s card: Eldria 드반, Icecrown 스벤, Abysscal 말록. Roster pages keep that same selected member in the detail panel while later cards are shown; that is consistent with selection, not a mismatch.

Portraits are readable at card size. Faces are visible, not blank, not the old pixel job icon, and not covered by UI. No readable text, logos, or watermarks are baked into the portraits.

Names, jobs, levels, and CP stay readable and sit below the portraits. Cards stay aligned in two rows. 닫기 remains visible. The detail panel remains usable (stats, equipment, skills, and skill animation preview).

Non-blocking:

- At 844×390 the illustrated portraits are smaller and slightly softer than at 1366×768. Faces remain distinguishable, and the layout still holds.
- Icecrown tanks share fur-collared armor; Abysscal members share a darker palette. Guild/job styling does not collapse the visible faces into one repeated person.
- Roster screens still show the previously selected member in the detail panel even when that card has scrolled out of the visible grid.
