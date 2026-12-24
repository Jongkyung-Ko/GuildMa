# Independent visual QA — castle mine, mana workshop, guild mana count

Reviewer: independent session (did not implement this feature). Judged only by opening the full-screen PNG files. Landscape sizes only: 844×390 and 1366×768.

**Verdict: PASS**

## Checklist

1. **Castle map labels — PASS.** On the occupied maps, `마석가공소` sits on a southeast castle building and `광산 입구` sits on the bottom-right rock pile. Both labels are readable and stay on the map. Confirmed on `castle_town_844x390.png`, `castle_town_1366x768.png`, `castle_town_elf_1366x768.png`, and `castle_town_orc_1366x768.png`.
2. **Mine facility — PASS.** `mine_844x390.png` and `mine_1366x768.png` show the mine panel, owned mana-stone count (`마석 13`), the timer-mining blurb (no separate battle), member rows, and `복귀` / `광산 배치` buttons. Rows and buttons stay readable. The 844 list shows a usable overflow down to `람다 탱커` with the last row intact. Scrolled captures `mine_scrolled_844x390.png` and `mine_scrolled_1366x768.png` show the remaining members through `니아 마법사` with assign buttons fully visible.
3. **Workshop crafts and drink controls — PASS.** First workshop captures show `등급상승물약`, `천상의 검`, `레드 스탬프`, and `소환의 방패` with readable costs and `제작` buttons. The 1366 first capture also peeks the next row, which is overflow. Scrolled captures `workshop_scrolled_844x390.png` and `workshop_scrolled_1366x768.png` show `소환의 방패`, `매혹의 망토`, and `광폭의 반지`, plus the grade-potion drink block (`등급상승물약 마시기`, target dropdown, `마시기`). All six crafts are reachable. Text does not overlap; buttons are not clipped.
4. **Guild-menu mana count — PASS.** `guild_mana_844x390.png` and `guild_mana_1366x768.png` show the top-bar gold amount (`5,000`) and, immediately next to it, the blue mana-stone chip with quantity `13`.

## Defects

None.

## Captures opened

- `docs/reviews/castle-mine/captures/castle_town_844x390.png`
- `docs/reviews/castle-mine/captures/castle_town_1366x768.png`
- `docs/reviews/castle-mine/captures/castle_town_elf_1366x768.png`
- `docs/reviews/castle-mine/captures/castle_town_orc_1366x768.png`
- `docs/reviews/castle-mine/captures/mine_844x390.png`
- `docs/reviews/castle-mine/captures/mine_1366x768.png`
- `docs/reviews/castle-mine/captures/mine_scrolled_844x390.png`
- `docs/reviews/castle-mine/captures/mine_scrolled_1366x768.png`
- `docs/reviews/castle-mine/captures/workshop_844x390.png`
- `docs/reviews/castle-mine/captures/workshop_1366x768.png`
- `docs/reviews/castle-mine/captures/workshop_scrolled_844x390.png`
- `docs/reviews/castle-mine/captures/workshop_scrolled_1366x768.png`
- `docs/reviews/castle-mine/captures/guild_mana_844x390.png`
- `docs/reviews/castle-mine/captures/guild_mana_1366x768.png`
