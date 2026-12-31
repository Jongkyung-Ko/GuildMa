# GuildMaster Art Style Guide

## Direction
Modern high-quality 2D top-down fantasy pixel art for a premium indie PC RPG.
Cohesive world: guild town (warm daylight, blue roofs) vs hunt/combat (cooler forest).

## Technical
- Base resolution: 1280×720
- Texture filter: Nearest
- Village backgrounds are the exception: 2560×1440 clean illustrations (`assets/backgrounds/villages/<id>.webp`), shown with linear filtering and mipmaps. Coordinates stay on the 1280×720 plate.
  - The 1280×720 `<id>.png` files are their source and are also used by the homepage. The game build leaves them out.
  - After editing a source PNG, run `tools/town_hd/upscale_villages.py`.
- Combat actor height ≈ 56px; buildings ≈ 130–160px
- Korean UI: embedded Noto Sans KR (Regular/Bold OTF)
- Battle fighters (hunt, dungeon, mission) are drawn with `shaders/smooth_sprite.gdshader`: smooth shrinking, soft edges and a dark rim about one screen pixel wide. Do not paint that rim into the PNGs.

## Character mapping (from sliced sheets)
| Job | Folder | Notes |
|-----|--------|-------|
| Guild Master / Lord | `assets/sprites/characters/lord` | Crown, red cape, lion shield |
| Tank | `tank` | Silver knight |
| DPS | `dps` | Dual daggers |
| Healer | `healer` | Staff, white/green robes |
| Mage | `mage` | Wizard hat, orb staff |

Animation: frames 0–3 idle/walk, 4–7 attack.

## Monsters
`wolf` / `slime` / `goblin` under `assets/sprites/monsters/` — 6 frames each.

## Menu frames
Every menu frame uses the settings window outline: `UIStyle.outline()` — 1 unit (2 on phone-sized screens), `GOLD` at 50%, corner radius 4.
The entries of the left facility menu use it too (bright gold for the open one) and share the rail height, so nothing scrolls.
Other buttons, rarity borders and chosen items keep their own heavier line.

## Do not
- Ship ColorRect / primitive shapes as final characters or buildings
- Mix unrelated art styles in one scene
- Rely on OS fonts
