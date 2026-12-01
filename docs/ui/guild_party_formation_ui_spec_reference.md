# Guild Party Formation UI Spec Reference

**Source PDF:** `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`  
**Also in package:** `Design_Documents/party_formation_ui_v1.0/package/docs/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`  
**Copy in docs:** `docs/ui/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`  
**Document ID:** GM-UI-GUILD-001 · **Version:** v1.0  
**Baseline resolution:** 1536×864 (dense short landscape target remains 844×390; PC check 1366×768)

This note is a **design registration** of the uploaded PDF. It does **not** change runtime UI code.

최종 에셋 확정(기존 저장소 ↔ v1.0 ZIP 실측 대조):  
`docs/ui/party_ui_final_asset_mapping.md` (inventory / duplicate_check 동봉).

---

## 1. Screen purpose

- Browse guild members and form **hunt / train / defend** parties (max **5** members each).
- Show selected character base stats and skills in a **right detail panel**.
- Follow the provided reference image hierarchy and dark-fantasy gold theme.

**Reference image (layout only):**  
`Design_Documents/party_formation_ui_v1.0/package/references/party_formation_reference.webp` (1536×864, RGB)

---

## 2. Region layout (1536×864 approx.)

| Region | Approx rect | Role |
|---|---|---|
| Top HUD | x=0, y=0, w=1536, h≈52 | Logo, guild level/EXP, gold/gems, town |
| Left menu | x=0, y≈58, w≈128, h≈796 | Members / party / stats / facility; current = gold |
| Party type tabs | x≈140, y≈68, w≈700, h≈48 | Hunt / train / defend switch |
| Current party strip | x≈140, y≈120, w≈1385, h≈166 | Counts, job tally, 5 slots, clear-all |
| Member list | x≈140, y≈302, w≈985, h≈552 | Sort + job filter, 4-col cards |
| Character detail | x≈1130, y≈303, w≈395, h≈537 | Portrait, name/job/level, stat bars, 3 skills |

**Other sizes (from PDF §5):**

- **1366×768:** keep hierarchy; shrink cards/margins.
- **844×390:** compress slots + list; detail panel may scroll.

---

## 3. Behaviour summary (PDF §4)

- Party tabs bind **separate** hunt / train / defend drafts (max 5).
- Selecting a guild card refreshes the detail panel.
- Slot add/remove + clear-all; **no duplicate** member across slots of the same party.
- Clear-all affects **draft** only (distinct from save/confirm).
- Sort + job filter apply to the **member list only**.
- Skill icons must eventually bind to **real skill data**; package skill icons are **style samples**, not final effect names.

---

## 4. Asset package (registered, not installed into `assets/ui/party`)

Package root (folder structure preserved):

`Design_Documents/party_formation_ui_v1.0/package/`

| Bucket | Path under package | Count | Display size hint |
|---|---|---|---|
| Job icons | `assets/icons/job/job_*.png` | 5 | 32–48 px |
| Stat icons | `assets/icons/stat/stat_*.png` | 3 | 20–28 px |
| Skill samples | `assets/icons/skill/skill_*.png` | 6 | 48–64 px |
| Action icons | `assets/icons/action/action_*.png` | 9 | 24–40 px |
| Card frame source | `assets/frames/ornate_character_card_frame_source.png` | 1 | source 1263×1536 |
| Manifests | `ASSET_MANIFEST.csv`, `ASSET_MANIFEST.json` | — | index |
| Spec PDF | `docs/…Spec_v1.0.pdf` | 1 | — |
| Layout reference | `references/party_formation_reference.webp` | 1 | 1536×864 |

**Explicitly not in package:** character portraits and combat sprites — reuse existing project art.

---

## 5. Existing runtime UI already in repo (do not overwrite)

Current formation UI code: `scripts/ui/party_formation_panel.gd`  
Current art kit (live): `assets/ui/party/{frames,menu,summary_icons}/`

This kit is a **separate, already-integrated** resource set. The v1.0 ZIP is registered under `Design_Documents/` for mapping / future adoption decisions only.

---

## 6. Starter character art (existing — do not replace)

| Character | Job | Portrait (keep) | Combat frames via `SpriteFactory.ally_frames(job)` |
|---|---|---|---|
| 아렌 | lord | `assets/sprites/characters/portrait_lord.png` | `assets/sprites/characters/lord/combat_*.png` |
| 가렌 | tank | `assets/sprites/characters/portrait_tank.png` | `assets/sprites/characters/tank/combat_*.png` |
| 리사 | dps | `assets/sprites/characters/portrait_dps.png` | `assets/sprites/characters/dps/combat_*.png` |
| 세이라 | healer | `assets/sprites/characters/portrait_healer.png` | `assets/sprites/characters/healer/combat_*.png` |
| 카이 | mage | `assets/sprites/characters/portrait_mage.png` | `assets/sprites/characters/mage/combat_00.png` … `combat_07.png` (**verified present**) |

Mage combat path is confirmed on disk; no invented alternate path.
