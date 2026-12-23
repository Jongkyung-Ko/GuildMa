# Guild Party Formation — Existing vs Package vs Gaps

Registration-only comparison. **No runtime files were overwritten.**

상세 전수 조사·최종 A/B/C/D:  
`docs/ui/party_ui_asset_inventory.md`, `party_ui_asset_duplicate_check.md`, `party_ui_final_asset_mapping.md`.

- **Package root:** `Design_Documents/party_formation_ui_v1.0/package/`
- **Live kit:** `assets/ui/party/`
- **Portraits / combat:** `assets/sprites/characters/`

---

## 1. Already in the project (keep)

### Portraits (must not regenerate / replace)

| Path | Size | Mode |
|---|---|---|
| `assets/sprites/characters/portrait_lord.png` | 96×96 | RGBA |
| `assets/sprites/characters/portrait_tank.png` | 96×96 | RGBA |
| `assets/sprites/characters/portrait_dps.png` | 96×96 | RGBA |
| `assets/sprites/characters/portrait_healer.png` | 96×96 | RGBA |
| `assets/sprites/characters/portrait_mage.png` | 96×96 | RGBA |

### Combat / hall sprites (`SpriteFactory.ally_frames`)

| Job | Path pattern | Verified |
|---|---|---|
| lord | `assets/sprites/characters/lord/combat_00.png`–`07.png` | yes |
| tank | `…/tank/combat_*.png` | yes |
| dps | `…/dps/combat_*.png` | yes |
| healer | `…/healer/combat_*.png` | yes |
| mage (카이) | `…/mage/combat_00.png`–`07.png` (247×120 RGBA) | **yes — do not invent path** |

### Live party UI kit (`assets/ui/party/`)

| Subfolder | Files |
|---|---|
| `frames/` | `card_frame_default.png`, `card_frame_selected.png`, `card_frame_compact.png`, `detail_panel.png`, `icon_frame.png`, `party_slot_bar.png` |
| `menu/` | `nav_members.png`, `nav_party.png`, `nav_party_normal.png`, `nav_party_selected.png`, `nav_stats.png`, `nav_facility.png` |
| `summary_icons/` | `icon_party.png`, `icon_avg_level.png`, `icon_jobs.png`, `icon_combat.png`, `icon_synergy.png` |
| `manifest.json` | Live kit metadata |

### Current skill/stat icon fallbacks (code)

`party_formation_panel.gd` maps skills/stats to **items/sprites icons** (`SKILL_ICON_CANDIDATES`, `STAT_ICON_*`) — not to the new package.

---

## 2. New in this package (added under Design_Documents only)

| Category | Files | Intended use |
|---|---|---|
| Job ×5 | `assets/icons/job/job_{leader,tank,dealer,healer,mage}.png` | Filters, tallies, badges |
| Stat ×3 | `assets/icons/stat/stat_{hp,atk,def}.png` | Card/detail rows |
| Skill samples ×6 | `assets/icons/skill/skill_{slash,guard,command,burst,heal,arcane}.png` | Style samples |
| Action ×9 | `assets/icons/action/action_{cancel,trash,confirm,pause,play,fast_forward,home,map,location}.png` | Clear/confirm/nav |
| Frame source ×1 | `assets/frames/ornate_character_card_frame_source.png` | Candidate ornate card (needs alpha cut) |
| Reference ×1 | `references/party_formation_reference.webp` | Layout QA |
| Index | `ASSET_MANIFEST.csv`, `ASSET_MANIFEST.json`, `README.md` | Catalog |
| Spec | `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` (canonical) | Criteria |

**Basename collision with `assets/**`:** none detected (package filenames are unique).

---

## 3. Overlap / possible replacement (decision required later)

| Role | Live REPO | New PKG | Conflict type |
|---|---|---|---|
| Member card chrome | `assets/ui/party/frames/card_frame_*.png` (RGBA cutouts) | `ornate_character_card_frame_source.png` (RGB + baked checkerboard) | **Functional overlap** — different files; adopting PKG needs re-export with real alpha + UV remap |
| Detail panel | `detail_panel.png` | *(none)* | PKG does not replace |
| Party slot bar | `party_slot_bar.png` | *(none)* | PKG does not replace |
| Job visualization | portrait crops / text | `job_*.png` | Additive; can coexist |
| Stat chips | med/train/shield icons | `stat_*.png` | Additive / optional swap |
| Skill chips | item icons | `skill_*.png` samples | Additive; samples ≠ skill IDs |

Do **not** auto-overwrite live kit with PKG frame.

---

## 4. Missing from package (needed by PDF, not shipped)

| Need | Status |
|---|---|
| Character portraits ×5 | Intentionally omitted — use REPO portraits |
| Combat sprites | Intentionally omitted — use REPO `ally_frames` |
| Hunt / train / defend **tab** art | Missing |
| Empty party-slot glyph | Missing |
| Sort control icons | Missing |
| Dedicated “전체 비우기” vs “슬롯 제거” pair | Only shared `action_trash` / `action_cancel` |
| Final skill icon set keyed by skill id/name | Only 6 style samples |
| Alpha-clean card frame (checkerboard removed) | Missing — source is RGB |
| Dense 844×390-specific crops | Missing (PDF says scale/scroll) |

---

## 5. Verify before any UI implementation

1. **Icon alpha quality** — Many 256×256 icons are RGBA but corners stay ~α 110–130 (semi haze) with **0% fully transparent**. Treat as “needs re-key / flood-fill pass” before production.
2. **`ornate_character_card_frame_source.png`** — Checkerboard is **pixels**, not transparency. Must cut to RGBA (or generate hole UVs) before use; incompatible with current `KIT_*_UV` without new measurements.
3. **Job naming** — Package `job_leader` / `job_dealer` ↔ project `lord` / `dps`. Keep an explicit map (see asset mapping doc).
4. **Skill samples ≠ data** — PDF §4: do not treat sample filenames as final skill effects/names.
5. **Kai/mage combat** — Verified at `assets/sprites/characters/mage/combat_*.png`; safe to reference.
6. **Install location** — Prefer new tree (`assets/ui/party_formation_v1/…`) over clobbering `assets/ui/party/`.
7. **Reference webp** — Layout QA only; not a runtime texture dependency.

---

## 6. Registration checklist (this step)

- [x] ZIP extracted with folder structure preserved under `Design_Documents/party_formation_ui_v1.0/package/`
- [x] PDF copied to `Design_Documents/…` and `docs/ui/`
- [x] Mapping / missing / spec reference docs written under `docs/ui/`
- [x] No game UI code changes
- [x] No portrait regeneration
- [x] No overwrite of `assets/ui/party/*` or `assets/sprites/characters/portrait_*.png`
