# Guild Member UI Graphic Pass — Review Pack

Branch: `cursor/guild-member-ui-gfx-bcf8`  
Base: `cursor/guild-member-management-abb6` (PR #83 layout)  
PR: #84  
Date: 2026-11-30 (Asia/Seoul)

## Intent

Keep the completed 길드원 관리 **left/right panel structure** and party-kit chrome.  
Improve roster density, detail finish, and skill preview space.

### 4차 (this commit)

1. **5-col roster** — exactly five kit cards per row (width-fit), gold select rim kept  
2. **Detail panel** — independent portrait frame, clearer name/job/lv/grade/CP hierarchy, inset combat + attribute gauges (number beside track, no overlap)  
3. **Skill preview** — dedicated inset section with framed icons, real `SKILL_INFO` name+desc, solid min height (no scroll-void expand)

`party_formation_panel.gd` is **not** modified.

## Captures (keep until GPT PASS — do not delete)

### Prior (2차 / 3차)
```
docs/reviews/guild-member-ui-gfx/captures/before/
docs/reviews/guild-member-ui-gfx/captures/*.png
docs/reviews/guild-member-ui-gfx/captures/v3/
```

### 4차 (Godot runtime — 1280×720 / 1366×768 / 844×390)
```
docs/reviews/guild-member-ui-gfx/captures/v4/members_full_*.png
docs/reviews/guild-member-ui-gfx/captures/v4/members_detail_*.png
docs/reviews/guild-member-ui-gfx/captures/v4/members_skill_preview_*.png
docs/reviews/guild-member-ui-gfx/captures/v4/members_filter_combat_*.png
docs/reviews/guild-member-ui-gfx/captures/v4/members_filter_support_*.png
```

Artifacts mirror: `/opt/cursor/artifacts/guild-member-ui-gfx/v4/`

## Temporary web preview

See PR #84 body / `PREVIEW.txt` (Vercel anonymous temporary; no password).

## Auto tests

```
godot --headless -s res://scripts/core/validate_guild_members.gd
→ PASS 12/0
```

**Do not auto-merge. Do not delete review PNGs until GPT PASS + user approval.**
