# Guild Members mockup — independent visual QA handoff

## Cycle
- Branch: `cursor/guild-members-page-mockup-7edc`
- Focus: left nav re-crop + party face portraits with name overlays (시안 match)

## Captures (landscape only)
| Size | Path |
|------|------|
| 844×390 | `/opt/cursor/artifacts/guild-hall-audit/mobile_landscape_844x390_main.png` |
| 1366×768 | `/opt/cursor/artifacts/guild-hall-audit/pc_1366x768_main.png` |
| Copies | `docs/reviews/guild-members-mockup/captures/` · `preview/guild-members/` |

## 시안 references
- Full mockup: `preview/guild-members/mockup_ref.jpg`
- Party card (얼굴+이름): `preview/guild-members/sian_party_ref.jpg`
- User attach: `/opt/cursor/artifacts/guild-members-mockup/sian_party_ref.jpg`

## What changed this cycle
1. Left nav tiles re-cropped from mockup button bounds (길드원 / 파티 편성 / 능력치 / 시설) — previous kit crops bled adjacent sprites.
2. Party strip slots use `party_detail` face busts with centered name pills on the portrait bottom (시안).
3. Nav column width / button aspect tuned so tiles are not clipped.

## QA checklist (please number defects)
1. Left nav: each of 4 buttons fully visible, correct icon+label, no bleed/truncation at 844 and 1366.
2. Party hunt card: face-focused portraits (not full-body job sprites).
3. Names overlaid on portrait bottoms like 시안 (가렌/카이/아렌/세이라/리사).
4. Gold frames readable; empty slots still show +.
5. No regression of hall stage / title badge / top bar.

## Status
Independent visual QA owns PASS/FAIL. Do not treat this doc as PASS.
