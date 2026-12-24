# Independent visual QA — mana workshop icon scale

Reviewer: independent session. I did not implement this UI. I judged only by opening the full-screen PNG files with the Read tool. Landscape sizes only: 844×390 and 1366×768.

**Verdict: PASS**

## Checklist

1. **Workshop icons are several times larger than the old tiny icons, and fill the cards — PASS.** `/tmp/workshop_before_844.png` and `/tmp/workshop_before_1366.png` were present. On the old 844×390 layout, each column held three stacked rows and each item icon sat as a small stamp in a wide empty band. On the old 1366×768 layout, six cards sat in a 3×2 grid and each icon was a small framed stamp above the name. On the new `workshop_844x390.png` and `workshop_1366x768.png` captures, the grid shows two large cards and the item art fills the gold inner frame. The potion and sword are clearly several times larger than the old stamps.

2. **Visible workshop cards are complete — PASS.** On both unscoped workshop captures, each visible card shows a full icon, a readable name (`등급상승물약`, `천상의 검`), a mana cost (`마석 8`, `마석 20`), and an owned count (`보유 x1`). None of those lines are cut by the card edge or the panel edge.

3. **No awkward empty band, partial next row, or card sliced by the panel — PASS.** Each workshop frame shows one complete row. There is no half-cut second row under the cards, and no card is sliced by the left, right, or bottom panel edge. The larger cards use the panel height; the layout does not leave a strip of the next row peeking in.

4. **Scrolled workshop views show a complete row, with remaining items reachable — PASS.** `workshop_scrolled_844x390.png` and `workshop_scrolled_1366x768.png` show `매혹의 망토` and `광폭의 반지` as a complete row. Icons, names, `마석 16` / `마석 14`, and `보유 x0` are fully visible. The right detail updates to the selected ring. A thin scrollbar is visible on the 1366×768 scrolled frame. Remaining crafts are reachable; the last visible row is not half-cut.

5. **Right detail panel and `제작` remain readable and unclipped — PASS.** On workshop, scrolled, and crafted captures at both sizes, the detail title, description, stats or requirement lines, owned/mana lines, and the `제작` / `제작 중` button stay inside the right panel and remain readable. The left facility list does not cover the grid or the detail panel.

6. **Crafted captures still show the reveal and completion state without breaking the layout — PASS.** `workshop_crafted_844x390.png` and `workshop_crafted_1366x768.png` show a `천상의 검` reveal over the grid, the footer `천상의 검 제작 완료 (마석 -20)`, mana `20`, owned count `보유 x2` on the sword card, and `제작 중` on the detail button. The two workshop cards stay complete and unclipped under the dimmed overlay.

7. **Warehouse and castle town — no serious clipping that fails this workshop change.** Warehouse grids at 844×390 and 1366×768 keep card names and counts readable, including the last visible row. Selected warehouse captures show the member dropdown, equipment slots, item detail, and `장착` / `장착 해제` / `사용`. Castle town captures show readable facility labels including `마석가공소` and `창고`. Warehouse icons stay small; that is the warehouse inventory grid, not the workshop craft-card change. No warehouse defect is listed as blocking this workshop icon-size review.

8. **Landscape framing at 844×390 and 1366×768 only — PASS.** Every opened capture is one of those two landscape sizes. Panels stay inside the screen. Portrait layouts were not reviewed.

## Defects

None.

## Captures opened

- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/castle_town_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/castle_town_1366x768.png`
- `/tmp/workshop_before_844.png`
- `/tmp/workshop_before_1366.png`
