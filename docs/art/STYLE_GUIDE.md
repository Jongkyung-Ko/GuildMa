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
- Hunting-ground battle backgrounds: one per terrain, 1280×720 (`assets/backgrounds/hunts/`, forest is `combat_bg.png`). Built from the existing paintings by `tools/hunt_backgrounds/build.py`; keep the middle open and put rocks, trees and water at the sides.
- Combat actor height ≈ 56px; buildings ≈ 130–160px
- Korean UI: embedded Noto Sans KR (Regular/Bold OTF)
- Battle fighters (hunt, dungeon, mission) are drawn with `shaders/smooth_sprite.gdshader`: smooth shrinking, soft edges and a dark rim about one screen pixel wide. Do not paint that rim into the PNGs. Its 7x7 look is costly, so it runs only near edges; check `scripts/core/measure_hunt_combat_perf.gd` after changing it.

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
All 54 field monsters (18 each for the human, elf and orc worlds) have a folder named after their id under `assets/sprites/monsters/`:
152×120 frames, facing right, feet at y=110, drawn at the heroes' pixel size (`idle` 2, `walk` 4, `attack` 4, `hit` 1, `death` 1; the blow lands on `attack_01`).
Worlds: humans in earthy greens and iron; elves in silver, navy, moonlight and leaf green; orcs in bone, leather, red cloth and embers.
Look: large head, fierce eyes, thin outlines tinted from the part they surround (no black outline). Elite and enhanced colours are added in game.
Rebuild with `python3 tools/mob_art/build.py`.

`wolf` / `slime` / `goblin` — 6 frames each, the older shared sheets. Only the unlinked `shadow_crypt` and monsters that spawn nowhere still use them.

## Menu frames
Every menu frame uses the settings window outline: `UIStyle.outline()` — 1 unit (2 on phone-sized screens), `GOLD` at 50%, corner radius 4.
The entries of the left facility menu use it too (bright gold for the open one) and share the rail height, so nothing scrolls.
Other buttons, rarity borders and chosen items keep their own heavier line.

## Do not
- Ship ColorRect / primitive shapes as final characters or buildings
- Mix unrelated art styles in one scene
- Rely on OS fonts
