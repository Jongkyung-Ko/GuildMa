# Independent visual QA — attacker 빈사 교체하기

**Verdict: PASS**

Captures: `docs/reviews/siege-attacker-replace/captures/` and `/opt/cursor/artifacts/siege-attacker-replace/` (1648×928 siege GUI).

Automated `validate_siege_attacker_replace.gd` is evidence only (34 pass). Independent eye QA owns this PASS.

## Criteria

1. **교체하기 on 빈사 card — PASS.** `replace_01_button.png`: first 길드원 상태 cell has a maroon **교체하기** control.

2. **No 교체하기 on living cards — PASS.** Other cells are portrait + name + HP only.

3. **교체됨 after swap — PASS.** `replace_02_after.png`: same cell is disabled **교체됨**; 가렌 stays in the list.

4. **Replacement visible — PASS.** **교체탱** in the living grid and on the 서문 lane. 탱커 1→2.

5. **Reserve count — PASS.** 예비 병력 **4 / 50 → 3 / 50**.

6. **Button readable, not clipped — PASS.** Inside the gold cell/frame at 1648×928.

## Files

- `replace_01_button.png`
- `replace_02_after.png`
