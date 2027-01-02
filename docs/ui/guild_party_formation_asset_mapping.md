# Guild Party Formation — Asset Mapping

Maps PDF UI regions → **package-relative paths** (v1.0 ZIP) and **existing project paths**.  
Package root: `Design_Documents/party_formation_ui_v1.0/package/`

**후속 확정 문서 (2026-12-01 실측 대조):**

- `docs/ui/party_ui_asset_inventory.md` — 폴더 전수 인벤토리
- `docs/ui/party_ui_asset_duplicate_check.md` — A/B/C/D 중복 판정
- `docs/ui/party_ui_final_asset_mapping.md` — 최종 사용 경로

Convention:

- `PKG:` = path relative to package root (this upload).
- `REPO:` = path already in the live Godot project (do not overwrite for this registration step).
- Display sizes are PDF recommendations; source icons are 256×256 unless noted.

---

## 0. Inventory probe (package)

| File | Px | Mode | Transparent usable? | Notes |
|---|---|---|---|---|
| `assets/icons/job/job_leader.png` | 256×256 | RGBA | Partial | Soft/semi outer fringe; few full-α=0 pixels |
| `assets/icons/job/job_tank.png` | 256×256 | RGBA | Partial | same |
| `assets/icons/job/job_dealer.png` | 256×256 | RGBA | Partial | dealer = DPS/리사 role |
| `assets/icons/job/job_healer.png` | 256×256 | RGBA | Partial | same |
| `assets/icons/job/job_mage.png` | 256×256 | RGBA | Partial | same |
| `assets/icons/stat/stat_hp.png` | 256×256 | RGBA | Weak | Corners α≈116–120 (haze), **0** fully transparent |
| `assets/icons/stat/stat_atk.png` | 256×256 | RGBA | Weak | same |
| `assets/icons/stat/stat_def.png` | 256×256 | RGBA | Weak | same |
| `assets/icons/skill/skill_slash.png` | 256×256 | RGBA | Weak | style sample |
| `assets/icons/skill/skill_guard.png` | 256×256 | RGBA | Weak | style sample |
| `assets/icons/skill/skill_command.png` | 256×256 | RGBA | Partial | few α=0 corners |
| `assets/icons/skill/skill_burst.png` | 256×256 | RGBA | Weak | style sample |
| `assets/icons/skill/skill_heal.png` | 256×256 | RGBA | Weak | style sample |
| `assets/icons/skill/skill_arcane.png` | 256×256 | RGBA | Weak | style sample |
| `assets/icons/action/action_cancel.png` | 256×256 | RGBA | Weak | haze corners |
| `assets/icons/action/action_trash.png` | 256×256 | RGBA | Weak | clear-all / remove |
| `assets/icons/action/action_confirm.png` | 256×256 | RGBA | Weak | save/confirm |
| `assets/icons/action/action_pause.png` | 256×256 | RGBA | Partial | some α=0 |
| `assets/icons/action/action_play.png` | 256×256 | RGBA | Partial | |
| `assets/icons/action/action_fast_forward.png` | 256×256 | RGBA | Partial | |
| `assets/icons/action/action_home.png` | 256×256 | RGBA | Partial | town/home |
| `assets/icons/action/action_map.png` | 256×256 | RGBA | Partial | |
| `assets/icons/action/action_location.png` | 256×256 | RGBA | Partial | |
| `assets/frames/ornate_character_card_frame_source.png` | 1263×1536 | **RGB** | **No** | Checkerboard baked in; not alpha |
| `references/party_formation_reference.webp` | 1536×864 | RGB | No | Layout reference only |
| `ASSET_MANIFEST.csv` / `.json` | — | — | — | Official index |

“Weak/Partial” = channel exists but outer flood-fill is incomplete; **re-cut or re-key before shipping** if hard edges are required.

Manifests: `PKG:ASSET_MANIFEST.csv`, `PKG:ASSET_MANIFEST.json`, `PKG:README.md`.

---

## 1. Top party-type tabs (사냥 / 훈련 / 수비)

| UI element | PKG path | REPO (current live) | Notes |
|---|---|---|---|
| Hunt / train / defend tabs | *(none in ZIP)* | Text buttons in `party_formation_panel.gd` (`_kind_buttons`) | Need tab chrome art or keep text |
| Optional confirm | `assets/icons/action/action_confirm.png` | — | Save/confirm affordance |
| Optional cancel | `assets/icons/action/action_cancel.png` | — | Close/cancel |

---

## 2. Current party composition strip

| UI element | PKG path | REPO (current live) | Notes |
|---|---|---|---|
| Slot bar chrome | *(none dedicated)* | `REPO:assets/ui/party/frames/party_slot_bar.png` | Existing kit |
| Summary: party count | — | `REPO:assets/ui/party/summary_icons/icon_party.png` | Existing |
| Summary: avg level | — | `…/icon_avg_level.png` | Existing |
| Summary: job mix | job icons below | `…/icon_jobs.png` | Existing aggregate icon |
| Summary: combat/CP | — | `…/icon_combat.png` | Existing |
| Summary: synergy | — | `…/icon_synergy.png` | Existing |
| Clear all | `PKG:assets/icons/action/action_trash.png` | — | PDF “전체 비우기” |
| Remove one from slot | `PKG:assets/icons/action/action_trash.png` or `action_cancel.png` | — | Choose one convention later |

### Job tally icons (package ↔ project jobs)

