# GuildMaster — Castle Siege MVP v1.0

## Goal
World-map castle markers open a siege hub. Players challenge that castle’s three regional bosses in order and claim the castle when all are cleared.

## Flow
1. World map → click castle → `SceneRouter.go_castle(castle_id)` → `castle_siege.tscn`
2. Hub shows owner (AI / player), three defenders, and **공성전 개시**
3. Start fights the next uncleared boss via `SceneRouter.go_siege_combat`
4. Victory marks `bosses_cleared`; leaving combat returns to the castle hub
5. When all three are cleared, ownership becomes `player`

## Castles
| Castle | Region | Boss order |
|---|---|---|
| Eldria | Central | fenrir → malkav → malachi |
| Icecrown | North | gorgon → lilith → bone_golem |
| Abysscal | South | behemoth → vorak → morgana |

## Save
- `castle_owners`: `{ castle_id: "ai" | "player" }`
- Boss progress reuses existing `bosses_cleared`

## Out of scope (later)
Full AI guild warfare, gate/facility stages, online PvP sieges, castle economy perks.

성마다 다른 점령 길드 이름, 군주, 길드원 50명, 수성 시 성문당 10명 배치는 `GuildMaster_Castle_Occupying_Guilds_v1.0.md`에 정의한다. 현재 런타임은 이 MVP와 공성 전장 코드를 유지한다.

군주 스킬은 공성전에서도 양쪽 군주가 쓴다. 쓰러진 길드원이나 군주의 부활은 군주 스킬로 전투당 1회만 가능하다 (`GuildMaster_Lord_Skill_Design.md` §6, §11.1).
