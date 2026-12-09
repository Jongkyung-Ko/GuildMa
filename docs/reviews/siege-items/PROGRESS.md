# Siege items — design + art

## Decisions
- All **GATE** deployables despawn when **duration expires** (not HP-only linger).
- Shop category `siege` shows full `desc` plus usage lines (role, place, timer).

## Art (10/10)
| File | Item |
|---|---|
| `trebuchet.png` | 발석기 |
| `battering_ram.png` | 충차 |
| `gate_hammer.png` | 파성추 |
| `mortar.png` | 중완구 |
| `general_arrow.png` | 대장군전 |
| `thunder_bomb.png` | 비격진천뢰 |
| `scatter_gun.png` | 질려포 |
| `hwacha.png` | 화차 |
| `siege_tower.png` | 운제 |
| `ballista.png` | 노포 |

Sources: `tools/item_icon_replacements/siege/*_src.jpg`  
Doc: `Design_Documents/GuildMaster_Item_Design_v1.2.md` §7.2  
Runtime: `data/items.json` category `siege`
