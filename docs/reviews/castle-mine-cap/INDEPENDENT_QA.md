# Independent visual QA — castle mine party assign

**Verdict: PASS**

Sizes confirmed: `mine_eldria_844x390.png` is 844×390; the four `*_1366x768.png` files are 1366×768. Portrait not reviewed. 844×390 was supplied only for fresh Eldria; after / Lunasil / depleted reviewed at 1366×768 as captured.

1. **Mine page lists parties (출정 파티 / 제N파티) with member names, not a per-person guild roster — PASS.** `mine_eldria_844x390.png`, `mine_eldria_1366x768.png`, `mine_eldria_after_1366x768.png`, `mine_lunasil_1366x768.png`, and `mine_eldria_depleted_1366x768.png` all show four party rows: `출정 파티 5명 아렌, 가렌, 리사, 세이라, 카이`; `제2파티 5명 브랑, 네라, 미라, 이솔데, 힐다`; `제3파티 5명 오린, 보스, 무네, 렐, 소렌`; `제4파티 0명 인원 없음`. No individual guild-roster rows.

2. **Assigned parties show 채굴 중 and 복귀; unassigned show 광산 배치; empty party disabled — PASS.** On `mine_eldria_844x390.png`, `mine_eldria_1366x768.png`, and `mine_eldria_after_1366x768.png`, 출정 파티 and 제2파티 show `채굴 중` with gold-outline `복귀`; 제3파티 shows enabled `광산 배치`; 제4파티 `인원 없음` has greyed `광산 배치`. On `mine_lunasil_1366x768.png` nobody is assigned to this mine: 출정 파티 and 제2파티 show `다른 성 채굴 중` with enabled `광산 배치`; 제3파티 enabled `광산 배치`; empty 제4파티 greyed. On `mine_eldria_depleted_1366x768.png` the two stationed parties keep `채굴 중` + enabled `복귀`; both `광산 배치` buttons are greyed (depleted, cannot assign).

3. **Stats line uses 배치 N개 파티 and 시간당 matching assigned count — PASS.** `mine_eldria_844x390.png` and `mine_eldria_1366x768.png`: `배치 2개 파티 · 시간당 2개`. `mine_eldria_after_1366x768.png`: `배치 2개 파티 · 시간당 2개`. `mine_lunasil_1366x768.png`: `배치 0개 파티 · 시간당 0개`. `mine_eldria_depleted_1366x768.png`: `배치 2개 파티 · 시간당 0개` (remaining 0, yield stopped).

4. **Remaining at top: 100/100 fresh Eldria, 98/100 after, 100/100 Lunasil, 0/100 depleted (red) — PASS.** `mine_eldria_844x390.png` and `mine_eldria_1366x768.png`: gold `남은 마석 100 / 100`. `mine_eldria_after_1366x768.png`: gold `남은 마석 98 / 100` (HUD 마석 12→14 after ~1 hour with 2 parties). `mine_lunasil_1366x768.png`: gold `남은 마석 100 / 100`. `mine_eldria_depleted_1366x768.png`: red `남은 마석 0 / 100`.

5. **Hint says party-based yield (파티 1개당) and 파티가 많을수록 — PASS.** All five captures include `게임 1시간마다 배치한 파티 1개당 마석 1개를 캡니다` and `파티가 많을수록 채취량이 늘어납니다`.

6. **844×390 remaining + party rows still readable; buttons not clipped by gold border — PASS.** `mine_eldria_844x390.png`: `남은 마석 100 / 100` is a complete single line; all four party rows and member names are readable; `복귀` / `광산 배치` sit fully inside the content gold frame with visible padding on the right edge.

7. **Left nav 광산 selected; HUD and 성으로 돌아가기 present — PASS.** All five captures show left-nav `광산` gold-selected, the top HUD bar (길드 / 골드 / 마석 / 명성 / date), and `성으로 돌아가기` at the top right.
