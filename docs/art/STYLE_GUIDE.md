# GuildMaster Art Style Guide

## Direction
Modern high-quality 2D top-down fantasy pixel art for a premium indie PC RPG.
Cohesive world: guild town (warm daylight, blue roofs) vs hunt/combat (cooler forest).

## Technical
- Base resolution: 1280×720
- Texture filter: Nearest
- Village backgrounds are the exception: 2560×1440 clean illustrations (`assets/backgrounds/villages/<id>.webp`), shown with linear filtering and mipmaps. Coordinates stay on the 1280×720 plate.
  - The 1280×720 `<id>.png` files are their source and are also used by the homepage. The game build leaves them out.
  - After editing a source PNG, run `tools/town_hd/upscale_villages.py`, then `tools/town_life/build_life_masks.py`.
- Villages are alive: trees and flags sway, the fountain runs, birds pass at random (1–7 birds, any direction, 18–75 s apart), chimneys smoke.
  - North: gentle snow. South: ore and lava glint, embers rise. Centre: petals, fireflies or drifting fog.
  - Motion stays calm and never covers a nameplate. Code: `scripts/ui/town_ambience.gd`, `shaders/town_life.gdshaderinc`.
- Combat actor height ≈ 56px; buildings ≈ 130–160px
- Korean UI: embedded Noto Sans KR (Regular/Bold OTF)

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

## Do not
- Ship ColorRect / primitive shapes as final characters or buildings
- Mix unrelated art styles in one scene
- Rely on OS fonts
