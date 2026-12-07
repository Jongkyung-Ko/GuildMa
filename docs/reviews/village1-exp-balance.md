# Village 1 EXP balance

## Problem
First-village content (hunt `beginner_forest` + mission tiles) granted ~19 EXP per kill with 8–12 concurrent packs. A single full maze clear was ≈2495 EXP → **Lv.1 → ~Lv.25**, while village 2 entry is intended around **Lv.7** (hunt rec band for village 2 starts at 13).

## Target
| Path | Approx EXP | End level (from 1) |
|---|---:|---:|
| All 4 village-1 missions (7 tiles) | ~630 | **~7** |
| Hunt maze full clear once | ~626 | **~7** |
| Missions + hunt | ~1256 | **~13** (village 2 rec floor) |

## Changes
- `beginner_forest` concurrent **8–12 → 4–6**
- Village-1 normals (`field_rat_pack`, `forest_goblin`) EXP **19 → 9**
- Village-1 elites EXP **19 → 12**
- Fenrir reward EXP **120 → 50** (`bosses.json` + `enemies.json`)
- `reward_table.exp_per_kill` **10 → 9**
- Validator concurrent expectation updated

Need 100 EXP / level is unchanged for this pass.
