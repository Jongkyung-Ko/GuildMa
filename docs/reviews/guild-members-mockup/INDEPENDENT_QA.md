# Independent visual QA — guild members mockup

**Agent:** bc-acd7bdf0-5d4c-5877-a7f7-6546e72ee334  
**Verdict:** PASS  
**Sizes:** 844×390 + 1366×768  
**Captures:** `/opt/cursor/artifacts/guild-hall-audit/` + `docs/reviews/guild-members-mockup/captures/`

## Checklist
1. Left nav selected glow — full fade, not hard-cut; no pack filename labels
2. Hall member sprites — original aspect (not vertically squashed)
3. Hall BG floor — banquet framing closer to 시안 (less empty stone under rug)
4. Bottom party cards — title/count, centered CP, portraits + name pills like 시안

## Note
Cursor cannot auto-spawn a second cloud agent from Godot/capture scripts; this PASS is from a separate agent session that Read the PNGs.

## Side Menu Icons v1.0 (2026-12-03 KST)

- Captures: `/opt/cursor/artifacts/guild-hall-audit/` (+ `docs/reviews/guild-members-mockup/captures/after/`)
- Independent QA agent: `bc-35d5d853-db5b-5122-b8d3-9b1655cacfdf`
- VERDICT: **PASS** — ON/OFF pack wired; tiles large/readable at 844×390 and 1366×768; glow not hard-clipped.

## Nav border fix — Side Menu Icons (2026-12-03 KST)

- Rebuilt `assets/ui/guild/menu/*` with full rounded gold frames + glow margin (pack crops had clipped L/R borders / neighbor bleed).
- Widened nav rail; keep tiles inside rail so hall panel cannot clip right edge.
- Captures: `/opt/cursor/artifacts/guild-hall-audit/` + `docs/reviews/guild-members-mockup/captures/after/`
- Independent QA: **PASS** (`bc-c281f1c2-275c-505f-8cd2-f069faef9b5e`) — party/ability OFF frames complete at 844×390 and 1366×768.