| Project job | Starter | PKG icon |
|---|---|---|
| lord | 아렌 | `PKG:assets/icons/job/job_leader.png` |
| tank | 가렌 | `PKG:assets/icons/job/job_tank.png` |
| dps | 리사 | `PKG:assets/icons/job/job_dealer.png` |
| healer | 세이라 | `PKG:assets/icons/job/job_healer.png` |
| mage | 카이 | `PKG:assets/icons/job/job_mage.png` |

---

## 3. Party member slots (5)

| UI element | PKG path | REPO | Notes |
|---|---|---|---|
| Slot frame / well | — | `REPO:assets/ui/party/frames/party_slot_bar.png` | Live |
| Slot portrait | — | `REPO:assets/sprites/characters/portrait_{job}.png` | **Do not replace** |
| Slot job badge | `PKG:assets/icons/job/job_*.png` | Often uses portrait crop today | Map via table above |
| Empty slot affordance | — | UI plus / text today | No empty-slot art in ZIP |

Portrait paths (locked):

- `assets/sprites/characters/portrait_lord.png`
- `assets/sprites/characters/portrait_tank.png`
- `assets/sprites/characters/portrait_dps.png`
- `assets/sprites/characters/portrait_healer.png`
- `assets/sprites/characters/portrait_mage.png`

---

## 4. Guild member cards

| UI element | PKG path | REPO | Notes |
|---|---|---|---|
| Card frame | `PKG:assets/frames/ornate_character_card_frame_source.png` | `REPO:assets/ui/party/frames/card_frame_default.png` (+ selected/compact) | PKG frame is RGB+checkerboard; REPO frames are RGBA cutouts |
| Portrait hole fill | — | `portrait_{job}.png` | Existing |
| Job badge | `PKG:assets/icons/job/…` | — | |
| HP / ATK / DEF | `PKG:assets/icons/stat/stat_hp.png` / `stat_atk.png` / `stat_def.png` | Today: med/train/shield fallbacks in code | |
| Skill row (3) | `PKG:assets/icons/skill/…` (samples) | Today: item/icon fallbacks via `SKILL_ICON_CANDIDATES` | Samples ≠ final skill IDs |

Suggested sample binding (style only, not final design IDs):

| Starter skill string | Suggested PKG sample |
|---|---|
| 지휘 | `skill_command.png` |
| 방패 막기 | `skill_guard.png` |
| 연속 베기 | `skill_slash.png` |
| 치유 | `skill_heal.png` |
| 마력탄 | `skill_arcane.png` |
| (generic burst) | `skill_burst.png` |

---

## 5. Job filter

| UI element | PKG path | Notes |
|---|---|---|
| All | — | Text / no icon in ZIP |
| lord / tank / dps / healer / mage | `job_leader` / `job_tank` / `job_dealer` / `job_healer` / `job_mage` | Same mapping as §2 |

---

## 6. Stat display (cards + detail)

| Stat | PKG | Recommended on-screen size |
|---|---|---|
| HP | `assets/icons/stat/stat_hp.png` | 20–28 px |
| ATK | `assets/icons/stat/stat_atk.png` | 20–28 px |
| DEF | `assets/icons/stat/stat_def.png` | 20–28 px |

---

## 7. Skill icons (cards + detail)

| PKG file | Role (sample) |
|---|---|
| `assets/icons/skill/skill_slash.png` | Physical / slash |
| `assets/icons/skill/skill_guard.png` | Guard / tank |
| `assets/icons/skill/skill_command.png` | Command / lord |
| `assets/icons/skill/skill_burst.png` | Burst |
| `assets/icons/skill/skill_heal.png` | Heal |
| `assets/icons/skill/skill_arcane.png` | Arcane / mage |

Detail panel skill wells today use ornate UV holes on `card_frame_default` / detail layout in code — keep REPO chrome until a deliberate swap.

---

## 8. Right character detail panel

| UI element | PKG path | REPO | Notes |
|---|---|---|---|
| Panel chrome | — | `REPO:assets/ui/party/frames/detail_panel.png` | Live |
| Large portrait | — | `portrait_{job}.png` | Existing |
| Optional demo sprite | — | `SpriteFactory.ally_frames(job)` → `assets/sprites/characters/{job}/combat_*.png` | Includes **mage** (`카이`) |
| Stat rows | PKG `stat_*` | — | |
| Skill icons + desc | PKG `skill_*` samples | Data-driven names from member `skills` | |
| Confirm / close | `action_confirm` / `action_cancel` | — | |

### Combat sprite roots (verified)

| Job | Folder | Loader |
|---|---|---|
| lord/tank/dps/healer/mage | `assets/sprites/characters/<job>/` | `SpriteFactory.ally_frames(job)` loads `combat_%02d.png` |

Kai/mage: `assets/sprites/characters/mage/combat_00.png` … `combat_07.png` present (247×120, RGBA).

---

## 9. Left menu / HUD extras (adjacent to formation)

| UI element | PKG | REPO |
|---|---|---|
| Left nav (members/party/stats/facility) | — | `REPO:assets/ui/party/menu/nav_*.png` |
| Home / town | `PKG:assets/icons/action/action_home.png` | — |
| Map | `PKG:…/action_map.png` | — |
| Location pin | `PKG:…/action_location.png` | — |
| Pause / play / FF | `action_pause` / `action_play` / `action_fast_forward` | Combat HUD adjacent; not required for formation core |

---

## 10. Proposed future install path (not applied)

If/when implementing, prefer a **new** tree such as:

`assets/ui/party_formation_v1/{icons,frames,references}/`

Do **not** drop ZIP files on top of `assets/ui/party/frames/*` without an explicit migration — filenames differ, but chrome roles overlap.
