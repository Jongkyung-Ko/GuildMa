# Guild Member UI Graphic Pass — Review Pack

Branch: `cursor/guild-member-ui-gfx-bcf8`  
Base: `cursor/guild-member-management-abb6` (PR #83 layout)  
PR: #84  
Date: 2026-11-30 (Asia/Seoul)

## Intent

Keep the completed 길드원 관리 **layout/function** (52/48 split, 3-col grid, filter/sort/select).  
Replace left card chrome + right detail/buttons with **party-formation kit** look (`KIT_CARD_*`, `PORTRAIT_CROP`, stone/bronze/gold).  
**Do not** modify `party_formation_panel.gd`.

### 3차 polish (this commit)

Detail panel compaction so STR–WIS gauges + skill slots stay visible at 1280×720:
- Combat stats sit **beside** the portrait (side-by-side) instead of below
- Tighter separations, smaller stage / skill slots / type sizes
- Layout / filters / party kit chrome unchanged

## Captures (keep until GPT PASS — do not delete)

### 2차 (kit pass)
| File | Purpose |
|---|---|
| `captures/before/members_full_1280x720.png` | Pre-pass roster (PR #83) |
| `captures/before/members_detail_1280x720.png` | Pre-pass detail |
| `captures/members_full_1280x720.png` | 2차 — kit namecards + detail |
| `captures/members_detail_1280x720.png` | 2차 — non-lord selection |
| `captures/members_filter_combat_1280x720.png` | 2차 — combat filter |
| `captures/members_filter_support_1280x720.png` | 2차 — support filter |
| `captures/party_formation_ref_1280x720.png` | Party formation card reference |

### 3차 (compact detail)
| File | Purpose |
|---|---|
| `captures/v3/members_full_1280x720.png` | 3차 — full panel @ 1280×720 |
| `captures/v3/members_detail_1280x720.png` | 3차 — detail selection |
| `captures/v3/members_filter_combat_1280x720.png` | 3차 — combat filter |
| `captures/v3/members_filter_support_1280x720.png` | 3차 — support filter |
| Also: `*_1366x768.png` / `*_844x390.png` in `captures/v3/` | Regression sizes |

Artifacts mirror: `/opt/cursor/artifacts/guild-member-ui-gfx/` (+ `v3/`)

## Temporary web preview

- URL: see PR #84 body (`PREVIEW_URL` — Vercel anonymous temporary; no password)
- Claim (extends TTL): see PR body `PREVIEW_CLAIM_URL`
- Built from Godot 4.3 `--export-release Web` on this branch

## Checklist (agent self-check)

| # | Check | Result |
|---|---|---|
| 1 | Left cards use party kit frame (`card_frame_default`) | Yes |
| 2 | Portraits use `PORTRAIT_CROP` atlas | Yes |
| 3 | Selected vs default gold rim | Yes |
| 4 | Right detail uses `detail_panel` + inset combat/attrs | Yes |
| 5 | Attr gauges + icons visible @ 720p | Yes (3차 compact) |
| 6 | Skill slots + metal buttons | Yes |
| 7 | 3-col / 52·48 layout preserved | Yes |
| 8 | Party formation opens (validate) | PASS |

## Auto tests

```
godot --headless -s res://scripts/core/validate_guild_members.gd
→ PASS 12/0
```

Visual GPT QA is **required** separately — do not treat auto PASS as visual complete.  
**Do not auto-merge. Do not delete review PNGs until GPT PASS.**

## Scope notes

- Only `scripts/ui/guild_member_panel.gd` + review captures/docs.
- Party formation screen untouched.
- Grade/stars remain UI placeholders when data fields absent.
