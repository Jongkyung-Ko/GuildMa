# Mission quest balance (review notes)

**Canonical design:** `Design_Documents/GuildMaster_Mission_Quest_v1.0.md`

This review file mirrors the live tables in `data/quests.json` (v3).

## Rules

- Accepting a quest builds a **linear 7-tile** mission for the **current village**.
- Progress is **per village** (`quest_id` + `village_id`); other towns stay independent.
- Quest board shows **미션 수행** after accept (this village only).
- Difficulty = village `design_village` band + quest `difficulty` (1→4 level ramp inside hunt rec range).
- **퇴치 (`q_exterminate`)** monsters are **per-village** (different inside Central / North / South).
- Other missions use village hunt `monster_pool` + `pool_bias`.
- Combat spawns use `MonsterStatCalculator` at `enemy_level`.
- No mission bosses. Hunt/dungeon remain separate.

## Rewards (base → × band mult)

| ID | Diff | Base gold | Base rep |
|---|---|---|---|
| q_exterminate | 1 | 750 | 12 |
| q_herb | 2 | 520 | 9 |
| q_escort | 3 | 1400 | 22 |
| q_ruins | 4 | 2400 | 36 |

## Exterminate by village

See design doc §3. Primaries must differ for the three villages in each region.
