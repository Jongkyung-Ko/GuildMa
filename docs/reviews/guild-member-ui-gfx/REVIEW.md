# Guild Member UI Graphic Pass (2차) — Review Pack

Branch: `cursor/guild-member-ui-gfx-bcf8`  
Base: `cursor/guild-member-management-abb6` (PR #83 layout)  
Date: 2026-11-30 (Asia/Seoul)

## Intent

Keep the completed 길드원 관리 **layout/function** (52/48 split, 3-col grid, filter/sort/select).  
Replace left card chrome + right detail/buttons with **party-formation kit** look (`KIT_CARD_*`, `PORTRAIT_CROP`, stone/bronze/gold).  
**Do not** modify `party_formation_panel.gd`.

## Captures (keep until GPT PASS)

| File | Purpose |
|---|---|
| `captures/before/members_full_1280x720.png` | Pre-pass roster (PR #83) |
| `captures/before/members_detail_1280x720.png` | Pre-pass detail |
| `captures/members_full_1280x720.png` | After — kit namecards + detail |
| `captures/members_detail_1280x720.png` | After — non-lord selection |
| `captures/members_filter_combat_1280x720.png` | After — combat filter |
| `captures/members_filter_support_1280x720.png` | After — support filter |
| `captures/party_formation_ref_1280x720.png` | Party formation card reference |
| Also: 1366×768 / 844×390 variants in same folder | Regression sizes |

Artifacts mirror: `/opt/cursor/artifacts/guild-member-ui-gfx/`

## Checklist (agent self-check)

| # | Check | Result |
|---|---|---|
| 1 | Left cards use party kit frame (`card_frame_default`) | Yes (Godot PNG) |
| 2 | Portraits use `PORTRAIT_CROP` atlas | Yes |
| 3 | Selected vs default gold rim | Yes |
| 4 | Right detail uses `detail_panel` + inset combat/attrs | Yes |
| 5 | Attr gauges + icons | Yes |
| 6 | Skill slots + metal buttons | Yes |
| 7 | 3-col / 52·48 layout preserved | Yes |
| 8 | Party formation opens (validate) | PASS |

## Auto tests

```
godot --headless -s res://scripts/core/validate_guild_members.gd
→ PASS 12/0
```

Visual GPT QA is **required** separately — do not treat auto PASS as visual complete.

## Scope notes

- Only `scripts/ui/guild_member_panel.gd` + review captures/docs.
- Party formation screen untouched.
- Grade/stars remain UI placeholders when data fields absent.
