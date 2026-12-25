# Independent visual QA — castle mine remaining cap

**Verdict: PASS**

Sizes confirmed: `mine_eldria_844x390.png` is 844×390; the four `*_1366x768.png` files are 1366×768. Portrait not reviewed.

1. **Remaining at top, large, readable (100 / 99 / 100 / 0, depleted red) — PASS.** Under the 광산 title, `mine_eldria_844x390.png` and `mine_eldria_1366x768.png` show gold `남은 마석 100 / 100`; `mine_eldria_after_1366x768.png` shows gold `남은 마석 99 / 100`; `mine_lunasil_1366x768.png` shows gold `남은 마석 100 / 100`; `mine_eldria_depleted_1366x768.png` shows red `남은 마석 0 / 100`.

2. **Remaining distinct from HUD purse — PASS.** HUD is `마석 12` on `mine_eldria_844x390.png` and `mine_eldria_1366x768.png`, and `마석 13` on `mine_eldria_after_1366x768.png`, `mine_lunasil_1366x768.png`, and `mine_eldria_depleted_1366x768.png`; none of those HUD strings use the `N / 100` remaining form.

3. **Castle name present — PASS.** `엘드리아 광산` is under remaining on `mine_eldria_844x390.png`, `mine_eldria_1366x768.png`, `mine_eldria_after_1366x768.png`, and `mine_eldria_depleted_1366x768.png`; `루나실 광산` is under remaining on `mine_lunasil_1366x768.png`.

4. **No gold-border clipping of remaining, title, or 복귀/광산 배치 — PASS.** On all five captures the 광산 title, remaining line, and in-view 복귀 / 광산 배치 buttons sit fully inside the content gold frame (bottom-right sliver is a scrollbar, not a cut control).

5. **844×390 remaining readable — PASS.** `mine_eldria_844x390.png` shows a complete single-line `남은 마석 100 / 100` with no truncation or garbage glyphs.

6. **Depleted: assign disabled, stationed 복귀 enabled — PASS.** On `mine_eldria_depleted_1366x768.png`, 아렌 군주 · 채굴 중 has an enabled gold-outline 복귀; the seven 광산 배치 buttons are greyed and look disabled.

7. **Hint mentions the 100 cap — PASS.** All five captures include the body line `이 성은 최대 100개까지 캘 수 있습니다`.

8. **Landscape facility chrome — PASS.** All five captures show left-nav 광산 selected (gold), the top HUD bar, and 성으로 돌아가기 at the top right.
