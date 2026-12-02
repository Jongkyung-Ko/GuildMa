# Guild Members mockup — independent visual QA handoff

## Cycle
- Branch: `cursor/guild-members-page-mockup-7edc`
- Focus: QA FAIL follow-up — nav label clip, even 844 rail, selected flush

## Prior FAIL (addressed this cycle)
1. major/both — 능력치 label clipped → re-crop with bottom pad + taller even tiles
2. major/844 — cramped lower tiles → 4 tiles expand evenly over full rail height
3. minor/1366 — selected left gutter → drop inset rim StyleBox; flush texture

## Captures
| Size | Path |
|------|------|
| 844×390 | `/opt/cursor/artifacts/guild-hall-audit/mobile_landscape_844x390_main.png` |
| 1366×768 | `/opt/cursor/artifacts/guild-hall-audit/pc_1366x768_main.png` |

## Checklist
1. Left nav: 능력치/시설 labels fully visible (no vertical clip)
2. 844: four tiles evenly fill rail (no large empty gap below cramped tiles)
3. Selected 길드원: fill flush in frame (no dark left gutter)
4. Party face+name still OK (prior PASS item)

## Status
Independent visual QA owns PASS/FAIL.
