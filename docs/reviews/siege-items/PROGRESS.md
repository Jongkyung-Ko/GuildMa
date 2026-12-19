# Siege items — design + art

## Decisions
- All **GATE** deployables despawn when **duration expires** (not HP-only linger).
- Shop category `siege` shows full `desc` plus usage lines (role, place, timer).
- Hunt/boss summon uses **move → attack → projectile/impact** art per unit.

## Shop icons (10/10)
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
Runtime icons: `res://assets/items/siege/*.png`

## Motion / projectile art (30/30)
Path: `assets/sprites/siege/{folder}/{move|attack|projectile}.png`  
Unit poses 384×384, projectiles/VFX 256×256.

| folder | move | attack | projectile kind |
|---|---|---|---|
| `trebuchet` | wheels roll | arm throw, 6 attack frames | stone, 3 flight frames |
| `battering_ram` | wheels roll | ram thrust, 6 attack frames | impact, 3 frames |
| `gate_hammer` | wheels roll | hammer swing, 6 attack frames | impact, 3 frames |
| `mortar` | reposition | muzzle fire, 6 attack frames | cannonball, 3 flight frames |
| `general_arrow` | cart roll | rocket launch, 6 attack frames | rocket_arrow, 3 flight frames |
| `thunder_bomb` | place fuse | detonate, 6 attack frames | explosion, 3 frames |
| `scatter_gun` | wheels aim | volley fire, 6 attack frames | pellets, 3 flight frames |
| `hwacha` | wheels roll | rocket salvo, 6 attack frames | singijeon, 3 flight frames |
| `siege_tower` | wheels roll | ladder archer, 6 attack frames | arrow, 3 flight frames |
| `ballista` | reposition | bolt fire, 6 attack frames | bolt, 3 flight frames |

Sources: `tools/item_icon_replacements/siege/motion/*`  
Doc: `Design_Documents/GuildMaster_Item_Design_v1.2.md` §7.2 / §7.2.1 (v1.2.2)  
Runtime: `data/items.json` fields `sprite_*`, `move_anim`, `attack_anim`, `projectile_kind`

## Combat deploy (siege map)
- Left panel siege items summon at **lord gate** via `siege_field.deploy_siege_item`
- Range = archer siege range × 2 (484px); max 2 concurrent; damages gate for `duration_sec`
- Captures: `docs/reviews/siege-items/captures/0{1-4}_*.png`
