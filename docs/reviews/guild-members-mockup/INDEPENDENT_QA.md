# Guild Members mockup — independent visual QA handoff

## Cycle
- Branch: `cursor/guild-members-page-mockup-7edc`
- Focus: prior FAIL re-fix — 844 rail fill + 1366 selected left gutter

## Fixes this cycle
1. **844 rail fill:** `_fit_nav_rail` sets explicit tile sizes; ScrollContainer vertical scroll disabled (children do not expand-fill).
2. **1366 left gutter:** members page body `offset_left = 0` so selected chrome is flush to the window edge; nav crops include full left glow.

## Captures
| Size | Path |
|------|------|
| 844×390 | `/opt/cursor/artifacts/guild-hall-audit/mobile_landscape_844x390_main.png` |
| 1366×768 | `/opt/cursor/artifacts/guild-hall-audit/pc_1366x768_main.png` |
| Nav zooms | `/opt/cursor/artifacts/guild-members-mockup/m844_nav_crop.png`, `pc_nav_full.png` |

## Checklist
1. 844: four tiles span full rail (no large empty void below 시설)
2. 1366: selected 길드원 flush left (no dark gutter)
3. Labels still unclipped; party face+name unchanged

## Status
Independent visual QA owns PASS/FAIL.
