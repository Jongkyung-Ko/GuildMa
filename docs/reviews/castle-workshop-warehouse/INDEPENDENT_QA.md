# Independent visual QA — mana-workshop craft item icons (cropped mockup art)

Reviewer: independent session. I did not implement this UI. I judged only by opening the full-screen PNG files listed below with the Read tool (vision). Landscape sizes only: 844×390 and 1366×768. Portrait was not reviewed.

**Verdict: PASS**

Defects: None

## Checklist

1. **All six craft recipes show the cropped mockup icons (not identical generic swords, not the old photoreal bottle, not a pixel shield) — PASS.**
   - `workshop_1366x768.png`, `workshop_scrolled_1366x768.png`, and `workshop_crafted_1366x768.png` show all six recipes as distinct painted illustrations:
     - **등급상승물약**: round amber potion with a gem cork on a warm brown/gold field.
     - **천상의 검**: winged gold-blue sword with sparkles.
     - **레드 스태프**: gold staff with a flaming ruby head on purple.
     - **소환의 방패**: winged crest shield on gold-brown (painted, not pixel).
     - **매혹의 망토**: blue crystal in a gold setting (cloak item, mockup crystal art as specified).
     - **광폭의 반지**: ornate silver ring with a large blue gem.
   - `workshop_844x390.png` and `workshop_crafted_844x390.png` show the first four of those same paintings in the 2×2 grid (potion, sword, staff, shield). They are not a repeated steel sword, not a photoreal bottle, and not a pixel shield.
   - `workshop_scrolled_844x390.png` keeps the same 2×2 grid; the right **상세정보** hero is **광폭의 반지** with the matching silver-and-blue-gem painting.

2. **Icons are not sliced or awkwardly clipped by the gold card frame; 제작 / 제작 중 is fully on screen — PASS.**
   - Every visible gold craft-card frame is complete. Potion cork, sword wings, staff head, shield wings, crystal setting, and ring band sit inside the frame rather than being cut by it. The 1366×768 second row is two full cards (`매혹의 망토`, `광폭의 반지`) with empty space to the right, not a half-sliced tile.
   - **제작** is fully inside the detail panel on the unscoped and scrolled frames at both sizes. **제작 중** is fully inside the detail panel on both crafted frames. The craft-complete toast (`천상의 검` + winged-sword painting) and footer `천상의 검 제작 완료 (마석 -20)` are fully on screen.

3. **Name + 마석 overlay sits on the art; no 보유 count on craft cards — PASS.**
   - Each craft card uses a dark bar on the lower part of the painting (not a caption stack under a stamp) with name and `마석 N`. Readable values: `등급상승물약` / `마석 8`, `천상의 검` / `마석 20`, `레드 스태프` / `마석 18`, `소환의 방패` / `마석 16`, `매혹의 망토` / `마석 16`, `광폭의 반지` / `마석 14`.
   - No craft-grid card shows `보유 xN` or `보유 N개`. Owned counts appear only on warehouse **상세정보** (`보유 2` at 844×390, `보유 3` at 1366×768), which is out of the craft-card rule.

4. **Right-hand 상세정보 hero uses the same new sword art when 천상의 검 is selected — PASS.**
   - Workshop default and crafted frames at both sizes: **상세정보** hero is the same winged gold-blue sword as the craft card (and as the craft toast).
   - `warehouse_selected_844x390.png` and `warehouse_selected_1366x768.png`: **천상의 검** is selected; the hero is that same painting. The warehouse grid stamp for **천상의 검** matches it. **등급상승물약** in the warehouse grid uses the matching amber-potion painting (clear at 1366×768; the 844×390 stamp is small but the same orange-potion crop).

5. **Landscape 844×390 and 1366×768 only — PASS.**
   - Opened captures are exactly those two sizes. Portrait was not in the set and was not judged.

## Defects

None.

## Notes (not defects)

- Extra recipes on 844×390 sit below the fold. `workshop_scrolled_844x390.png` still shows the first four grid cards; it does not bring `매혹의 망토` / `광폭의 반지` onto the 2×2. Those two paintings are fully visible on every 1366×768 workshop frame, and the ring painting is in the 844×390 **상세정보** hero. Icon identity is confirmed; the 844 grid simply does not reveal the fifth and sixth tiles in the provided scrolled PNG.
- After craft, `workshop_crafted_1366x768.png` has **보유 마석 0**. The **레드 스태프** tile reads darker than its neighbors (unaffordable dim). The painting is still the flaming-ruby staff, not old art.

## Captures opened

- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_scrolled_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/workshop_crafted_1366x768.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_844x390.png`
- `/agent/repos/GuildMa/docs/reviews/castle-workshop-warehouse/captures/warehouse_selected_1366x768.png`
