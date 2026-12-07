# Village difficulty order — Central → North → South

## Intent

Starting village (Elderwood / 중부) was wired to design village **4** (`cursed_marsh` Lv.37–48). Starter content belonged on Frostheim. Rewire **connections only** — do not edit `hunts.json` / `dungeons.json` content packs.

## Rule

| Region | Castle | Design villages | World villages |
|---|---|---|---|
| Central | Eldria | 1–3 | elderwood, moonshadow, mistfall |
| North | Icecrown | 4–6 | frostheim, stoneguard, gravehall |
| South | Abysscal | 7–9 | demonfall, deadcrown, abyssgate |

Home (`elderwood`) = design village **1** → `beginner_forest` / `den_frost_fang` / `fenrir`.

## Source of truth

- `data/world/village_boss_links.json` — hunt/dungeon/boss wiring
- `data/world/world_map_markers.json` — marker `boss_id` + castle `bosses[]` (must match links)
- Design note: `Design_Documents/GuildMaster_Member_Monster_Stats_v1.2.md` §4
- Validate: `godot4 --headless --path . -s res://scripts/core/validate_village_boss_spawn.gd`

## Triplet integrity

Each `(hunt_id, dungeon_id, boss_id)` pack stays together. Only the village that owns the pack changes.
