# Mission quest balance (review notes)

**Canonical design:** `Design_Documents/GuildMaster_Mission_Quest_v1.0.md`

This review file mirrors the live tables in `data/quests.json` (v5).

## Rules

- Accepting a quest builds a **linear 7-tile** mission for the **current village**.
- Progress is **per village** (`quest_id` + `village_id`); other towns stay independent.
- Quest board shows **미션 수행** after accept (this village only).
- Difficulty = village `design_village` band + quest `difficulty` (1→4 level ramp inside hunt rec range).
- **퇴치 (`q_exterminate`)** monsters are **per-village** (different inside Central / North / South).
- Other missions use village hunt `monster_pool` + `pool_bias`.
- Combat spawns use `MonsterStatCalculator` at `enemy_level`.
- Trash fights ramp from **3** enemies on tile 1 to **10** on tile 6. Counts follow the tile, not village band or quest difficulty.
- Final tile is the village boss (`village_boss_links.boss_id`) plus **3** minions. Boss clear completes the mission, shows a battle summary, and resets the map.
- Replay bumps mob level by +1 per prior clear; max **5** clears per quest per village (`max_clears_per_village`).
- Replay also scales the village boss with the same per-clear curve, and mixes **enhanced** (then **elite**) trash on later tiles. First run stays all normal.

## Rewards (base → × band mult)

| ID | Diff | Base gold | Base rep |
|---|---|---|---|
| q_exterminate | 1 | 750 | 12 |
| q_herb | 2 | 520 | 9 |
| q_escort | 3 | 1400 | 22 |
| q_ruins | 4 | 2400 | 36 |

## Exterminate by village

See design doc §3. Primaries must differ for the three villages in each region.
