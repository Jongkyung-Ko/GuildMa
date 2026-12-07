# Mission quest balance — village bands × 4 quests

## Rules

- Accepting a quest generates a **linear 7-tile** mission map for that quest.
- Quest board shows **미션 수행** after accept.
- Difficulty uses the **current village** `design_village` (Central 1–3 → North 4–6 → South 7–9).
- Enemy pool prefers the village hunt `monster_pool`, with quest `pool_bias` as fallback ids.
- No mission bosses — wave clears only. Hunt/dungeon remain separate.

## Village band table

| design_village | Rec level | Enemies / tile | Score / kill | Reward mult |
|---|---|---|---|---|
| 1 | 1–12 | 2 | 10 | ×1.0 |
| 2 | 13–24 | 2 | 14 | ×1.2 |
| 3 | 25–36 | 3 | 18 | ×1.4 |
| 4 | 37–48 | 3 | 22 | ×1.6 |
| 5 | 49–60 | 3 | 28 | ×1.8 |
| 6 | 61–72 | 4 | 34 | ×2.0 |
| 7 | 73–84 | 4 | 42 | ×2.3 |
| 8 | 85–96 | 4 | 50 | ×2.6 |
| 9 | 97–100 | 5 | 60 | ×3.0 |

Reward = `base_gold/reputation × band_mult` (rounded).

## Four quests (catalog)

| ID | Name | Type | Complete | Base gold | Base rep | Background |
|---|---|---|---|---|---|---|
| `q_wolf` | 늑대 퇴치 | `combat_score` | 7 tiles + cumulative kill score | 300 | 5 | `mission_wolf.png` |
| `q_herb` | 약초 채집 | `traverse` | 7 tiles | 180 | 3 | `mission_herb.png` |
| `q_escort` | 상단 호위 | `escort` | 7 tiles | 520 | 8 | `mission_escort.png` |
| `q_ruins` | 폐허 정찰 | `scout` | 7 tiles | 800 | 12 | `mission_ruins.png` |

## Elderwood (home, V1) example

| Quest | Enemies/tile | Score/kill | Payout |
|---|---|---|---|
| 늑대 퇴치 | 2 | 10 | 300G / 명성 5 |
| 약초 채집 | 2 | — | 180G / 3 |
| 상단 호위 | 2 | — | 520G / 8 |
| 폐허 정찰 | 2 | — | 800G / 12 |

## Source files

- `data/quests.json`
- `data/world/village_boss_links.json` (village → design_village / hunt pool)
- `scripts/core/game_state.gd` mission run API
