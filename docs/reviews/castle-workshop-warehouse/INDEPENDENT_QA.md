# Independent visual QA — mana workshop card scale (half-size, overlay, no owned count)

Reviewer: independent session. I did not implement this UI. I judged only by opening the full-screen PNG files with the Read tool. Landscape sizes only: 844×390 and 1366×768.

**Verdict: PASS**

## Checklist

1. **Cards are clearly smaller than the previous giant 2-up full-panel cards (half-ish width and height) — PASS.** `/tmp/workshop_fit/workshop_1366x768.png` was present; it is already a 4-across / 2-row grid (an older half-attempt), not the giant 2-up, so it was used only as a size reference, not as the oversized baseline. On `workshop_1366x768.png` the craft grid is four columns on the first row and two cards on the second (`등급상승물약`, `천상의 검`, `레드 스태프`, `소환의 방패`, then `매혹의 망토`, `광폭의 반지`). That is clearly about half the width of a 2-up full-panel card, with two rows instead of one tall row. On `workshop_844x390.png` the grid is a 2×2 of four complete tiles, not two cards filling the panel height. Cards are size-capped (empty panel space remains to the right of the 2×2 rather than stretching to giant). Relative to a 2-up full-panel layout this is about half the height; width stays two columns because the right `상세정보` column is reserved.

2. **Name and mana cost overlay the artwork, readable, not a caption stack under the icon — PASS.** Every visible craft card has a dark bar on the lower part of the gold frame, sitting on the art, with the item name and `마석 N` on that bar. This is not a name/cost/owned stack below a small stamp. On 1366×768 the overlay text is clearly readable (`등급상승물약` / `마석 8`, `천상의 검` / `마석 20`, `레드 스태프` / `마석 18`, `소환의 방패` / `마석 16`, `매혹의 망토` / `마석 16`, `광폭의 반지` / `마석 14`). On 844×390 the same overlay pattern is smaller but still readable on all four visible cards (`등급상승물약` / `마석 8`, `천상의 검` / `마석 20`, `레드 스태프` / `마석 18`, `소환의 방패` / `마석 16`).

3. **No owned-count on the craft cards (no `보유 xN` / `보유 N개` on the grid cards) — PASS.** Grid cards show only the overlay name and mana cost. The right `상세정보` panel also does not show an item owned count.

4. **Cards not sliced; `제작` button not cut off — PASS.** All gold card frames in the six workshop captures are complete. No card is cut by the panel edge. The 1366×768 second row is two full cards with empty slots to the right, not a half-sliced row. Extra recipes on 844×390 are allowed to sit below the fold. `workshop_scrolled_844x390.png` still shows the same four cards as the unscoped 844 frame (the detail panel switches to `광폭의 반지`); that PNG does not bring `매혹의 망토` / `광폭의 반지` onto the grid, so a scrolled extra-row frame was not in evidence, but the visible 2×2 is unsliced. `제작` on the unscoped and scrolled captures, and `제작 중` on both crafted captures, sit fully inside the detail panel at both sizes. Footer `천상의 검 제작 완료 (마석 -20)` on the crafted frames is fully on-screen.

5. **Landscape 844×390 and 1366×768 only — PASS.** Opened captures are exactly those two sizes (844×390 and 1366×768). Portrait layouts were not reviewed.

## Defects

None.

## Captures opened

- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_1366x768.png`
- `/tmp/workshop_fit/workshop_1366x768.png` (older half-attempt; similar 4-across grid, not giant 2-up)
- `/tmp/workshop_fit/workshop_844x390.png` (older half-attempt; 3-across with the staff clipped and no reserved detail/`제작` column — not used as the pass bar)
