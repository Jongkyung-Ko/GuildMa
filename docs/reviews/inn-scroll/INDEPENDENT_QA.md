# Independent visual QA — inn scroll

**Verdict: PASS**

Reviewed landscape captures only: 844×390 and 1366×768. All four full-screen PNGs were opened and judged as images:

- `844x390_inn_top.png`
- `844x390_inn_bottom.png`
- `1366x768_inn_top.png`
- `1366x768_inn_bottom.png`

## Checklist

1. **Scroll affordance — PASS.** When the 16-adventurer list is taller than the inn panel, a vertical scrollbar is visible on the right inner edge of the gold inn frame at both sizes. Thumb sits near the top on the top captures and at the bottom on the bottom captures. The last visible row is also clipped/continued, which matches overflow.
2. **Last recruit buttons fully visible after scroll — PASS.** On both bottom captures, 소피아 (`영입 220 G`) and 마야 (`명성 부족 24`) cards and buttons sit fully inside the inn panel, above the window edge, with no toast covering them.
3. **Button size and label readability — PASS.** Recruit bars span the card width. Labels such as `영입 220 G`, `명성 부족 12`, `명성 부족 24`, and `명성 부족 89` are readable at 844×390 and 1366×768.
4. **No overlap/cutoff that hides the recruit action — PASS.** After scrolling to the end, portraits, names, CP, fame text, and recruit buttons on the last cards are intact. Top captures clip overflow below the panel; those same cards are fully usable after scroll.
5. **Scrolled view is still the inn list — PASS.** Bottom captures keep the inn layout, facility menu, header fame 10, and recruit cards. The view is not blank or broken.
6. **Fame labels differ by character — PASS.** Cards do not all show the old requirement 89. Examples: 소피아 required fame 10 and is recruitable; 미엘 12; 라일라 18; 로한 22; 마야 24; 세나 26; 토르빈 27; 타 숙련 89. Higher-CP scouts show `명성 부족 N` at starting fame 10.

## Non-blocking notes

- At 844×390 the scrollbar is thin; it is easier to see as a grey track/thumb along the right inn border than as a wide control.
- On the top captures, the last on-screen row sits against the panel bottom (expected overflow). After scroll, 렌 / 엘리나 / 에인 / 미엘 buttons are fully visible.
- The last row has two empty card frames to the right of 마야 because the inn illustration and 여관 blurb occupy the first column of the first two rows.
- Fame vs CP is not strictly monotonic: 마야 (CP 181, required fame 24) asks for less fame than lower-CP 세나 (CP 134, fame 26) and 듀키 (CP 155, fame 36). Labels still differ, and 소피아 remains the fame-10 recruit. This is outside the six scroll/layout checks.
