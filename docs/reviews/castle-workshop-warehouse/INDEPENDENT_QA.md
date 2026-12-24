# Independent visual QA — castle workshop and warehouse
Reviewer: independent session (did not implement this feature). Judged only by opening the full-screen PNG files. Landscape sizes only: 844×390 and 1366×768.

**Verdict: PASS**

## Checklist

1. **Castle map `창고` labels — PASS.** `창고` is visible and readable on the northeast storehouse, separate from `상점` and the other facility labels. Confirmed on `castle_town_844x390.png`, `castle_town_1366x768.png`, `castle_town_elf_1366x768.png`, and `castle_town_orc_1366x768.png`. Elf and orc maps were captured at 1366×768 only.
2. **Castle left facility nav includes `창고` — PASS.** Workshop and warehouse screens show `창고` in the left facility list with the other castle buildings. Confirmed on `workshop_844x390.png`, `workshop_1366x768.png`, `warehouse_844x390.png`, and `warehouse_1366x768.png`.
3. **Workshop shop-like craft layout — PASS.** Craftable items sit in a card grid. The selected item shows icon, name, description, and stats/cost on the right, with `제작` under that detail. Card names, `마석` costs, and `보유` counts are readable. No serious clipping, overlap, or unreadable text. Confirmed on `workshop_844x390.png`, `workshop_1366x768.png`, `workshop_scrolled_844x390.png`, and `workshop_scrolled_1366x768.png`. The six workshop crafts already fit on both sizes, so the scrolled captures show the same complete grid; selecting `광폭의 반지` still updates the right-hand detail.
4. **Crafted icon reveal — PASS.** After craft, a large `천상의 검` icon and name sit over the grid, and the footer reads `천상의 검 제작 완료 (마석 -20)`. Mana drops from 40 to 20 and the card count goes from `보유 x1` to `보유 x2`. Confirmed on `workshop_crafted_844x390.png` and `workshop_crafted_1366x768.png`. Still images cannot prove hammer-strike audio. A distinct screen flash is not clearly visible in these stills; the reveal itself is present, unclipped, and readable, so this is noted and not failed.
5. **Warehouse inventory, detail, and actions — PASS.** Items appear as icon cards. Selecting a card shows detail on the right. The member dropdown (`아렌 군주`) and the three equipment slots are visible. `장착`, `장착 해제`, and `사용` are present and readable. Card names and quantities stay readable, including the last visible row. Scrolled warehouse views start on a complete row; no sliced previous row sits at the top. Confirmed on `warehouse_844x390.png`, `warehouse_1366x768.png`, `warehouse_selected_844x390.png`, and `warehouse_selected_1366x768.png`.
6. **Equip / unequip / use states — PASS.** Equipped captures show the worn sword icon in the weapon slot and the footer `아렌 에게 천상의 검 장착`. Unequipped captures clear that slot back to `무기` and show `아렌 의 무기 장비를 해제했습니다`. Use captures select `등급상승물약` (`보유 1`) with `사용` highlighted. Used captures remove the potion card and show a grade-up result (`아렌 등급이 C에서 B로 올랐습니다` at 844×390; `아렌 등급이 B에서 A로 올랐습니다` at 1366×768). Confirmed on `warehouse_equipped_844x390.png`, `warehouse_equipped_1366x768.png`, `warehouse_unequipped_844x390.png`, `warehouse_unequipped_1366x768.png`, `warehouse_use_844x390.png`, `warehouse_use_1366x768.png`, `warehouse_used_844x390.png`, and `warehouse_used_1366x768.png`.
7. **Landscape framing — PASS.** Panels stay inside the screen. The left nav does not cover the main workshop or warehouse panels. `제작`, `장착`, `장착 해제`, and `사용` are not cut off. Confirmed across the workshop and warehouse captures at both sizes.

## Defects

None.

## Captures opened

- `docs/reviews/castle-workshop-warehouse/captures/castle_town_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/castle_town_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/castle_town_elf_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/castle_town_orc_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_equipped_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_equipped_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_unequipped_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_unequipped_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_use_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_use_1366x768.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_used_844x390.png`
- `docs/reviews/castle-workshop-warehouse/captures/warehouse_used_1366x768.png`
