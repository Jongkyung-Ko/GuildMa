# Independent visual QA — workshop craft cards at ~80% previous size

Reviewer: independent session. I did not implement this UI. I judged only by opening the full-screen PNG files listed below with the Read tool (vision). Landscape sizes only: 844×390 and 1366×768. Portrait was not reviewed.

Previous-size reference (size only, not a defect source): `/opt/cursor/artifacts/workshop_mockup_icons_1366x768.png` and `/opt/cursor/artifacts/workshop_mockup_icons_844x390.png`.

**Verdict: PASS**

Defects: None

## Checklist

1. **Cards are clearly smaller than the previous full 4×2 / 2×2 fill (about 80% width and height); empty panel space around them is expected — PASS.**
   - Side-by-side with the previous mockup-icon captures, every craft tile is distinctly smaller in both width and height — not the same tight fill.
   - **1366×768** (`workshop_1366x768.png`, scrolled, crafted): previous 4-column × 2-row tiles spanned nearly the full craft-panel width and most of its height. Current tiles sit as a compact 4+2 cluster with a large empty dark field below the second row and extra margin above the first row (under the instruction line). Second-row empty cells to the right of `광폭의 반지` remain empty panel, not stretched tiles.
   - **844×390** (`workshop_844x390.png`, scrolled, crafted): previous 2×2 tiles filled the craft area down to the panel foot. Current 2×2 tiles are smaller; left/right gutter around the grid is wider, and a third-row peek (`매혹의 망토`, `광폭의 반지`) appears at the scroll fold because the first two rows no longer consume the full panel height. That peek is expected with the size reduction.

2. **Painted mockup icons still match each recipe; not generic swords — PASS.**
   - All six recipes keep the same distinct painted illustrations as the previous-size reference:
     - **등급상승물약**: round amber potion with gem cork on a warm brown/gold field.
     - **천상의 검**: winged gold-blue sword with sparkles.
     - **레드 스태프**: gold staff with a flaming ruby head on purple.
     - **소환의 방패**: winged crest shield on gold-brown (painted, not pixel).
     - **매혹의 망토**: blue crystal in a gold setting.
     - **광폭의 반지**: ornate silver ring with a large blue gem.
   - 844×390 2×2 shows potion, sword, staff, shield. The cloak and ring paintings appear in the third-row peek and in the 844 scrolled **상세정보** hero (ring). 1366×768 shows all six in the grid. None are a repeated steel sword.

3. **Name + 마석 overlay readable on the art; no 보유 on craft cards — PASS.**
   - Each craft tile uses a dark bar on the lower part of the painting with name and `마석 N`. Readable values: `등급상승물약` / `마석 8`, `천상의 검` / `마석 20`, `레드 스태프` / `마석 18`, `소환의 방패` / `마석 16`, `매혹의 망토` / `마석 16`, `광폭의 반지` / `마석 14`.
   - No craft-grid card shows `보유 xN` or `보유 N개`. `보유 마석` in the panel header is the mana-stone purse, not an owned-count on the tile.

4. **`제작` / `제작 중` fully on screen at both sizes; on-screen gold frames complete (844 next-row peek allowed) — PASS.**
   - **제작** is fully inside the detail panel on unscoped and scrolled frames at both sizes. **제작 중** is fully inside the detail panel on both crafted frames.
   - 1366×768: all six visible gold craft-card frames are complete (no clipped tile).
   - 844×390: the 2×2 gold frames that are meant to be fully on-screen are complete. The third-row peek at the scroll fold is cut by the panel foot, which is allowed.
   - Craft toast (`천상의 검` + winged-sword painting) and footer `천상의 검 제작 완료 (마석 -20)` are fully on screen at both sizes.

5. **Landscape 844×390 and 1366×768 only — PASS.**
   - Opened captures are exactly those two sizes. Portrait was not in the set and was not judged.

## Defects

None.

## Notes (not defects)

- Extra recipes on 844×390 sit below the fold as a peek, not as a fully revealed 2×2 of cloak/ring. `workshop_scrolled_844x390.png` still shows the first four full cards plus that peek; the ring painting is confirmed in **상세정보**.
- After craft, `workshop_crafted_1366x768.png` has **보유 마석 0**. The **레드 스태프** tile reads darker than its neighbors (unaffordable dim). The painting is still the flaming-ruby staff.

## Captures opened

- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_1366x768.png`

Size reference only:

- `/opt/cursor/artifacts/workshop_mockup_icons_1366x768.png`
- `/opt/cursor/artifacts/workshop_mockup_icons_844x390.png`
